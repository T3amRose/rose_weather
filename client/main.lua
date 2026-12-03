-- rose_weather | Client: Zonen, Wetter anwenden, Zeit, Wind-Grundwert
-- RWC wird von allen Client-Dateien gemeinsam genutzt.

RWC = {
    zoneId = 'city',
    zoneLabel = 'Los Santos',
    onSummit = false,
    baseWeather = 'CLEAR',     -- Wetter der Zone (Panel-Wert)
    weather = 'CLEAR',         -- tatsaechlich angezeigter Typ aus Config.WeatherTypes
    gtaWeather = nil,          -- zuletzt gesetzter GTA-Typ
    snowy = false,             -- Boden/Fahrbahn verschneit (Gameplay)
    sand = 0.0,                -- Sandsturm-Intensitaet 0-1
    indoors = false,
    overrides = {},            -- [key] = { weather, priority }
    blackoutFlicker = false,
    rainOverride = nil,
}

local ZoneByCode, ZoneById = {}, {}
for _, z in ipairs(Config.Zones) do
    ZoneById[z.id] = z
    for _, code in ipairs(z.codes) do ZoneByCode[code] = z end
end
RWC.ZoneById = ZoneById

function RWC.state() return GlobalState.rw or { zones = {} } end

function RWC.zoneState(id)
    local st = RWC.state()
    return st.zones and st.zones[id] or nil
end

-- Overrides durch Ereignisse (z.B. Hurrikan in der Naehe -> THUNDER)
function RWC.setOverride(key, weather, priority)
    if weather then
        RWC.overrides[key] = { weather = weather, priority = priority or 1 }
    else
        RWC.overrides[key] = nil
    end
end

---------------------------------------------------------------------
-- Zonenbestimmung
---------------------------------------------------------------------
local function detectZone(coords)
    local code = GetNameOfZone(coords.x, coords.y, coords.z)
    local z = ZoneByCode[code]
    if not z then
        z = coords.y < Config.FallbackSplitY and ZoneById.city or ZoneById.country
    end
    local s = Config.Summit
    if not s or not s.enabled then return z, false end -- Gipfel-Sonderregeln aus
    local dx, dy = coords.x - s.center.x, coords.y - s.center.y
    local summit = coords.z >= s.minZ and (dx * dx + dy * dy) <= s.radius * s.radius
    return z, summit
end

function RWC.zoneAt(x, y, z)
    local zone = detectZone(vector3(x, y, z or 0.0))
    return zone.id
end

---------------------------------------------------------------------
-- Welches Wetter soll dieser Spieler gerade sehen?
---------------------------------------------------------------------
local function targetWeather()
    local st = RWC.state()
    local zs = st.zones and st.zones[RWC.zoneId]
    local base = zs and zs.weather or 'CLEAR'
    RWC.baseWeather = base

    local w = base

    -- Gipfel: immer Schnee (oder nur mit Schnee-Schalter, siehe Config.Summit.alwaysSnow)
    local summitSnow = RWC.onSummit and (Config.Summit.alwaysSnow or st.snow)
    if summitSnow then
        local stormy = (zs and zs.wind or 0) >= 0.5 or base == 'THUNDER' or base == 'BLIZZARD' or base == 'SNOW'
        w = stormy and Config.Summit.stormWeather or Config.Summit.weather
    end

    -- Ereignisse mit hoechster Prioritaet gewinnen
    local best
    for _, o in pairs(RWC.overrides) do
        if not best or o.priority > best.priority then best = o end
    end
    if best then w = best.weather end

    return RWC.applySnowSwitch(w, summitSnow)
end

-- Schnee-Schalter AN  -> ueberall Schneewetter (auch bei Unwettern), nur Sandsturm bleibt Sandsturm
-- Schnee-Schalter AUS -> nirgends Schneewetter (ausser Gipfel mit alwaysSnow)
local NoSnowMap = { XMAS = 'CLEAR', SNOWLIGHT = 'CLOUDS', SNOW = 'RAIN', BLIZZARD = 'THUNDER' }
function RWC.applySnowSwitch(w, keepSnow)
    local st = RWC.state()
    local wt = Config.WeatherTypes[w]
    if not wt then return w end
    if st.snow then
        if not wt.snow and not wt.sand then return Config.SnowMap[w] or 'XMAS' end
    elseif wt.snow and not keepSnow then
        return NoSnowMap[w] or 'CLOUDS'
    end
    return w
end

---------------------------------------------------------------------
-- Wetter anwenden
---------------------------------------------------------------------
-- Gemischtes Wetter (Config.WeatherMix): z.B. Blizzard nur zum Teil ueber normalen Schnee legen,
-- damit der dichte Nebel vom GTA-Blizzard nicht alles verschluckt.
-- RWC.mix = { base = 'SNOW', top = 'BLIZZARD', level = 0..amount, amount = Zielwert } oder nil
RWC.mix = nil
local setWeatherBlend = SetCurrWeatherState or SetWeatherTypeTransition

local function applyMix()
    local m = RWC.mix
    if not m or not setWeatherBlend then return end
    setWeatherBlend(GetHashKey(m.base), GetHashKey(m.top), m.level + 0.0)
end

local function persist(gta)
    ClearOverrideWeather()
    ClearWeatherTypePersist()
    SetWeatherTypePersist(gta)
    SetWeatherTypeNow(gta)
    SetWeatherTypeNowPersist(gta)
end

local function setGtaWeather(gta, instant)
    local mixCfg = Config.WeatherMix and Config.WeatherMix[gta]
    if mixCfg and not setWeatherBlend then mixCfg = nil end
    local goTo = mixCfg and mixCfg.with or gta -- gemischt: erst sauber auf das Grundwetter
    RWC.mix = nil
    RWC.gtaWeather = gta
    RWC.gtaPersist = goTo

    if instant then
        persist(goTo)
        if mixCfg then
            RWC.mix = { base = goTo, top = gta, level = mixCfg.amount, amount = mixCfg.amount }
            ClearWeatherTypePersist()
            applyMix()
        end
        return
    end

    local transition = Config.Cycle.transitionSeconds + 0.0
    SetWeatherTypeOverTime(goTo, transition)
    local token = gta
    SetTimeout(math.floor(transition * 1000) + 100, function()
        if RWC.gtaWeather ~= token then return end
        persist(goTo)
        if not mixCfg then return end
        -- Blizzard-Anteil langsam einblenden (kein Sprung)
        ClearWeatherTypePersist()
        RWC.mix = { base = goTo, top = gta, level = 0.0, amount = mixCfg.amount }
        local m = RWC.mix
        CreateThread(function()
            local steps = 40
            for i = 1, steps do
                if RWC.mix ~= m then return end
                m.level = m.amount * i / steps
                applyMix()
                Wait(250)
            end
        end)
    end)
end

-- Pruefen, was gerade wirklich laeuft (F8-Konsole)
RegisterCommand('wetterdebug', function()
    local m = RWC.mix
    print(('[rose_weather] Zone=%s Wetter=%s GTA=%s Mischung=%s Blend-Native=%s'):format(
        tostring(RWC.zoneId), tostring(RWC.weather), tostring(RWC.gtaWeather),
        m and ('%s->%s %.2f/%.2f'):format(m.base, m.top, m.level, m.amount) or 'keine',
        tostring(setWeatherBlend ~= nil)))
end, false)

-- Mischung festhalten (das Spiel wuerde sonst selbst weiterblenden)
CreateThread(function()
    while true do
        Wait(500)
        if RWC.mix then applyMix() end
    end
end)

local snowAssetsLoaded = false
local function setSnowVisuals(on)
    if on and not snowAssetsLoaded then
        RequestScriptAudioBank('ICE_FOOTSTEPS', false)
        RequestScriptAudioBank('SNOW_FOOTSTEPS', false)
        RequestNamedPtfxAsset('core_snow')
        snowAssetsLoaded = true
    end
    if ForceSnowPass then ForceSnowPass(on) end
    SetForceVehicleTrails(on and Config.Snow.tireTracks)
    SetForcePedFootstepsTracks(on and Config.Snow.footprints)
    if on then UseParticleFxAssetNextCall('core_snow') end
end

---------------------------------------------------------------------
-- Haupt-Loop: Zone + Wetter
---------------------------------------------------------------------
local firstApply = true
local lastSnowVisual = nil

CreateThread(function()
    while true do
        local ped = PlayerPedId()
        local coords = GetEntityCoords(ped)
        local zone, summit = detectZone(coords)
        RWC.zoneId, RWC.onSummit = zone.id, summit
        RWC.zoneLabel = summit and Config.Summit.label or zone.label
        RWC.indoors = GetInteriorFromEntity(ped) ~= 0

        local w = targetWeather()
        local wt = Config.WeatherTypes[w] or Config.WeatherTypes.CLEAR
        RWC.weather = w

        if RWC.gtaWeather ~= wt.gta then
            setGtaWeather(wt.gta, firstApply)
            firstApply = false
        end

        -- Schnee am Boden: nur bei Schneewetter (also Schnee-Schalter an oder verschneiter Gipfel)
        RWC.snowy = wt.snow == true
        if lastSnowVisual ~= RWC.snowy then
            setSnowVisuals(RWC.snowy)
            lastSnowVisual = RWC.snowy
        end

        Wait(1000)
    end
end)

-- Andere Skripte/Spiel duerfen das Wetter nicht still aendern
CreateThread(function()
    while true do
        Wait(5000)
        if RWC.gtaWeather and not RWC.mix then
            local w = RWC.gtaPersist or RWC.gtaWeather
            SetWeatherTypePersist(w)
            SetWeatherTypeNowPersist(w)
        end
    end
end)

---------------------------------------------------------------------
-- Zeit, Wind, Licht, Regen
---------------------------------------------------------------------
-- Uhrzeit kommt IMMER vom Server (GlobalState.rwClock, alle paar Sekunden angesagt).
-- Der Client rechnet nie mit seiner eigenen Uhr – er ueberbrueckt nur die Sekunden
-- zwischen zwei Ansagen, damit die Uhr im Spiel fluessig laeuft.
local clock = nil

local function onClock(v)
    if type(v) ~= 'table' or not v.minutes then return end
    clock = {
        minutes = v.minutes, msPerMinute = v.msPerMinute or 2000, freeze = v.freeze == true,
        real = v.real == true, every = v.every or 5, receivedAt = GetGameTimer(),
    }
    RWC.realTime = clock.real
end

AddStateBagChangeHandler('rwClock', 'global', function(_, _, value) onClock(value) end)
onClock(GlobalState.rwClock)

function RWC.minutes()
    if not clock then
        onClock(GlobalState.rwClock)
        if not clock then return 12 * 60 end
    end
    if clock.freeze then return clock.minutes % 1440 end
    -- Hoechstens bis kurz nach der naechsten Ansage weiterzaehlen (falls eine Ansage ausbleibt)
    local elapsed = math.min(GetGameTimer() - clock.receivedAt, clock.every * 1000 * 2)
    return (clock.minutes + elapsed / clock.msPerMinute) % 1440
end

function RWC.hour() return math.floor(RWC.minutes() / 60) end

-- Grundwind fuer die Zone (Wetter + Panel-Regler). wind.lua addiert Ereignisse dazu.
function RWC.zoneWind()
    local zs = RWC.zoneState(RWC.zoneId)
    local wt = Config.WeatherTypes[RWC.weather] or Config.WeatherTypes.CLEAR
    return math.max(zs and zs.wind or 0.0, wt.wind or 0.0)
end

CreateThread(function()
    while true do
        local m = RWC.minutes()
        local h = math.floor(m / 60)
        local mi = math.floor(m % 60)
        local sec = math.floor((m - math.floor(m)) * 60)
        NetworkOverrideClockTime(h, mi, sec)

        local st = RWC.state()
        SetArtificialLightsState(st.blackout == true or RWC.blackoutFlicker == true)
        SetArtificialLightsStateAffectsVehicles(false)

        SetRainLevel(RWC.rainOverride or -1.0)
        Wait(250)
    end
end)

---------------------------------------------------------------------
-- Schnell-Info fuer andere Skripte
---------------------------------------------------------------------
exports('GetZone', function() return RWC.zoneId, RWC.zoneLabel, RWC.onSummit end)
exports('GetWeather', function() return RWC.weather end)
exports('IsSnowy', function() return RWC.snowy end)
exports('GetTemperature', function() return RWC.temperature or 20 end)
exports('GetWind', function() return RWC.windStrength or 0.0 end)
