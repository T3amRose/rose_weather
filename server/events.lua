-- rose_weather | Server: Unwetter
-- Jedes Ereignis wird einmal mit Startzeit + Parametern in GlobalState.rwEvents gelegt.
-- Die Clients berechnen Position/Verlauf selbst (gleiche Formel) -> wenig Netzlast, alle sehen dasselbe.

local Active = {}
local nextId = 0

local function publishEvents()
    local pub = {}
    for id, ev in pairs(Active) do pub[id] = ev.public end
    GlobalState.rwEvents = pub
end

local function randomSpot(list)
    local s = list[math.random(#list)]
    return s.x + math.random(-150, 150), s.y + math.random(-150, 150)
end

local function playerPos(src)
    if not src or src <= 0 then return nil end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    return c.x, c.y, c.z
end

local function nearestPlayer(x, y, maxDist)
    local best, bestD = nil, maxDist or 1e9
    for _, pid in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(pid)
        if ped and ped ~= 0 then
            local c = GetEntityCoords(ped)
            local d = math.sqrt((c.x - x) ^ 2 + (c.y - y) ^ 2)
            if d < bestD then best, bestD = tonumber(pid), d end
        end
    end
    return best
end

local function headingTo(fromX, fromY, toX, toY)
    return math.deg(math.atan(-(toX - fromX), toY - fromY)) % 360
end

local function alert(pub, phase)
    TriggerClientEvent('rose_weather:alert', -1, pub, phase or 'start')
    TriggerEvent('rose_weather:event' .. (phase == 'stop' and 'Ended' or 'Started'), pub)
end

---------------------------------------------------------------------
-- Ereignis-Baukasten
---------------------------------------------------------------------
local Builders = {}

Builders.tornado = function(d, src)
    local c = Config.Events.tornado
    local x, y
    if d.x and d.y then x, y = d.x, d.y
    elseif d.where == 'me' then
        local px, py = playerPos(src)
        if px then
            -- Etwas entfernt starten, damit man ihn kommen sieht
            local a = math.random() * math.pi * 2
            x, y = px + math.cos(a) * 350, py + math.sin(a) * 350
        end
    end
    if not x then x, y = randomSpot(Config.RandomSpots.tornado) end
    local heading = math.random(0, 359) + 0.0
    if d.where == 'me' then
        local px, py = playerPos(src)
        if px then heading = headingTo(x, y, px, py) end
    end
    return {
        x = x, y = y, heading = heading, speed = c.speed * (0.8 + math.random() * 0.4),
        wobble = c.wobble, seed = math.random(0, 1000), radius = c.radius * (0.8 + math.random() * 0.5),
        duration = d.duration or c.duration,
    }
end

Builders.meteor = function(d, src)
    local c = Config.Events.meteor
    local x, y = playerPos(src)
    if d.where ~= 'me' or not x then x, y = randomSpot(Config.RandomSpots.meteor) end
    return { x = x, y = y, radius = c.radius, duration = d.duration or c.duration }
end

Builders.tsunami = function(d)
    local c = Config.Events.tsunami
    local coast
    for _, k in ipairs(Config.TsunamiCoasts) do if k.id == d.coast then coast = k end end
    coast = coast or Config.TsunamiCoasts[math.random(#Config.TsunamiCoasts)]
    return {
        coast = coast.id, label = coast.label, x = coast.origin.x, y = coast.origin.y,
        heading = coast.heading, width = coast.width, reach = coast.reach,
        warn = c.warnSeconds, speed = c.speed,
        duration = c.warnSeconds + coast.reach / c.speed + 20,
    }
end

Builders.hurricane = function(d, src)
    local c = Config.Events.hurricane
    local x, y, heading
    if d.where == 'me' then
        local px, py = playerPos(src)
        if px then
            -- Startet im Meer Richtung Spieler
            local a = math.random() * math.pi * 2
            x, y = px + math.cos(a) * 1800, py + math.sin(a) * 1800
            heading = headingTo(x, y, px, py)
        end
    end
    if not x then
        x, y = randomSpot(Config.RandomSpots.hurricane)
        heading = headingTo(x, y, 0.0, 1500.0)
    end
    return {
        x = x, y = y, heading = heading, speed = c.speed, wobble = c.wobble, seed = math.random(0, 1000),
        radius = c.radius, eye = c.eye, duration = d.duration or c.duration,
    }
end

Builders.quake = function(d, src)
    local c = Config.Events.quake
    local x, y
    if d.x and d.y then x, y = d.x, d.y
    elseif d.where == 'me' then x, y = playerPos(src) end
    if not x then x, y = randomSpot(Config.RandomSpots.quake) end
    local mag = tonumber(d.magnitude) or (c.minMagnitude + math.random() * (c.maxMagnitude - c.minMagnitude))
    mag = RW.clamp(mag, 1.0, 9.5)
    return {
        x = x, y = y, magnitude = math.floor(mag * 10 + 0.5) / 10,
        radius = mag * c.radiusPerMagnitude, duration = d.duration or math.floor(c.duration * (0.6 + mag / 10)),
        aftershock = d.aftershock == true,
    }
end

Builders.sandstorm = function(d)
    local c = Config.Events.sandstorm
    local zone = (d.zone and RWS.ZoneById[d.zone]) and d.zone or c.zone
    return { zone = zone, duration = d.duration or c.duration }
end

-- Himmelsereignisse (nur Effekt, ueberall gleichzeitig)
Builders.aurora = function(d)
    local c = Config.Events.aurora
    local schemes = c.schemes or { 'green' }
    local scheme = d.scheme or schemes[math.random(#schemes)]
    return { scheme = scheme, heading = d.heading or math.random(0, 359), seed = math.random(0, 1000),
        duration = d.duration or c.duration }
end

Builders.starfall = function(d)
    return { duration = d.duration or Config.Events.starfall.duration }
end

Builders.storm = function(d)
    local c = Config.Events.storm
    local zone = (d.zone == 'all' or RWS.ZoneById[d.zone or '']) and d.zone or 'all'
    return { zone = zone, strength = RW.clamp(tonumber(d.strength) or c.strength, 0.3, 1.0), duration = d.duration or c.duration }
end

---------------------------------------------------------------------
-- Begleitlogik waehrend ein Ereignis laeuft (Serverseite)
---------------------------------------------------------------------
local Runners = {}

-- Meteore: Server wuerfelt die Einschlaege, der naechste Spieler loest die Explosion aus (nur einer -> keine Doppelten)
Runners.meteor = function(ev)
    local c = Config.Events.meteor
    local p = ev.public
    while Active[ev.id] == ev do
        Wait(math.floor((c.minDelay + math.random() * (c.maxDelay - c.minDelay)) * 1000))
        if Active[ev.id] ~= ev then break end
        local a, r = math.random() * math.pi * 2, math.sqrt(math.random()) * p.radius
        local ix, iy = p.x + math.cos(a) * r, p.y + math.sin(a) * r
        local owner = nearestPlayer(ix, iy, 700.0)
        TriggerClientEvent('rose_weather:meteorImpact', -1, {
            x = ix, y = iy, big = math.random() < c.bigChance, owner = owner or -1,
            flight = c.flightTime, angle = math.random(0, 359),
        })
    end
end

-- Hurrikan: Lichter flackern (ueber Clients), ab und zu entsteht ein Tornado am Rand
Runners.hurricane = function(ev)
    local c = Config.Events.hurricane
    if not c.spawnTornados then return end
    local p = ev.public
    while Active[ev.id] == ev do
        Wait(c.tornadoEvery * 1000)
        if Active[ev.id] ~= ev then break end
        local t = os.time() - p.start
        local hx, hy = RW.pathPos(p, t)
        local a, r = math.random() * math.pi * 2, p.radius * (0.25 + math.random() * 0.4)
        RWS.startEvent('tornado', { x = hx + math.cos(a) * r, y = hy + math.sin(a) * r, silent = true, duration = 120 }, 0)
    end
end

-- Erdbeben: Nachbeben
Runners.quake = function(ev)
    local p = ev.public
    if p.aftershock then return end
    local n = Config.Events.quake.aftershocks or 0
    for i = 1, n do
        Wait(math.random(45, 120) * 1000)
        RWS.startEvent('quake', {
            x = p.x + math.random(-300, 300), y = p.y + math.random(-300, 300),
            magnitude = p.magnitude - 1.2 - math.random() * 1.2, aftershock = true, duration = 14,
        }, 0)
    end
end

-- Sandsturm / Sturm veraendern Zonenwetter und stellen es danach wieder her
local function applyZoneOverride(ev, zones, weather, wind)
    local st = RWS.getState()
    ev.restore = {}
    for _, id in ipairs(zones) do
        local z = st.zones[id]
        if z then
            ev.restore[id] = { weather = z.weather, wind = z.wind, locked = z.locked }
            if weather then z.weather = weather end
            if wind then z.wind = math.max(z.wind, wind) end
            z.locked = true
        end
    end
    RWS.publish()
end

local function restoreZones(ev)
    if not ev.restore then return end
    local st = RWS.getState()
    for id, r in pairs(ev.restore) do
        local z = st.zones[id]
        if z then
            z.weather, z.wind, z.locked = r.weather, r.wind, r.locked
        end
    end
    RWS.publish()
end

local function zoneList(zone)
    if zone == 'all' then
        local list = {}
        for _, z in ipairs(Config.Zones) do list[#list + 1] = z.id end
        return list
    end
    return { zone }
end

local OnStart = {
    sandstorm = function(ev) applyZoneOverride(ev, { ev.public.zone }, 'SANDSTORM', 0.85) end,
    storm = function(ev)
        local zones = zoneList(ev.public.zone)
        applyZoneOverride(ev, zones, nil, ev.public.strength)
        -- Sturm bringt Gewitter, ausser in der Wueste (da wird es Sandsturm)
        local st = RWS.getState()
        for _, id in ipairs(zones) do
            st.zones[id].weather = (id == 'desert') and 'SANDSTORM' or Config.Events.storm.weather
        end
        RWS.publish()
    end,
}

local OnStop = {
    sandstorm = restoreZones,
    storm = restoreZones,
}

---------------------------------------------------------------------
-- Start / Stop
---------------------------------------------------------------------
function RWS.isEventEnabled(evType)
    local cfg = Config.Events[evType]
    return cfg ~= nil and cfg.enabled ~= false
end

function RWS.startEvent(evType, d, src)
    local build = Builders[evType]
    if not build then return nil end
    -- Gesperrte Ereignisse (Config.Events.<typ>.enabled = false)
    if not RWS.isEventEnabled(evType) then
        if src and RWS.notify then RWS.notify(src, Config.Events[evType].label .. ' ist gesperrt.', 'warning') end
        return nil
    end
    d = d or {}

    local pub = build(d, src)
    if not pub then return nil end

    nextId = nextId + 1
    -- Startzeit mit in die ID, damit sie auch nach einem Neustart der Ressource eindeutig bleibt
    -- (sonst haelt z.B. rose_WarnAPP ein neues "tornado_1" fuer ein altes, schon laufendes)
    local id = ('%s_%d_%d'):format(evType, os.time(), nextId)
    pub.id = id
    pub.type = evType
    pub.start = os.time()
    pub.silent = d.silent == true

    local ev = { id = id, public = pub }
    Active[id] = ev
    if OnStart[evType] then OnStart[evType](ev) end
    publishEvents()

    if not pub.silent then alert(pub, 'start') end
    print(('[rose_weather] %s gestartet (%s) von %s'):format(Config.Events[evType].label, id,
        src and src > 0 and GetPlayerName(src) or 'System'))

    if Runners[evType] then CreateThread(function() Runners[evType](ev) end) end

    SetTimeout(math.floor(pub.duration * 1000), function()
        if Active[id] == ev then RWS.stopEvent(id) end
    end)
    return id
end

function RWS.stopEvent(id)
    local ev = Active[id]
    if not ev then return false end
    Active[id] = nil
    if OnStop[ev.public.type] then OnStop[ev.public.type](ev) end
    publishEvents()
    if not ev.public.silent then alert(ev.public, 'stop') end
    return true
end

function RWS.stopAllEvents()
    local ids = {}
    for id in pairs(Active) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do RWS.stopEvent(id) end
end

GlobalState.rwEvents = {}

-- Beim Stoppen/Neustarten laufende Unwetter sauber beenden (Warn-App bekommt die Entwarnung)
AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for _, ev in pairs(Active) do
        if not ev.public.silent then
            TriggerEvent('rose_weather:eventEnded', ev.public)
        end
    end
end)

---------------------------------------------------------------------
-- Zufaellige Unwetter
---------------------------------------------------------------------
CreateThread(function()
    local cfg = Config.AutoEvents
    while true do
        Wait(cfg.intervalMinutes * 60000)
        local st = RWS.getState()
        if st.autoEvents and #GetPlayers() >= cfg.minPlayers and next(Active) == nil then
            local hour = math.floor(RWS.currentMinutes() / 60)
            local night = hour >= 20 or hour < 5
            for evType, chance in pairs(cfg.chances) do
                local sky = evType == 'aurora' or evType == 'starfall'
                if chance > 0 and RWS.isEventEnabled(evType) and (night or not sky) and math.random() < chance then
                    local d = { where = 'random' }
                    if evType == 'storm' then
                        local z = Config.Zones[math.random(#Config.Zones)]
                        d.zone = z.id
                        d.strength = 0.6 + math.random() * 0.4
                    end
                    RWS.startEvent(evType, d, 0)
                    break
                end
            end
        end
    end
end)
