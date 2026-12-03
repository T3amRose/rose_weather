-- rose_weather | Server
-- Haelt den Wetterzustand aller Zonen, die Zeit und den globalen Schnee-Schalter.
-- Alles wird ueber GlobalState an die Clients verteilt.

RWS = {}

local RES = GetCurrentResourceName()
local State = {
    zones = {},       -- [id] = { weather, wind, locked, nextChange }
    snow = false,
    cycle = Config.Cycle.enabled,
    autoEvents = Config.AutoEvents.enabled,
    realTime = Config.Time.real and Config.Time.real.enabled == true or false, -- echte deutsche Uhrzeit
    blackout = false,
    windDir = math.random(0, 359) + 0.0,
    time = { base = Config.Time.startHour * 60, at = GetGameTimer(), freeze = false },
}

local ZoneById = {}
for _, z in ipairs(Config.Zones) do ZoneById[z.id] = z end
RWS.ZoneById = ZoneById

---------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------
local function weightedPick(tbl)
    local total = 0
    for _, w in pairs(tbl) do total = total + w end
    local r = math.random() * total
    for k, w in pairs(tbl) do
        r = r - w
        if r <= 0 then return k end
    end
    return next(tbl)
end

local function nextCycleTime()
    return os.time() + math.random(Config.Cycle.minMinutes * 60, Config.Cycle.maxMinutes * 60)
end

local function rollWeather(zoneCfg, current)
    local pick = weightedPick(zoneCfg.cycle)
    -- Kein Sprung von Sonne direkt in Gewitter/Sandsturm -> erst bewoelkt
    if Config.HeavyWeather[pick] and not Config.CloudyWeather[current or 'CLEAR'] then
        if pick == 'SANDSTORM' then return 'SMOG' end
        if zoneCfg.cycle.OVERCAST then return 'OVERCAST' end
        return 'CLOUDS'
    end
    return pick
end

-- Schnee-Zyklus: Blizzard nur nach Schneefall, sonst erst Schneefall
local function rollSnow(current)
    local pick = weightedPick(Config.SnowCycle)
    if pick == 'BLIZZARD' and current ~= 'SNOW' and current ~= 'SNOWLIGHT' then return 'SNOW' end
    return pick
end

-- Naechstes Wetter fuer eine Zone: Schnee-Zyklus, wenn Schnee an ist und die Zone Schnee erlaubt
local function rollFor(zoneId, current)
    local cfg = ZoneById[zoneId]
    if State.snow then return rollSnow(current) end
    -- Kommt aus dem Schnee zurueck -> ueber bewoelkt
    local wt = Config.WeatherTypes[current or '']
    if wt and wt.snow and not (cfg.cycle[current]) then current = 'CLOUDS' end
    return rollWeather(cfg, current)
end

---------------------------------------------------------------------
-- Uhrzeit – wird NUR hier auf dem Server berechnet und an alle angesagt
---------------------------------------------------------------------
-- Tag (1-31) des letzten Sonntags im Monat
local function lastSunday(year, month)
    local t = os.time({ year = year, month = month + 1, day = 1, hour = 12 }) - 86400 -- letzter Tag des Monats
    local d = os.date('*t', t)
    return d.day - (d.wday - 1) -- wday: 1 = Sonntag
end

-- Echte deutsche Uhrzeit (MEZ/MESZ) in Minuten seit Mitternacht, mit Sekunden-Anteil.
-- Rechnet von UTC aus -> egal, in welcher Zeitzone der Server-PC eingestellt ist.
local function realMinutes()
    local R = Config.Time.real or {}
    local u = os.date('!*t')
    local offset = R.utcOffset or 1
    if R.summerTime ~= false then
        -- Sommerzeit: letzter Sonntag im Maerz 01:00 UTC bis letzter Sonntag im Oktober 01:00 UTC
        local s, e = lastSunday(u.year, 3), lastSunday(u.year, 10)
        local afterStart = u.month > 3 or (u.month == 3 and (u.day > s or (u.day == s and u.hour >= 1)))
        local beforeEnd = u.month < 10 or (u.month == 10 and (u.day < e or (u.day == e and u.hour < 1)))
        if afterStart and beforeEnd then offset = offset + 1 end
    end
    return ((u.hour + offset) * 60 + u.min + u.sec / 60) % 1440
end

-- Aktuelle Spielzeit in Minuten (mit Nachkommastellen)
function RWS.currentMinutes()
    if State.realTime then return realMinutes() end
    local t = State.time
    if t.freeze then return t.base % 1440 end
    local passed = (GetGameTimer() - t.at) / Config.Time.msPerGameMinute
    return (t.base + passed) % 1440
end

-- Zeit an alle Clients ansagen. Clients ueberbruecken nur die Sekunden bis zur naechsten Ansage.
local function announceTime()
    GlobalState.rwClock = {
        minutes = math.floor(RWS.currentMinutes() * 1000) / 1000,
        msPerMinute = State.realTime and 60000 or Config.Time.msPerGameMinute,
        freeze = (not State.realTime) and State.time.freeze or false,
        real = State.realTime == true,
        every = Config.Time.announceSeconds or 5,
    }
end
RWS.announceTime = announceTime

CreateThread(function()
    while true do
        Wait((Config.Time.announceSeconds or 5) * 1000)
        announceTime()
    end
end)

---------------------------------------------------------------------
-- Speichern / Laden
---------------------------------------------------------------------
local function save()
    local data = {
        snow = State.snow, cycle = State.cycle, autoEvents = State.autoEvents, blackout = State.blackout,
        realTime = State.realTime,
        -- bei Echtzeit die zuletzt genutzte Spielzeit merken (fuer spaeter, wenn Echtzeit aus geht)
        time = { minutes = math.floor(State.realTime and State.time.base or RWS.currentMinutes()), freeze = State.time.freeze },
        zones = {},
    }
    for id, z in pairs(State.zones) do
        data.zones[id] = { weather = z.weather, wind = z.wind, locked = z.locked }
    end
    SaveResourceFile(RES, Config.SaveFile, json.encode(data, { indent = true }), -1)
end

local function load()
    local raw = LoadResourceFile(RES, Config.SaveFile)
    local data = raw and json.decode(raw) or nil

    for _, z in ipairs(Config.Zones) do
        local saved = data and data.zones and data.zones[z.id] or nil
        local weather = saved and Config.WeatherTypes[saved.weather] and saved.weather or rollWeather(z, 'CLOUDS')
        State.zones[z.id] = {
            weather = weather,
            wind = saved and tonumber(saved.wind) or 0.0,
            locked = saved and saved.locked == true or false,
            nextChange = nextCycleTime(),
            nextWeather = rollWeather(z, weather), -- schon gewuerfelt -> Vorhersage im Handy
        }
    end

    if data then
        State.snow = data.snow == true
        if data.cycle ~= nil then State.cycle = data.cycle == true end
        if data.autoEvents ~= nil then State.autoEvents = data.autoEvents == true end
        State.blackout = data.blackout == true
        if data.time and tonumber(data.time.minutes) then
            State.time = { base = tonumber(data.time.minutes), at = GetGameTimer(), freeze = data.time.freeze == true }
        end
        if data.realTime ~= nil then State.realTime = data.realTime == true end
    end

    -- Erst jetzt ist bekannt, ob Schnee an ist -> Vorauswahl passend wuerfeln
    for id, z in pairs(State.zones) do
        local wt = Config.WeatherTypes[z.weather]
        if State.snow and not z.locked and not (wt and wt.snow) then
            z.weather = rollFor(id, z.weather) -- gespeichertes Normalwetter -> gleich Schneewetter
        elseif not State.snow and wt and wt.snow then
            z.weather = rollFor(id, z.weather) -- Schneewetter ohne Schnee-Schalter gibt es nicht
        end
        z.nextWeather = rollFor(id, z.weather)
    end
end

---------------------------------------------------------------------
-- Verteilen
---------------------------------------------------------------------
local saveQueued = false
function RWS.publish()
    local zones = {}
    for id, z in pairs(State.zones) do
        zones[id] = { weather = z.weather, wind = z.wind, locked = z.locked, nextChange = z.nextChange, nextWeather = z.nextWeather }
    end
    GlobalState.rw = {
        zones = zones,
        snow = State.snow,
        cycle = State.cycle,
        autoEvents = State.autoEvents,
        blackout = State.blackout,
        windDir = State.windDir,
    }
    announceTime()

    -- Gebuendelt speichern
    if not saveQueued then
        saveQueued = true
        SetTimeout(3000, function()
            saveQueued = false
            save()
        end)
    end
end

function RWS.getState() return State end

function RWS.setZoneWeather(zoneId, weather, keepTimer)
    local z = State.zones[zoneId]
    local wt = Config.WeatherTypes[weather]
    if not z or not wt then return false end
    if wt.snow and not State.snow then return false end -- Schneewetter nur mit Schnee-Schalter
    z.weather = weather
    if not keepTimer then z.nextChange = nextCycleTime() end
    z.nextWeather = rollFor(zoneId, weather)
    RWS.publish()
    TriggerEvent('rose_weather:zoneChanged', zoneId, weather)
    return true
end

function RWS.setZoneWind(zoneId, wind)
    local z = State.zones[zoneId]
    if not z then return false end
    z.wind = RW.clamp(tonumber(wind) or 0.0, 0.0, 1.0)
    RWS.publish()
    return true
end

---------------------------------------------------------------------
-- Zyklus
---------------------------------------------------------------------
CreateThread(function()
    load()
    RWS.publish()

    if GetResourceState('gg_weathersystem') == 'started' or GetResourceState('esx_weather') == 'started' then
        print('^1[rose_weather] ACHTUNG: gg_weathersystem / esx_weather laufen noch. Mehrere Wettersysteme ueberschreiben sich gegenseitig!^0')
    end

    while true do
        Wait(10000)
        local now = os.time()
        local changed = false

        if State.cycle then
            for id, z in pairs(State.zones) do
                if not z.locked and now >= (z.nextChange or 0) then
                    z.weather = z.nextWeather or rollFor(id, z.weather)
                    z.nextWeather = rollFor(id, z.weather)
                    z.nextChange = nextCycleTime()
                    changed = true
                    RW.debug(('Zone %s -> %s'):format(id, z.weather))
                end
            end
        end

        -- Windrichtung dreht langsam
        if math.random() < 0.15 then
            State.windDir = (State.windDir + math.random(-20, 20)) % 360
            changed = true
        end

        if changed then RWS.publish() end
    end
end)

-- Zeit regelmaessig mitspeichern
CreateThread(function()
    while true do
        Wait(60000)
        save()
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == RES then save() end
end)

---------------------------------------------------------------------
-- Rechte
---------------------------------------------------------------------
function RWS.isAdmin(src)
    return src == 0 or IsPlayerAceAllowed(src, Config.Ace)
end

local function notify(src, msg, kind)
    if src == 0 then print('[rose_weather] ' .. msg) return end
    TriggerClientEvent('rose_weather:toast', src, msg, kind or 'info')
end
RWS.notify = notify

local function panelData()
    local zones = {}
    for _, z in ipairs(Config.Zones) do
        zones[#zones + 1] = { id = z.id, label = z.label }
    end
    local types = {}
    for id, w in pairs(Config.WeatherTypes) do
        types[#types + 1] = { id = id, label = w.label, icon = w.icon, snow = w.snow == true }
    end
    local events = {}
    for id, e in pairs(Config.Events) do
        if e.enabled ~= false then -- gesperrte Ereignisse nicht im Panel zeigen
            events[#events + 1] = { id = id, label = e.label, icon = e.icon }
        end
    end
    local coasts = {}
    for _, c in ipairs(Config.TsunamiCoasts) do coasts[#coasts + 1] = { id = c.id, label = c.label } end
    return {
        zones = zones, weatherTypes = types, events = events, coasts = coasts,
        quake = { min = Config.Events.quake.minMagnitude, max = Config.Events.quake.maxMagnitude },
    }
end

RegisterCommand(Config.PanelCommand, function(src)
    if src == 0 then print('[rose_weather] Das Panel gibt es nur im Spiel. Nutze /' .. Config.EventCommand) return end
    TriggerClientEvent('rose_weather:openPanel', src, panelData())
end, true)

---------------------------------------------------------------------
-- Admin-Aktionen aus dem Panel
---------------------------------------------------------------------
local Actions = {}

Actions.zoneWeather = function(src, d)
    local wt = Config.WeatherTypes[d.weather]
    if not wt then return false end
    -- Schneewetter gibt es nur mit Schnee-Schalter
    if wt.snow and not State.snow then
        notify(src, 'Schneewetter geht nur, wenn oben der Schnee-Schalter an ist.', 'warning')
        return true
    end
    if d.zone == 'all' then
        for id, z in pairs(State.zones) do
            z.weather = d.weather
            z.nextChange = nextCycleTime()
            z.nextWeather = rollFor(id, d.weather)
        end
        RWS.publish()
        return Config.WeatherTypes[d.weather] ~= nil
    end
    return RWS.setZoneWeather(d.zone, d.weather)
end

Actions.zoneWind = function(src, d)
    if d.zone == 'all' then
        for id in pairs(State.zones) do State.zones[id].wind = RW.clamp(tonumber(d.wind) or 0, 0, 1) end
        RWS.publish()
        return true
    end
    return RWS.setZoneWind(d.zone, d.wind)
end

Actions.zoneLock = function(src, d)
    local z = State.zones[d.zone]
    if not z then return false end
    z.locked = d.locked == true
    RWS.publish()
    return true
end

Actions.snow = function(src, d)
    local on = d.on == true
    local changed = State.snow ~= on
    State.snow = on
    if changed then
        -- Alle Zonen direkt umstellen (festgehaltene bleiben, ausser sie haben Schneewetter und Schnee geht aus)
        for id, z in pairs(State.zones) do
            local wt = Config.WeatherTypes[z.weather]
            -- Nicht festgehaltene Zonen immer; festgehaltene nur, wenn sie Schneewetter haben und Schnee ausgeht
            if not z.locked or (not on and wt and wt.snow) then
                z.weather = rollFor(id, z.weather)
                z.nextWeather = rollFor(id, z.weather)
                z.nextChange = nextCycleTime()
            end
        end
    end
    RWS.publish()
    TriggerEvent('rose_weather:snowChanged', State.snow)
    return true
end

Actions.cycle = function(src, d)
    State.cycle = d.on == true
    RWS.publish()
    return true
end

Actions.autoEvents = function(src, d)
    State.autoEvents = d.on == true
    RWS.publish()
    return true
end

Actions.blackout = function(src, d)
    State.blackout = d.on == true
    RWS.publish()
    return true
end

local function realTimeBlocks(src)
    if not State.realTime then return false end
    notify(src, 'Echtzeit ist an – die Uhrzeit kommt vom Server (deutsche Zeit). Erst Echtzeit ausschalten.', 'warning')
    return true
end

Actions.time = function(src, d)
    if realTimeBlocks(src) then return true end
    local h, m = tonumber(d.hour), tonumber(d.minute) or 0
    if not h then return false end
    State.time.base = RW.clamp(math.floor(h), 0, 23) * 60 + RW.clamp(math.floor(m), 0, 59)
    State.time.at = GetGameTimer()
    RWS.publish()
    return true
end

Actions.freeze = function(src, d)
    if realTimeBlocks(src) then return true end
    State.time.base = RWS.currentMinutes()
    State.time.at = GetGameTimer()
    State.time.freeze = d.on == true
    RWS.publish()
    return true
end

-- Echtzeit an/aus. Beim Ausschalten laeuft die Spielzeit ab der aktuellen echten Uhrzeit weiter (kein Sprung).
Actions.realTime = function(src, d)
    local on = d.on == true
    if on == State.realTime then return true end
    if not on then
        State.time.base = RWS.currentMinutes()
        State.time.at = GetGameTimer()
        State.time.freeze = false
    end
    State.realTime = on
    RWS.publish()
    notify(src, on and 'Echtzeit AN – im Spiel läuft jetzt die deutsche Uhrzeit.' or 'Echtzeit AUS – normale Spielzeit.', 'success')
    return true
end

Actions.windDir = function(src, d)
    State.windDir = (tonumber(d.dir) or 0) % 360
    RWS.publish()
    return true
end

Actions.startEvent = function(src, d)
    -- Gesperrtes Ereignis: Hinweis kommt schon aus startEvent, kein zweites "fehlgeschlagen"
    return RWS.startEvent(d.type, d, src) ~= nil or not RWS.isEventEnabled(d.type)
end

Actions.stopEvent = function(src, d)
    return RWS.stopEvent(d.id)
end

Actions.stopAll = function()
    RWS.stopAllEvents()
    return true
end

RegisterNetEvent('rose_weather:admin', function(action, data)
    local src = source
    if not RWS.isAdmin(src) then return end
    local fn = Actions[action]
    if not fn or type(data) ~= 'table' then return end
    local ok = fn(src, data)
    if not ok then notify(src, 'Aktion fehlgeschlagen', 'error') end
end)

---------------------------------------------------------------------
-- Konsolen-/Chatbefehl: /unwetter <typ> [bei mir]
---------------------------------------------------------------------
local Aliases = {
    tornado = 'tornado', meteor = 'meteor', meteorhagel = 'meteor', tsunami = 'tsunami',
    hurrikan = 'hurricane', hurricane = 'hurricane', beben = 'quake', erdbeben = 'quake', quake = 'quake',
    sandsturm = 'sandstorm', sandstorm = 'sandstorm', sturm = 'storm', storm = 'storm',
    nordlicht = 'aurora', nordlichter = 'aurora', aurora = 'aurora',
    sternschnuppen = 'starfall', starfall = 'starfall',
}

RegisterCommand(Config.EventCommand, function(src, args)
    local a = (args[1] or ''):lower()
    if a == 'stop' then
        RWS.stopAllEvents()
        notify(src, 'Alle Unwetter beendet', 'success')
        return
    end
    if a == 'echtzeit' then
        Actions.realTime(src, { on = not State.realTime })
        return
    end
    if a == 'schnee' then
        Actions.snow(src, { on = not State.snow })
        notify(src, 'Schnee ' .. (State.snow and 'AN' or 'AUS'), 'success')
        return
    end
    local t = Aliases[a]
    if not t then
        notify(src, ('Nutzung: /%s tornado|meteor|tsunami|hurrikan|beben|sandsturm|sturm|nordlicht|sternschnuppen|schnee|echtzeit|stop [hier]'):format(Config.EventCommand))
        return
    end
    local here = (args[2] or ''):lower() == 'hier' and src ~= 0
    local id = RWS.startEvent(t, { where = here and 'me' or 'random', magnitude = tonumber(args[2]) }, src)
    if id then notify(src, Config.Events[t].label .. ' gestartet', 'success') end
end, true)

---------------------------------------------------------------------
-- Exports fuer andere Ressourcen
---------------------------------------------------------------------
exports('SetZoneWeather', function(zone, weather) return RWS.setZoneWeather(zone, weather) end)
exports('SetZoneWind', function(zone, wind) return RWS.setZoneWind(zone, wind) end)
exports('SetSnow', function(on) return Actions.snow(0, { on = on }) end)
exports('SetBlackout', function(on) return Actions.blackout(0, { on = on }) end)
exports('SetTime', function(h, m) return Actions.time(0, { hour = h, minute = m }) end)
exports('SetRealTime', function(on) return Actions.realTime(0, { on = on }) end)
exports('GetTime', function()
    local m = RWS.currentMinutes()
    return math.floor(m / 60), math.floor(m % 60), State.realTime
end)
exports('GetState', function() return State end)
exports('StartEvent', function(t, opts) return RWS.startEvent(t, opts or {}, 0) end)
exports('StopEvent', function(id) return RWS.stopEvent(id) end)
