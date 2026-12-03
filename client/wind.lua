-- rose_weather | Client: Wind & Sturm-Physik
-- Bewegt Muelltonnen, Container, Kegel, Stuehle, schiebt Fahrzeuge und weht Fussgaenger um.
-- Weltobjekte sind nicht vernetzt -> jeder Client simuliert seine Umgebung selbst.
-- Vernetzte Objekte/Fahrzeuge werden nur vom Besitzer bewegt (der Server synchronisiert sie dann).

RWC.windSources = {}   -- [key] = { strength = 0-1, dir = Grad }
RWC.windStrength = 0.0
RWC.windDir = 0.0

function RWC.setWindSource(key, strength, dir)
    if strength and strength > 0 then
        RWC.windSources[key] = { strength = strength, dir = dir }
    else
        RWC.windSources[key] = nil
    end
end

-- Modell -> Leichtigkeit
local PropFactor = {}
for _, group in ipairs(Config.Wind.props) do
    for _, m in ipairs(group.models) do PropFactor[joaat(m)] = group.factor end
end
RWC.PropFactor = PropFactor
RWC.controllable = function(ent)
    return not NetworkGetEntityIsNetworked(ent) or NetworkHasControlOfEntity(ent)
end

local W = Config.Wind
local woken = {}            -- Objekte, deren Physik schon aktiviert wurde
local props, vehicles = {}, {}

local function controllable(ent)
    return not NetworkGetEntityIsNetworked(ent) or NetworkHasControlOfEntity(ent)
end

---------------------------------------------------------------------
-- Effektiven Wind berechnen (Zone + Ereignisse) und GTA-Wind setzen
---------------------------------------------------------------------
CreateThread(function()
    while true do
        local st = RWC.state()
        local strength = RWC.indoors and 0.0 or RWC.zoneWind()
        local dir = st.windDir or 0.0
        for _, s in pairs(RWC.windSources) do
            if s.strength > strength then
                strength = s.strength
                dir = s.dir or dir
            end
        end
        local t = GetGameTimer() / 1000.0
        local gust = 1.0 + W.gustStrength * RW.gust(t, 7)
        local effective = RW.clamp(strength * gust, 0.0, 1.0)

        RWC.windStrength = effective
        RWC.windDir = dir
        RWC.windBase = strength

        SetWind(effective)
        SetWindSpeed(effective * 12.0)
        SetWindDirection(math.rad(dir))
        Wait(200)
    end
end)

---------------------------------------------------------------------
-- Kandidaten in der Naehe sammeln
---------------------------------------------------------------------
CreateThread(function()
    while true do
        if (RWC.windBase or 0) >= W.propsFrom then
            local pos = GetEntityCoords(PlayerPedId())
            local r2 = W.scanRadius * W.scanRadius

            local p = {}
            for _, obj in ipairs(GetGamePool('CObject')) do
                local f = PropFactor[GetEntityModel(obj)]
                if f and not IsEntityAttached(obj) then
                    local c = GetEntityCoords(obj)
                    local dx, dy, dz = c.x - pos.x, c.y - pos.y, c.z - pos.z
                    if dx * dx + dy * dy + dz * dz < r2 and GetInteriorFromEntity(obj) == 0 then
                        p[#p + 1] = { ent = obj, factor = f }
                    end
                end
            end
            props = p

            local v = {}
            for _, veh in ipairs(GetGamePool('CVehicle')) do
                local c = GetEntityCoords(veh)
                local dx, dy = c.x - pos.x, c.y - pos.y
                if dx * dx + dy * dy < r2 then v[#v + 1] = veh end
            end
            vehicles = v
            Wait(800)
        else
            props, vehicles = {}, {}
            Wait(1500)
        end
    end
end)

---------------------------------------------------------------------
-- Kraefte anwenden
---------------------------------------------------------------------
local ragdollTimer = 0.0

CreateThread(function()
    while true do
        local w = RWC.windStrength or 0.0
        if w < W.propsFrom or RWC.indoors then
            Wait(500)
        else
            local dt = GetFrameTime()
            local dx, dy = RW.dir(RWC.windDir) -- Wind weht in Richtung windDir
            local pnorm = (w - W.propsFrom) / (1.0 - W.propsFrom)

            -- Lose Gegenstaende
            for i = 1, #props do
                local p = props[i]
                local ent = p.ent
                if DoesEntityExist(ent) and controllable(ent) then
                    if not woken[ent] then
                        FreezeEntityPosition(ent, false)
                        SetEntityDynamic(ent, true)
                        ActivatePhysics(ent)
                        woken[ent] = true
                    end
                    local a = W.propAccel * p.factor * pnorm * dt
                    local vel = GetEntityVelocity(ent)
                    local lift = p.factor >= 1.5 and a * 0.25 or 0.0
                    local nx, ny = vel.x + dx * a, vel.y + dy * a
                    local max = 4.0 + 16.0 * pnorm * p.factor
                    local sp = math.sqrt(nx * nx + ny * ny)
                    if sp > max then nx, ny = nx / sp * max, ny / sp * max end
                    SetEntityVelocity(ent, nx, ny, vel.z + lift)
                end
            end

            -- Fahrzeuge
            if w >= W.vehiclesFrom then
                local vnorm = (w - W.vehiclesFrom) / (1.0 - W.vehiclesFrom)
                for i = 1, #vehicles do
                    local veh = vehicles[i]
                    if DoesEntityExist(veh) and controllable(veh) then
                        local cls = GetVehicleClass(veh)
                        local mult = 1.0
                        if cls == 8 or cls == 13 then mult = 2.2       -- Motorrad, Fahrrad
                        elseif cls == 10 or cls == 20 then mult = 0.35 -- LKW
                        elseif cls == 15 or cls == 16 then mult = 1.8 end -- Heli, Flugzeug
                        local a = W.vehicleAccel * vnorm * mult * dt
                        local vel = GetEntityVelocity(veh)
                        SetEntityVelocity(veh, vel.x + dx * a, vel.y + dy * a, vel.z)
                    end
                end
            end

            -- Spieler zu Fuss
            local ped = PlayerPedId()
            if w >= W.ragdollFrom and IsPedOnFoot(ped) and not IsPedRagdoll(ped) and not IsPedSwimming(ped) then
                ragdollTimer = ragdollTimer + dt
                if ragdollTimer >= 1.0 then
                    ragdollTimer = 0.0
                    local rnorm = (w - W.ragdollFrom) / (1.0 - W.ragdollFrom)
                    local chance = W.ragdollChance * rnorm * (IsPedSprinting(ped) and 2.0 or 1.0)
                    if math.random() < chance then
                        SetPedToRagdoll(ped, 2500, 3500, 0, false, false, false)
                        local v = GetEntityVelocity(ped)
                        SetEntityVelocity(ped, v.x + dx * 6.0, v.y + dy * 6.0, v.z + 1.5)
                    end
                end
            end
            Wait(0)
        end
    end
end)

-- Aufraeumen
CreateThread(function()
    while true do
        Wait(30000)
        for ent in pairs(woken) do
            if not DoesEntityExist(ent) then woken[ent] = nil end
        end
    end
end)
