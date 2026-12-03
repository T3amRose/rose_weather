-- rose_weather | Client: Schnee mit echtem Gameplay
-- * weniger Reifengrip (Blizzard noch weniger)
-- * Ausrutschen beim Sprinten
-- * langsamer laufen im Schnee
-- * weniger NPC-Verkehr
-- * Fuss- und Reifenspuren (main.lua)

local S = Config.Snow
local modified = {}   -- [vehicle] = { max, min, loss } Originalwerte zum Zuruecksetzen
local currentFactor = 1.0

RWC.coldMoveRate = 1.0

local function restoreAll()
    for veh, orig in pairs(modified) do
        if DoesEntityExist(veh) then
            SetVehicleHandlingFloat(veh, 'CHandlingData', 'fTractionCurveMax', orig.max)
            SetVehicleHandlingFloat(veh, 'CHandlingData', 'fTractionCurveMin', orig.min)
            SetVehicleHandlingFloat(veh, 'CHandlingData', 'fLowSpeedTractionLossMult', orig.loss)
        end
        modified[veh] = nil
    end
end

local function applyGrip(veh, factor)
    if not modified[veh] then
        modified[veh] = {
            max = GetVehicleHandlingFloat(veh, 'CHandlingData', 'fTractionCurveMax'),
            min = GetVehicleHandlingFloat(veh, 'CHandlingData', 'fTractionCurveMin'),
            loss = GetVehicleHandlingFloat(veh, 'CHandlingData', 'fLowSpeedTractionLossMult'),
        }
    end
    local o = modified[veh]
    SetVehicleHandlingFloat(veh, 'CHandlingData', 'fTractionCurveMax', o.max * factor)
    SetVehicleHandlingFloat(veh, 'CHandlingData', 'fTractionCurveMin', o.min * factor)
    SetVehicleHandlingFloat(veh, 'CHandlingData', 'fLowSpeedTractionLossMult', o.loss * (2.0 - factor))
end

-- Grip pruefen (1x pro Sekunde)
CreateThread(function()
    while true do
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        local factor = 1.0
        if RWC.snowy and not RWC.indoors then
            factor = (RWC.weather == 'BLIZZARD') and S.blizzardGripFactor or S.gripFactor
        end

        if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped and factor < 1.0 then
            local cls = GetVehicleClass(veh)
            -- Boote, Helis, Flugzeuge, Zuege nicht anfassen
            if cls ~= 14 and cls ~= 15 and cls ~= 16 and cls ~= 21 then
                if currentFactor ~= factor or not modified[veh] then
                    applyGrip(veh, factor)
                end
            end
        elseif next(modified) then
            restoreAll()
        end
        currentFactor = factor
        Wait(1000)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then restoreAll() end
end)

-- Ausrutschen (1x pro Sekunde wuerfeln)
CreateThread(function()
    while true do
        Wait(1000)
        if RWC.snowy and not RWC.indoors then
            local ped = PlayerPedId()
            if IsPedOnFoot(ped) and IsPedSprinting(ped) and not IsPedRagdoll(ped) then
                local chance = S.slipChancePerSecond * (RWC.weather == 'BLIZZARD' and 1.8 or 1.0)
                if math.random() < chance then
                    SetPedToRagdoll(ped, 1200, 1800, 0, false, false, false)
                    RWC.toast('Du bist auf dem Schnee ausgerutscht!', 'warning')
                end
            end
        end
    end
end)

-- Jeden Frame: Laufgeschwindigkeit + Verkehr
CreateThread(function()
    while true do
        local active = (RWC.snowy and not RWC.indoors) or RWC.coldMoveRate < 1.0 or (RWC.sand or 0) > 0.3
        if not active then
            Wait(500)
        else
            local ped = PlayerPedId()
            local rate = 1.0
            if RWC.snowy and not RWC.indoors then
                rate = (RWC.weather == 'BLIZZARD') and 0.82 or 0.9
                SetVehicleDensityMultiplierThisFrame(S.npcTrafficFactor)
                SetRandomVehicleDensityMultiplierThisFrame(S.npcTrafficFactor)
                SetParkedVehicleDensityMultiplierThisFrame(1.0)
            end
            if (RWC.sand or 0) > 0.3 then rate = math.min(rate, 1.0 - 0.15 * RWC.sand) end
            rate = math.min(rate, RWC.coldMoveRate)
            if IsPedOnFoot(ped) and rate < 1.0 then
                SetPedMoveRateOverride(ped, rate)
            end
            Wait(0)
        end
    end
end)
