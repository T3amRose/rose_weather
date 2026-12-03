-- rose_weather | Client: Temperatur & Unterkuehlung
-- Temperatur = Zone + Wetter + Tageszeit + Hoehe + Schnee + Windchill.
-- Auf dem Gipfel des Mount Chiliad ist es immer eiskalt. Wer zu lange draussen bleibt,
-- zittert, wird langsamer, bekommt Frost am Bildschirm und verliert Leben.
-- Aufwaermen: Fahrzeug mit laufendem Motor oder Innenraum.

local T, C = Config.Temperature, Config.Cold

RWC.temperature = 20.0
RWC.feltTemp = 20.0
RWC.cold = 0.0          -- Unterkuehlung 0-100
RWC.coldStage = 0

local function nightFactor(minutes)
    -- 0 mittags, 1 um 3 Uhr nachts (weicher Verlauf)
    local h = minutes / 60.0
    return (math.cos((h - 3.0) / 24.0 * 2.0 * math.pi) + 1.0) / 2.0
end

local function computeTemperature(ped)
    local zone = RWC.ZoneById[RWC.zoneId]
    local wt = Config.WeatherTypes[RWC.weather] or Config.WeatherTypes.CLEAR
    local st = RWC.state()
    local coords = GetEntityCoords(ped)

    local t
    local real = GlobalState.rwTemps and GlobalState.rwTemps[RWC.zoneId]
    if real and real.temp then
        -- Echte Temperatur aus Schleswig-Holstein (Tag/Nacht steckt schon drin)
        t = real.temp + (wt.temp or 0) * (Config.RealTemperature.weatherInfluence or 0.25)
    else
        -- Ersatz: ueberall gleiche Grundtemperatur
        t = (zone and zone.baseTemp or T.base) + (wt.temp or 0) * (T.weatherInfluence or 1.0)
        t = t - T.nightDrop * nightFactor(RWC.minutes())
    end

    if coords.z > T.altitudeStart then
        t = t - (coords.z - T.altitudeStart) * T.altitudePerMeter
    end
    if st.snow and not wt.sand then
        t = t - T.globalSnowDrop
    end
    if RWC.onSummit then
        t = math.min(t, Config.Summit.temp)
    end
    return t
end

local function feltTemperature(ped, ambient)
    if RWC.indoors then return T.interior end
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then
        local cls = GetVehicleClass(veh)
        local open = cls == 8 or cls == 13 or cls == 14 -- Motorrad, Fahrrad, Boot
        if GetIsVehicleEngineRunning(veh) and cls ~= 8 and cls ~= 13 then
            return math.min(21.0, ambient + T.vehicleHeater)
        end
        if not open then return ambient + 6.0 end
    end
    -- Windchill (ohne Boeen, damit der Wert nicht springt)
    local felt = ambient - (RWC.windBase or 0) * 7.0
    -- Nass (Schwimmen / Regen) = kaelter
    if IsPedSwimming(ped) or IsEntityInWater(ped) then felt = felt - 8.0 end
    return felt
end

-- Langsam auf den Zielwert zugehen: kleine Unterschiede sehr gemaechlich,
-- grosse (Gipfel) etwas schneller, damit man nicht ewig warten muss
local function approach(current, target)
    if not current then return target end
    local diff = target - current
    local step = math.max(T.changePerSecond or 0.02, math.abs(diff) * 0.01)
    if math.abs(diff) <= step then return target end
    return current + (diff > 0 and step or -step)
end

local shaking = false
local function setShiver(amount)
    if amount > 0 and not RWC.quakeActive then
        if not shaking then
            ShakeGameplayCam('HAND_SHAKE', amount)
            shaking = true
        end
        SetGameplayCamShakeAmplitude(amount)
    elseif shaking then
        if not RWC.quakeActive then StopGameplayCamShaking(false) end
        shaking = false
    end
end

local lastStage = 0
local damageTimer = 0
local smoothAmbient = nil

CreateThread(function()
    while true do
        Wait(1000)
        local ped = PlayerPedId()
        smoothAmbient = approach(smoothAmbient, computeTemperature(ped))
        local ambient = smoothAmbient
        local felt = feltTemperature(ped, ambient)
        RWC.temperature = ambient
        RWC.feltTemp = felt

        if not C.enabled or IsEntityDead(ped) then
            RWC.cold = 0.0
        elseif felt < C.threshold then
            RWC.cold = math.min(100.0, RWC.cold + (C.threshold - felt) * C.gainPerDegree)
        else
            local rec = C.recoverPerSecond * (felt > 15 and 2.0 or 1.0)
            RWC.cold = math.max(0.0, RWC.cold - rec)
        end

        local c = RWC.cold
        local stage = (c >= C.damageAt and 3) or (c >= C.slowAt and 2) or (c >= C.shiverAt and 1) or 0
        RWC.coldStage = stage

        -- Zittern
        setShiver(stage >= 1 and (0.15 + (c - C.shiverAt) / 100.0 * 0.9) or 0)

        -- Langsamer
        RWC.coldMoveRate = stage >= 2 and (0.92 - (c - C.slowAt) / 100.0 * 0.5) or 1.0

        -- Schaden
        if stage >= 3 then
            damageTimer = damageTimer + 1
            if damageTimer >= 3 then
                damageTimer = 0
                local hp = GetEntityHealth(ped)
                local newHp = hp - C.damage
                if C.minHealth > 0 then newHp = math.max(newHp, C.minHealth) end
                if newHp < hp then SetEntityHealth(ped, newHp) end
            end
        else
            damageTimer = 0
        end

        -- Hinweise nur beim Verschlechtern
        if stage > lastStage then
            if stage == 1 then RWC.toast('Dir wird kalt. Such dir Wärme!', 'info')
            elseif stage == 2 then RWC.toast('Du frierst stark – deine Bewegungen werden langsam.', 'warning')
            elseif stage == 3 then RWC.toast('Unterkühlung! Steig in ein Fahrzeug oder geh rein!', 'error') end
        elseif stage == 0 and lastStage > 0 then
            RWC.toast('Dir ist wieder warm.', 'success')
        end
        lastStage = stage
    end
end)
