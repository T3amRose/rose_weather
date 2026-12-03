-- rose_weather | Client: Daten fuer die Wetter-App im Handy (lb-phone "WETTER DE")
-- Die App im Handy ruft https://rose_weather/WeatherDE auf und bekommt alles,
-- was sie anzeigt: Ort, Temperatur, gefuehlt, Wind, Niederschlag, Kleidung, Warnung, Vorhersage.

local THEME = {
    EXTRASUNNY = 'sun', CLEAR = 'sun',
    CLOUDS = 'cloud', OVERCAST = 'cloud', CLEARING = 'rain', HALLOWEEN = 'cloud',
    FOGGY = 'fog', SMOG = 'fog', SANDSTORM = 'fog',
    RAIN = 'rain', THUNDER = 'storm',
    SNOWLIGHT = 'snow', SNOW = 'snow', BLIZZARD = 'snow', XMAS = 'snow',
}

local RAIN_TEXT = {
    CLEARING = 'Nieselregen', RAIN = 'Regen', THUNDER = 'Starkregen',
    SNOWLIGHT = 'Leichter Schnee', SNOW = 'Schneefall', BLIZZARD = 'Schneesturm',
    SANDSTORM = 'Sandsturm',
}

local DIRS = { 'Nord', 'Nordost', 'Ost', 'Südost', 'Süd', 'Südwest', 'West', 'Nordwest' }

-- GTA-Heading (wohin, gegen den Uhrzeigersinn) -> Himmelsrichtung, AUS der der Wind kommt
local function windFrom(heading)
    local toward = (360 - (heading or 0)) % 360
    local from = (toward + 180) % 360
    return DIRS[math.floor((from + 22.5) / 45) % 8 + 1]
end

local function round(v) return math.floor((v or 0) + 0.5) end

-- Welches Wetter wuerde der Spieler bei Zonenwetter "base" sehen (Schnee-Schalter, Gipfel)?
local function shownWeather(base)
    local summitSnow = RWC.onSummit and (Config.Summit.alwaysSnow or RWC.state().snow)
    if summitSnow then return Config.Summit.weather end
    return RWC.applySnowSwitch(base, false)
end

local function clothing(felt, weather)
    local wt = Config.WeatherTypes[weather] or {}
    local tip
    if felt <= -10 then tip = 'Dicke Winterjacke, Mütze und Handschuhe – draußen wird es gefährlich kalt.'
    elseif felt <= 0 then tip = 'Winterjacke, Mütze und warme Schuhe.'
    elseif felt <= 8 then tip = 'Warme Jacke und lange Hose.'
    elseif felt <= 15 then tip = 'Pullover oder eine leichte Jacke.'
    elseif felt <= 22 then tip = 'T-Shirt, für später eine dünne Jacke.'
    else tip = 'T-Shirt, kurze Hose und Sonnenbrille.' end

    if wt.sand then
        tip = tip .. ' Unbedingt Maske und Brille gegen den Sand!'
    elseif weather == 'RAIN' or weather == 'THUNDER' or weather == 'CLEARING' then
        tip = tip .. ' Regenjacke oder Schirm nicht vergessen.'
    elseif wt.snow then
        tip = tip .. ' Rutschfeste Schuhe – es ist glatt.'
    end
    return tip
end

local function dist2d(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return math.sqrt(dx * dx + dy * dy)
end

local function warningText()
    if RWC.hudCountdown then
        return ('TSUNAMI in %d Sekunden! Sofort ins Landesinnere oder auf höheres Gelände.'):format(RWC.hudCountdown.seconds)
    end
    local pos = GetEntityCoords(PlayerPedId())
    local now = GetCloudTimeAsInt()
    for _, ev in pairs(RWC.activeEvents()) do
        if not ev.silent then
            local t = now - (ev.start or now)
            if ev.type == 'tornado' then
                local x, y = RW.pathPos(ev, t)
                local d = dist2d(pos.x, pos.y, x, y)
                if d < 2500 then return ('Tornado in %d m Entfernung! Schutz in einem Gebäude suchen.'):format(math.floor(d / 50) * 50) end
            elseif ev.type == 'hurricane' then
                local x, y = RW.pathPos(ev, t)
                if dist2d(pos.x, pos.y, x, y) < ev.radius then return 'Hurrikan! Drinnen bleiben und von Fenstern fernhalten.' end
            elseif ev.type == 'meteor' then
                if dist2d(pos.x, pos.y, ev.x, ev.y) < ev.radius + 600 then return 'Meteoritenhagel in deiner Nähe! Freie Flächen meiden.' end
            elseif ev.type == 'quake' then
                if dist2d(pos.x, pos.y, ev.x, ev.y) < ev.radius then return ('Erdbeben der Stärke %.1f! Weg von Gebäudefassaden.'):format(ev.magnitude) end
            elseif ev.type == 'tsunami' then
                return ('Tsunamiwarnung für %s.'):format(ev.label or 'die Küste')
            elseif (ev.type == 'sandstorm' or ev.type == 'storm') and (ev.zone == RWC.zoneId or ev.zone == 'all') then
                return ev.type == 'sandstorm' and 'Sandsturm! Sicht nahe null, Maske tragen.' or 'Sturmwarnung: Orkanböen, lose Gegenstände fliegen umher.'
            end
        end
    end
    if RWC.onSummit then return 'Extreme Kälte am Gipfel – nicht zu lange draußen bleiben!' end
    if (RWC.coldStage or 0) >= 2 then return 'Du bist stark unterkühlt – such dir sofort Wärme!' end
    return nil
end

local function forecast(timeText)
    local st = RWC.state()
    local zs = st.zones and st.zones[RWC.zoneId]
    if not zs then return { available = false, pending = true } end
    if RWC.onSummit or zs.locked or not st.cycle or not zs.nextWeather or not zs.nextChange then
        return { available = true, frozen = true, entries = {}, time = timeText }
    end
    local nextW = shownWeather(zs.nextWeather)
    local wt = Config.WeatherTypes[nextW] or {}
    local minutes = math.max(0, math.floor((zs.nextChange - GetCloudTimeAsInt()) / 60))
    local entries = {}
    if nextW ~= RWC.weather then
        entries[1] = { icon = nextW:lower(), label = wt.label or nextW, minutes = minutes }
    end
    return { available = true, frozen = false, entries = entries, time = timeText }
end

function RWC.phoneData()
    local m = RWC.minutes()
    local h = math.floor(m / 60)
    local timeText = ('%02d:%02d'):format(h, math.floor(m % 60))
    local weather = RWC.weather or 'CLEAR'
    local wt = Config.WeatherTypes[weather] or Config.WeatherTypes.CLEAR
    local temp = RWC.temperature or 0
    local feels = temp - (RWC.windBase or 0) * 7.0
    if RWC.indoors then feels = temp end

    local nextLabel
    local st = RWC.state()
    local zs = st.zones and st.zones[RWC.zoneId]
    if zs and zs.nextWeather and zs.nextChange and not zs.locked and st.cycle and not RWC.onSummit then
        local secs = zs.nextChange - GetCloudTimeAsInt()
        local nw = shownWeather(zs.nextWeather)
        if secs < 120 and nw ~= weather then nextLabel = (Config.WeatherTypes[nw] or {}).label end
    end

    return {
        source = 'rose_weather',
        city = RWC.zoneLabel or 'San Andreas',
        time = timeText,
        label = wt.label or weather,
        icon = weather:lower(),
        theme = THEME[weather] or 'cloud',
        night = h >= 21 or h < 6,
        temperature = round(temp),
        feelsLike = round(feels),
        windKmh = round((RWC.windBase or 0) * 95),
        windDirection = windFrom(RWC.windDir),
        rain = (RWC.hurricaneLevel and RWC.hurricaneLevel > 0.15) and 'Starkregen' or (RAIN_TEXT[weather] or 'Trocken'),
        clothing = clothing(feels, weather),
        warning = warningText(),
        forecast = forecast(timeText),
        transition = nextLabel,
    }
end

RegisterNUICallback('WeatherDE', function(data, cb)
    if type(data) == 'table' and data.action and data.action ~= 'getData' then
        cb({ error = 'Unbekannte Aktion.' })
        return
    end
    local ok, result = pcall(RWC.phoneData)
    cb(ok and result or { error = 'Wetterdaten momentan nicht verfügbar.' })
end)

-- Fuer lb-phone (client/apps/default/weather.lua) und andere Skripte
exports('GetWeatherData', function() return RWC.phoneData() end)
exports('GetWindHeading', function() return RWC.windDir or 0.0 end)

---------------------------------------------------------------------
-- Eigene App "Wetter DE" im Handy eintragen (wie rose_WarnAPP)
---------------------------------------------------------------------
local RES = GetCurrentResourceName()

local function addPhoneApp()
    local P = Config.Phone
    if not P or not P.enabled or GetResourceState('lb-phone') ~= 'started' then return end
    local ok, added, err = pcall(function()
        return exports['lb-phone']:AddCustomApp({
            identifier = P.identifier,
            name = P.name,
            description = P.description,
            developer = P.developer,
            defaultApp = P.defaultApp,
            size = 1024,
            icon = ('https://cfx-nui-%s/html/phone/icon.svg'):format(RES),
            ui = ('%s/html/phone/index.html'):format(RES),
            fixBlur = true,
        })
    end)
    if not ok then
        print('[rose_weather] Handy-App konnte nicht eingetragen werden: ' .. tostring(added))
    elseif added == false then
        print('[rose_weather] Handy-App nicht eingetragen: ' .. tostring(err))
    end
end

CreateThread(function()
    while GetResourceState('lb-phone') ~= 'started' do Wait(1000) end
    Wait(1000)
    addPhoneApp()
end)

-- lb-phone neu gestartet -> App erneut eintragen
AddEventHandler('onClientResourceStart', function(res)
    if res == 'lb-phone' then SetTimeout(2000, addPhoneApp) end
end)

AddEventHandler('onResourceStop', function(res)
    if res == RES and GetResourceState('lb-phone') == 'started' then
        pcall(function() exports['lb-phone']:RemoveCustomApp(Config.Phone.identifier) end)
    end
end)
