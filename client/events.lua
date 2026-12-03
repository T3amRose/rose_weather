-- rose_weather | Client: Unwetter
-- Tornado, Meteorhagel, Tsunami, Hurrikan, Erdbeben, Sandsturm.
-- Jeder Client rechnet Position/Verlauf aus Startzeit + Parametern selbst.
-- Kraefte wirken nur auf Dinge, die dieser Client kontrolliert (eigener Ped/Fahrzeug,
-- nicht vernetzte Weltobjekte, vernetzte Entities mit Kontrolle) -> keine Kaempfe ums Netz.

local Current = {}   -- aktuelle Liste aus GlobalState
local Running = {}   -- [id] = true, solange ein Handler laeuft
local Handlers = {}
local P = Config.Particles

---------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------
local function alive(ev) return Current[ev.id] ~= nil end

-- Lokale Startzeit (ms), damit Bewegung fluessig ist
local function localStart(ev)
    local age = GetCloudTimeAsInt() - (ev.start or 0)
    if age < 0 or age > 7200 then age = 0 end
    return GetGameTimer() - age * 1000
end

local function since(t0) return (GetGameTimer() - t0) / 1000.0 end

local function dist2d(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return math.sqrt(dx * dx + dy * dy)
end

local function loadPtfx(dict)
    if HasNamedPtfxAssetLoaded(dict) then return true end
    RequestNamedPtfxAsset(dict)
    local t = GetGameTimer() + 3000
    while not HasNamedPtfxAssetLoaded(dict) and GetGameTimer() < t do Wait(0) end
    return HasNamedPtfxAssetLoaded(dict)
end

local function loadModel(hash)
    if HasModelLoaded(hash) then return true end
    RequestModel(hash)
    local t = GetGameTimer() + 4000
    while not HasModelLoaded(hash) and GetGameTimer() < t do Wait(0) end
    return HasModelLoaded(hash)
end

local function burst(fx, x, y, z, scale)
    if not loadPtfx(fx.dict) then return end
    UseParticleFxAssetNextCall(fx.dict)
    StartParticleFxNonLoopedAtCoord(fx.name, x, y, z, 0.0, 0.0, 0.0, scale or 1.0, false, false, false)
end

local function groundZ(x, y, fallback)
    local ok, z = GetGroundZFor_3dCoord(x, y, 1000.0, false)
    if ok then return z end
    return fallback
end

-- Unsichtbarer Traeger fuer Partikel, die sich bewegen sollen
local function makeAnchor(x, y, z)
    local hash = joaat('prop_golf_ball')
    if not loadModel(hash) then return nil end
    local obj = CreateObjectNoOffset(hash, x, y, z, false, false, false)
    SetEntityCollision(obj, false, false)
    FreezeEntityPosition(obj, true)
    SetEntityAlpha(obj, 0, false) -- unsichtbar, aber Partikel bleiben sichtbar
    SetModelAsNoLongerNeeded(hash)
    return obj
end

local function attachFx(obj, fx, scale)
    if not obj or not loadPtfx(fx.dict) then return nil end
    UseParticleFxAssetNextCall(fx.dict)
    return StartParticleFxLoopedOnEntity(fx.name, obj, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, scale, false, false, false)
end

-- Alles Bewegliche um einen Punkt (Fahrzeuge, NPCs, lose Objekte)
local function scanEntities(cx, cy, radius)
    local list = {}
    local r2 = radius * radius
    local function add(pool, kind)
        for _, e in ipairs(GetGamePool(pool)) do
            local c = GetEntityCoords(e)
            local dx, dy = c.x - cx, c.y - cy
            if dx * dx + dy * dy < r2 then list[#list + 1] = { ent = e, kind = kind } end
        end
    end
    add('CVehicle', 'veh')
    add('CPed', 'ped')
    for _, o in ipairs(GetGamePool('CObject')) do
        if not IsEntityAttached(o) and (RWC.PropFactor[GetEntityModel(o)] or NetworkGetEntityIsNetworked(o)) then
            local c = GetEntityCoords(o)
            local dx, dy = c.x - cx, c.y - cy
            if dx * dx + dy * dy < r2 then list[#list + 1] = { ent = o, kind = 'obj' } end
        end
    end
    return list
end

local function wakeObject(ent)
    FreezeEntityPosition(ent, false)
    SetEntityDynamic(ent, true)
    ActivatePhysics(ent)
end

local function headingOf(vx, vy) return math.deg(math.atan(-vx, vy)) % 360 end

local function cleanupFx(handles, anchors)
    for _, h in ipairs(handles) do if h then StopParticleFxLooped(h, false) end end
    for _, a in ipairs(anchors) do if a and DoesEntityExist(a) then DeleteEntity(a) end end
end

-- Fuer client/sky.lua (Himmelseffekte)
RWC.evUtil = {
    alive = alive, localStart = localStart, since = since, dist2d = dist2d, groundZ = groundZ,
    makeAnchor = makeAnchor, attachFx = attachFx, cleanupFx = cleanupFx, burst = burst,
}
function RWC.registerHandler(evType, fn)
    Handlers[evType] = fn
    if RWC.resync then RWC.resync() end
end

---------------------------------------------------------------------
-- TORNADO
---------------------------------------------------------------------
Handlers.tornado = function(ev)
    local c = Config.Events.tornado
    local t0 = localStart(ev)
    local anchors, handles = {}, {}
    local layers = 11
    local visible = false
    local nextScan, nextDebris, nextGround, nextDust = 0, 0, 0, 0
    local ents = {}
    local gz = nil
    local myPed = PlayerPedId()

    local function hideVisuals()
        cleanupFx(handles, anchors)
        anchors, handles = {}, {}
        visible = false
    end

    while alive(ev) do
        local t = since(t0)
        local now = GetGameTimer()
        local env = RW.envelope(t, ev.duration, 12.0, 15.0)
        local tx, ty = RW.pathPos(ev, t)
        myPed = PlayerPedId()
        local pos = GetEntityCoords(myPed)
        local d = dist2d(pos.x, pos.y, tx, ty)

        if d > 1600.0 then
            if visible then hideVisuals() end
            RWC.setOverride(ev.id, nil)
            RWC.setWindSource(ev.id, nil)
            Wait(500)
        else
            if now >= nextGround or not gz then
                gz = groundZ(tx, ty, gz or pos.z)
                nextGround = now + 500
            end

            -- Sichtbare Saeule
            if not visible then
                for i = 0, layers - 1 do
                    local a = makeAnchor(tx, ty, gz + i * (c.height / layers))
                    anchors[#anchors + 1] = a
                    local fx = (i == 0) and P.tornadoBase or P.tornadoColumn
                    handles[#handles + 1] = attachFx(a, fx, 2.0 + i * 0.9) -- oben groessere Wolken
                end
                visible = true
            end
            local radius = ev.radius * (0.6 + 0.4 * env)
            -- Rauchwolken folgen der Trichterform (unten eng, oben weit) und kreisen darin
            local funnelH = (Config.Sky.tornado and Config.Sky.tornado.height) or c.height
            for i, a in ipairs(anchors) do
                if a and DoesEntityExist(a) then
                    local f = (i - 1) / math.max(1, layers - 1)
                    local h = f * funnelH * 0.9
                    local spin = t * 2.2 + i * 0.8
                    local r = RWC.tornadoRadiusAt(f * 0.9, radius) * 0.55
                    SetEntityCoordsNoOffset(a, tx + math.cos(spin) * r, ty + math.sin(spin) * r, gz + h, false, false, false)
                end
            end
            -- Trichter (Textur) + Wolkendecke, siehe client/sky.lua
            RWC.drawTornado(tx, ty, gz, radius, t, env, ev.seed or 0)

            -- Truemmer fliegen am Boden im Kreis
            if now >= nextDebris and d < 900.0 then
                nextDebris = now + 140
                local ang = math.random() * math.pi * 2
                local rr = radius * (0.3 + math.random() * 0.6)
                burst(P.tornadoDebris, tx + math.cos(ang) * rr, ty + math.sin(ang) * rr, gz + 1.0 + math.random() * 6.0, 2.5)
            end
            -- Staubring am Fuss des Tornados
            if now >= nextDust and d < 1200.0 then
                nextDust = now + 180
                local ang = math.random() * math.pi * 2
                local rr = radius * (0.7 + math.random() * 0.5)
                burst(P.tornadoDust, tx + math.cos(ang) * rr, ty + math.sin(ang) * rr, gz + 0.5, 2.5 + math.random() * 1.5)
            end
            -- Blitze in der Naehe
            if d < 1200.0 and math.random() < (c.lightningChance or 0.003) * env then
                ForceLightningFlash()
            end

            -- Wetter & Wind in der Naehe
            if d < 700.0 then
                RWC.setOverride(ev.id, c.weather, 5)
                local toCenter = headingOf(tx - pos.x, ty - pos.y)
                RWC.setWindSource(ev.id, RW.clamp((1.0 - d / 700.0) * 1.2, 0.3, 1.0) * env, toCenter)
            else
                RWC.setOverride(ev.id, nil)
                RWC.setWindSource(ev.id, nil)
            end

            -- Physik: Sog, Drehung, Auftrieb
            local reach = radius * 2.2
            if d < reach + 80.0 then
                if now >= nextScan then
                    ents = scanEntities(tx, ty, reach)
                    nextScan = now + 400
                end
                local dt = GetFrameTime()
                for _, e in ipairs(ents) do
                    local ent = e.ent
                    if DoesEntityExist(ent) and RWC.controllable(ent) then
                        local isMe = ent == myPed
                        local skip = e.kind == 'ped' and IsPedAPlayer(ent) and not isMe
                        if not skip then
                            local p = GetEntityCoords(ent)
                            local dx, dy = tx - p.x, ty - p.y
                            local dd = math.max(1.0, math.sqrt(dx * dx + dy * dy))
                            if dd < reach then
                                local f = (1.0 - dd / reach) * env
                                local ix, iy = dx / dd, dy / dd
                                local sx, sy = -iy, ix
                                local height = p.z - gz
                                local lift = (dd < radius) and c.lift * f or c.lift * 0.2 * f
                                local pull = c.pull * f
                                if height > c.height * 0.55 then
                                    -- oben rausschleudern
                                    lift, pull = -2.0, -c.pull * 0.8
                                end
                                local tvx = sx * c.swirl * f + ix * pull
                                local tvy = sy * c.swirl * f + iy * pull
                                local v = GetEntityVelocity(ent)
                                local k = math.min(1.0, dt * (e.kind == 'veh' and 1.2 or 2.0))

                                if e.kind == 'ped' then
                                    if f > 0.25 and not IsPedRagdoll(ent) and not IsPedInAnyVehicle(ent, false) then
                                        SetPedToRagdoll(ent, 4000, 6000, 0, false, false, false)
                                    end
                                    if IsPedRagdoll(ent) then
                                        SetEntityVelocity(ent, v.x + (tvx - v.x) * k, v.y + (tvy - v.y) * k, v.z + lift * dt * 2.0)
                                    end
                                elseif e.kind == 'veh' then
                                    SetEntityVelocity(ent, v.x + (tvx - v.x) * k, v.y + (tvy - v.y) * k, v.z + lift * dt)
                                    if c.damageVehicles and f > 0.5 and math.random() < 0.01 then
                                        SmashVehicleWindow(ent, math.random(0, 7))
                                    end
                                else
                                    wakeObject(ent)
                                    SetEntityVelocity(ent, v.x + (tvx - v.x) * k, v.y + (tvy - v.y) * k, v.z + lift * dt * 1.5)
                                end
                            end
                        end
                    end
                end
                if d < radius * 1.5 then ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', 0.02) end
                Wait(0)
            else
                Wait(0) -- jedes Bild zeichnen, sonst flackert der Trichter
            end
        end
    end

    hideVisuals()
    RWC.setOverride(ev.id, nil)
    RWC.setWindSource(ev.id, nil)
end

---------------------------------------------------------------------
-- METEORHAGEL (einzelne Einschlaege kommen per Server-Event)
-- Im Flug: Glutkern, Flammenschweif, Rauchfahne, Feuerballen, Funken, echtes Licht.
-- Ton: tiefes Grollen im Anflug (lauter je naeher), Einschlag = GTA-Explosion.
-- Dazu Sternschnuppen am Himmel.
---------------------------------------------------------------------
local rockHash
local function getRock()
    if rockHash then return rockHash end
    for _, name in ipairs(Config.Events.meteor.rockModels) do
        local h = joaat(name)
        if IsModelInCdimage(h) then rockHash = h return h end
    end
end

-- Wie viele Einschlag-Feuer gerade brennen (Budget gegen Abstuerze)
RWC.meteorFireCount = 0
RWC.meteorScriptFires = 0

-- Ton laeuft in der NUI-Seite (WebAudio), hier nur Lautstaerke + Richtung
local soundSeq = 0
local function meteorSound(msg)
    local s = Config.Events.meteor.sound
    if not s or not s.enabled then return end
    msg.action = 'meteorSound'
    SendNUIMessage(msg)
end

-- Entfernung zur Kamera und links/rechts (-1 .. 1)
local function hearing(x, y, z)
    local cam = GetGameplayCamCoord()
    local rot = GetGameplayCamRot(2)
    local dx, dy, dz = x - cam.x, y - cam.y, z - cam.z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    local flat = math.sqrt(dx * dx + dy * dy)
    local h = math.rad(rot.z)
    local pan = flat > 1.0 and ((dx * math.cos(h) + dy * math.sin(h)) / flat) or 0.0
    return d, RW.clamp(pan, -1.0, 1.0)
end

local function loudness(d, range, boost)
    local s = Config.Events.meteor.sound
    local k = RW.clamp(1.0 - d / range, 0.0, 1.0)
    return (s.volume or 0.8) * k * k * (boost or 1.0)
end

local function lightAt(x, y, z, l, mult)
    DrawLightWithRange(x, y, z, l.r, l.g, l.b, l.range * (mult or 1.0), l.intensity * (mult or 1.0))
end

local function orient(ent, dx, dy, dz)
    local flat = math.sqrt(dx * dx + dy * dy)
    local heading = math.deg(math.atan(-dx, dy))
    local pitch = math.deg(math.atan(dz, flat))
    SetEntityRotation(ent, pitch, 0.0, heading, 2, true)
end

-- Fuer client/sky.lua (Sternschnuppen)
RWC.meteorSound, RWC.hearing, RWC.loudness, RWC.orient = meteorSound, hearing, loudness, orient

RegisterNetEvent('rose_weather:meteorImpact', function(m)
    local c = Config.Events.meteor
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    local d = dist2d(pos.x, pos.y, m.x, m.y)
    local isOwner = m.owner == GetPlayerServerId(PlayerId())
    if d > c.visibleRange and not isOwner then return end

    CreateThread(function()
        RequestCollisionAtCoord(m.x, m.y, pos.z)
        local gz = groundZ(m.x, m.y, nil)
        local tries = 0
        while not gz and tries < 10 do
            Wait(100)
            gz = groundZ(m.x, m.y, nil)
            tries = tries + 1
        end
        gz = gz or pos.z

        local water, wz = GetWaterHeight(m.x, m.y, gz + 50.0)
        local hitZ = (water and wz > gz) and wz or gz
        local big = m.big == true
        local size = big and 1.8 or 1.0

        -- Flacher Einflug von schraeg oben
        local a = math.rad(m.angle or 0)
        local sx = m.x - math.cos(a) * (c.startDistance or 650.0)
        local sy = m.y - math.sin(a) * (c.startDistance or 650.0)
        local sz = hitZ + (c.startHeight or 520.0)
        local dirx, diry, dirz = m.x - sx, m.y - sy, hitZ - sz
        local dirLen = math.max(1.0, math.sqrt(dirx * dirx + diry * diry + dirz * dirz))
        local ux, uy, uz = dirx / dirLen, diry / dirLen, dirz / dirLen -- Einheitsvektor Flugrichtung

        -- Stein (dreht sich) + Traeger fuer gerichtete Effekte (dreht sich nicht)
        local hash = getRock()
        local rock, rockFx = nil, {}
        if hash and loadModel(hash) then
            rock = CreateObjectNoOffset(hash, sx, sy, sz, false, false, false)
            SetEntityCollision(rock, false, false)
            FreezeEntityPosition(rock, true)
            rockFx[#rockFx + 1] = attachFx(rock, P.meteorFire, 1.4 * size)
            SetModelAsNoLongerNeeded(hash)
        end
        local anchor = makeAnchor(sx, sy, sz)
        local flightFx = {}
        if anchor then
            orient(anchor, dirx, diry, dirz)
            flightFx[#flightFx + 1] = attachFx(anchor, P.meteorGlow, 3.0 * size)
            flightFx[#flightFx + 1] = attachFx(anchor, P.meteorFlame, 4.0 * size)
            flightFx[#flightFx + 1] = attachFx(anchor, P.meteorTrail, 1.0 * size)
        end

        -- Ton: Anflug
        soundSeq = soundSeq + 1
        local sid = 'm' .. soundSeq
        local flightSec = m.flight or c.flightTime or 5.0
        local range = (c.sound and c.sound.audibleRange) or 1200.0
        local hd, hp = hearing(sx, sy, sz)
        meteorSound({ type = 'start', id = sid, kind = 'meteor', big = big, flight = flightSec,
            gain = loudness(hd, range, big and 1.3 or 1.0), pan = hp })

        -- Leuchtender Streifen am Himmel
        -- Breite passend zum Stein (echte Modellgroesse)
        local ts = Config.Sky.meteorTrail
        local rockR = 2.0
        if hash then
            local mn, mx = GetModelDimensions(hash)
            rockR = math.max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z) * 0.5
        end
        local tw = rockR * (ts.rockFactor or 1.0) * (big and (ts.bigFactor or 1.15) or 1.0)
        tw = RW.clamp(tw, ts.minWidth or 1.2, ts.maxWidth or 5.0)
        local trail = RWC.newTrail({
            points = ts.points, step = ts.step, width = tw,
            head = ts.head, mid = ts.mid, tail = ts.tail,
            glowAlpha = ts.glowAlpha, coreAlpha = ts.coreAlpha, dieMs = ts.dieMs,
            layers = ts.layers, tailWidth = ts.tailWidth, taper = ts.taper,
        })

        local flight = flightSec * 1000
        local s = GetGameTimer()
        local nextBurst, nextSpark, nextSound = 0, 0, 0
        while GetGameTimer() - s < flight do
            local now = GetGameTimer()
            local k = (now - s) / flight
            local x, y, z = RW.lerp(sx, m.x, k), RW.lerp(sy, m.y, k), RW.lerp(sz, hitZ, k)
            if rock then
                SetEntityCoordsNoOffset(rock, x, y, z, false, false, false)
                SetEntityRotation(rock, k * 900.0, k * 500.0, 0.0, 2, true)
            end
            if anchor then SetEntityCoordsNoOffset(anchor, x, y, z, false, false, false) end
            RWC.trailMove(trail, x, y, z)

            -- Licht: wird beim Naeherkommen heller
            lightAt(x, y, z, c.light, (0.6 + 0.6 * k) * size)

            -- Feuerballen und Funken hinter dem Meteor
            if now >= nextBurst then
                nextBurst = now + (big and 70 or 110)
                local back = 4.0 + math.random() * 6.0 -- ein paar Meter hinter dem Stein
                burst(P.meteorBurst, x - ux * back, y - uy * back, z - uz * back, (0.9 + math.random() * 0.6) * size)
            end
            if now >= nextSpark then
                nextSpark = now + 160
                burst(P.meteorSparks, x + (math.random() - 0.5) * 4, y + (math.random() - 0.5) * 4, z, 2.0 * size)
            end

            -- Ton nachfuehren
            if now >= nextSound then
                nextSound = now + 100
                local dd, pp = hearing(x, y, z)
                meteorSound({ type = 'update', id = sid, gain = loudness(dd, range, big and 1.3 or 1.0), pan = pp })
            end
            Wait(0)
        end

        -- Einschlag: nur der "Besitzer" erzeugt die (vernetzte) Explosion
        if isOwner then
            local e = big and c.explosion.big or c.explosion.normal
            AddExplosion(m.x, m.y, hitZ + 0.5, e, c.damage and 1.0 or 0.0, true, false, big and 1.5 or 0.6)
        end

        -- Anflug-Ton beenden (der Einschlag selbst klingt nach der GTA-Explosion)
        meteorSound({ type = 'impact', id = sid })
        RWC.trailEnd(trail) -- Streifen verblasst langsam

        -- Effekte am Boden
        cleanupFx(flightFx, { anchor })
        burst(P.meteorImpact, m.x, m.y, hitZ + 0.5, 3.0 * size)
        burst(P.meteorDust, m.x, m.y, hitZ + 0.5, 2.0 * size)
        burst(P.meteorBurst, m.x, m.y, hitZ + 1.5, 3.0 * size)
        for i = 1, (big and 6 or 3) do
            local ra = math.random() * math.pi * 2
            local rr = math.random() * 6.0 * size
            burst(P.meteorSparks, m.x + math.cos(ra) * rr, m.y + math.sin(ra) * rr, hitZ + 0.5, 3.0 * size)
        end

        -- Mehr Feuer: Feuerbaelle beim Aufprall + Ring aus brennenden Stellen um den Krater
        -- WICHTIG: GTA hat feste Obergrenzen fuer Dauer-Partikel und Feuer. Wird die ueberschritten,
        -- stuerzt das Spiel ab. Darum gibt es ein festes Budget fuer alle Einschlaege zusammen.
        local fc = c.fire or {}
        local nd = dist2d(GetEntityCoords(PlayerPedId()).x, GetEntityCoords(PlayerPedId()).y, m.x, m.y)
        local groundFires, scriptFires, fireHolders = {}, {}, {}
        if fc.enabled ~= false and nd < (fc.maxDistance or 450.0) then
            for i = 1, (big and 4 or 2) do
                local ra, rr = math.random() * math.pi * 2, math.random() * 4.0 * size
                burst(P.meteorBurst, m.x + math.cos(ra) * rr, m.y + math.sin(ra) * rr, hitZ + 1.0 + math.random() * 3.0,
                    (2.0 + math.random() * 1.5) * size)
            end
            local wanted = big and (fc.big or 5) or (fc.normal or 3)
            local free = math.max(0, (fc.maxGroundFires or 24) - RWC.meteorFireCount)
            local count = math.min(wanted, free)
            local radius = big and (fc.radiusBig or 9.0) or (fc.radius or 5.0)
            -- WICHTIG: Der Feuer-Effekt ist fuer ein Objekt gebaut. Frei an einer Koordinate gestartet
            -- bringt er GTA zum Absturz (Crash "washington-montana-delta") -> immer an einen
            -- unsichtbaren Traeger haengen, genau wie am Stein.
            for i = 1, count do
                local ra = (i / count) * math.pi * 2 + math.random() * 0.6
                local rr = radius * (0.35 + math.random() * 0.65)
                local fx, fy = m.x + math.cos(ra) * rr, m.y + math.sin(ra) * rr
                local holder = makeAnchor(fx, fy, hitZ + 0.2)
                if holder then
                    local h = attachFx(holder, P.meteorFire, (0.8 + math.random() * 1.0) * size)
                    if h and h ~= 0 then groundFires[#groundFires + 1] = h end
                    fireHolders[#fireHolders + 1] = holder
                    RWC.meteorFireCount = RWC.meteorFireCount + 1
                end
            end
            -- Echtes GTA-Feuer: standardmaessig AUS (wird an alle Spieler uebertragen -> Absturzgefahr).
            -- Wenn an: nur der Besitzer, sehr wenige, ohne Ausbreitung.
            if isOwner and fc.real and RWC.meteorScriptFires < (fc.maxRealFires or 4) then
                local fx, fy = m.x + (math.random() - 0.5) * radius, m.y + (math.random() - 0.5) * radius
                scriptFires[1] = StartScriptFire(fx, fy, hitZ, 1, false)
                RWC.meteorScriptFires = RWC.meteorScriptFires + 1
            end
        end

        -- Feuer nach der Brenndauer sicher wieder freigeben
        local function releaseFires()
            if #fireHolders > 0 then
                cleanupFx(groundFires, fireHolders)
                RWC.meteorFireCount = math.max(0, RWC.meteorFireCount - #fireHolders)
            end
            for _, f in ipairs(scriptFires) do RemoveScriptFire(f) end
            RWC.meteorScriptFires = math.max(0, RWC.meteorScriptFires - #scriptFires)
            groundFires, scriptFires, fireHolders = {}, {}, {}
        end
        local shakeRange = big and 450.0 or 250.0
        if nd < shakeRange then
            ShakeGameplayCam('LARGE_EXPLOSION_SHAKE', (big and 0.8 or 0.35) * (1.0 - nd / shakeRange))
        end

        -- Kurzer greller Lichtblitz
        local flash = c.impactFlash
        if flash then
            local fs = GetGameTimer()
            while GetGameTimer() - fs < flash.ms do
                local f = 1.0 - (GetGameTimer() - fs) / flash.ms
                DrawLightWithRange(m.x, m.y, hitZ + 3.0, 255, 170, 90, flash.range * size, flash.intensity * f * size)
                Wait(0)
            end
        end

        local burn = ((c.burnTime and (big and c.burnTime.big or c.burnTime.normal)) or 40) * 1000

        -- Glutstein landet: fest im Boden. Kollision erst nach der Explosion und nur,
        -- wenn gerade kein Spieler/Fahrzeug darin steckt (sonst Physik-Probleme).
        if rock then
            SetEntityRotation(rock, math.random(-20, 20) + 0.0, math.random(-20, 20) + 0.0, math.random(0, 359) + 0.0, 2, true)
            SetEntityCoordsNoOffset(rock, m.x, m.y, hitZ - (big and 0.8 or 0.4), false, false, false)
            -- Rauch nur in der Naehe (spart Partikel)
            if nd < (fc.maxDistance or 450.0) then
                rockFx[#rockFx + 1] = attachFx(rock, P.meteorSmoke, big and 1.2 or 0.7)
            else
                cleanupFx(rockFx, {})
                rockFx = {}
            end
            local collisionOn = false
            local bs = GetGameTimer()
            local lightOn = nd < 600.0
            while GetGameTimer() - bs < burn do
                local now = GetGameTimer()
                if not collisionOn and c.rockCollision ~= false and now - bs > 2500 then
                    local p = GetEntityCoords(PlayerPedId())
                    local free = #(vector3(p.x, p.y, p.z) - vector3(m.x, m.y, hitZ)) > (big and 6.0 or 4.0)
                    local veh = GetClosestVehicle(m.x, m.y, hitZ, big and 6.0 or 4.0, 0, 70)
                    if free and (not veh or veh == 0) then
                        FreezeEntityPosition(rock, true)  -- bleibt liegen, wird nicht weggeschoben
                        SetEntityCollision(rock, true, true)
                        collisionOn = true
                    end
                end
                -- Glut flackert und wird schwaecher (nur in der Naehe sichtbar -> nur dort zeichnen)
                if lightOn then
                    local f = 1.0 - (now - bs) / burn
                    local flicker = 0.75 + math.random() * 0.25
                    DrawLightWithRange(m.x, m.y, hitZ + 1.5, 255, 90, 20, 18.0 * size, 6.0 * f * flicker * size)
                    Wait(0)
                else
                    Wait(500)
                end
            end
            -- Feuer aus, Stein bleibt noch eine Weile als Hindernis liegen
            cleanupFx(rockFx, {})
            releaseFires()
            local stay = math.max(0, (c.rockStay or 180) * 1000 - burn)
            if stay > 0 then Wait(stay) end
            if DoesEntityExist(rock) then DeleteEntity(rock) end
        else
            -- Kein Stein-Modell gefunden: Feuer trotzdem nach der Brenndauer loeschen
            Wait(burn)
            releaseFires()
        end
    end)
end)

-- Sternschnuppen am Himmel, solange der Schauer laeuft (Code in client/sky.lua)
Handlers.meteor = function(ev)
    local c = Config.Events.meteor
    local ss = c.shootingStars
    if not ss or not ss.enabled then return end
    local active = 0
    while alive(ev) do
        local pos = GetEntityCoords(PlayerPedId())
        if dist2d(pos.x, pos.y, ev.x, ev.y) < ev.radius + c.visibleRange and active < ss.maxAtOnce then
            active = active + 1
            CreateThread(function()
                -- tagsueber etwas schwaecher, nachts voll
                local bright = 0.55 + 0.45 * RWC.nightFactor()
                local ok, err = pcall(RWC.shootingStar, ev.x, ev.y, ev.radius * 1.6, bright)
                if not ok then RW.debug('Sternschnuppe: ' .. tostring(err)) end
                active = active - 1
            end)
        end
        Wait(math.floor(60000 / ss.perMinute * (0.4 + math.random() * 1.2)))
    end
end

---------------------------------------------------------------------
-- TSUNAMI
---------------------------------------------------------------------
local function oceanWaves(level)
    if SetDeepOceanScaler then
        if level then SetDeepOceanScaler(level) elseif ResetDeepOceanScaler then ResetDeepOceanScaler() else SetDeepOceanScaler(1.0) end
    end
end

Handlers.tsunami = function(ev)
    local c = Config.Events.tsunami
    local t0 = localStart(ev)
    local dx, dy = RW.dir(ev.heading)
    local px, py = -dy, dx
    local half = ev.width / 2
    local nextSplash, nextScan = 0, 0
    local ents = {}
    local hitNotified = false

    while alive(ev) do
        local t = since(t0)
        local now = GetGameTimer()
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        local rx, ry = pos.x - ev.x, pos.y - ev.y
        local along = rx * dx + ry * dy
        local across = rx * px + ry * py
        local nearCoast = math.abs(across) < half + 400 and along > -400 and along < ev.reach + 400

        if t < ev.warn then
            -- Vorwarnphase: Meer wird unruhig
            if nearCoast then
                RWC.setOverride(ev.id, c.weather, 4)
                RWC.setWindSource(ev.id, 0.55, ev.heading)
                oceanWaves(1.0 + 4.0 * (t / ev.warn))
                RWC.hudCountdown = { label = 'Tsunami', seconds = math.floor(ev.warn - t) }
            end
            Wait(250)
        else
            local front = (t - ev.warn) * ev.speed
            RWC.hudCountdown = nil
            if front > ev.reach + c.band then
                -- Welle ist durch, Wasser beruhigt sich
                oceanWaves(2.0)
                Wait(500)
            elseif nearCoast then
                RWC.setOverride(ev.id, c.weather, 4)
                RWC.setWindSource(ev.id, 0.75, ev.heading)
                oceanWaves(10.0)

                -- Sichtbare Wellenfront (Gischt entlang der Linie)
                local frontDist = math.abs(along - front)
                if frontDist < 700.0 and now >= nextSplash then
                    nextSplash = now + 300
                    for k = -10, 10 do
                        local off = across + k * 28.0
                        if math.abs(off) < half then
                            local wx = ev.x + dx * front + px * off
                            local wy = ev.y + dy * front + py * off
                            local wz = math.max(groundZ(wx, wy, 0.0), 0.0)
                            burst(P.waveSplash, wx, wy, wz + 1.0, 7.0 + math.random() * 4.0)
                        end
                    end
                end

                -- Kraft auf alles in der Welle
                if frontDist < 300.0 then
                    if now >= nextScan then
                        ents = scanEntities(pos.x, pos.y, 180.0)
                        nextScan = now + 500
                    end
                    local dt = GetFrameTime()
                    for _, e in ipairs(ents) do
                        local ent = e.ent
                        if DoesEntityExist(ent) and RWC.controllable(ent) and not (e.kind == 'ped' and IsPedAPlayer(ent) and ent ~= ped) then
                            local p = GetEntityCoords(ent)
                            local ea = (p.x - ev.x) * dx + (p.y - ev.y) * dy
                            local ec = (p.x - ev.x) * px + (p.y - ev.y) * py
                            if ea < front and ea > front - c.band and math.abs(ec) < half and p.z < c.maxHeight then
                                local v = GetEntityVelocity(ent)
                                local k = math.min(1.0, dt * 1.5)
                                local tvx, tvy = dx * c.push, dy * c.push
                                if e.kind == 'ped' then
                                    if not IsPedRagdoll(ent) and not IsPedInAnyVehicle(ent, false) then
                                        SetPedToRagdoll(ent, 5000, 7000, 0, false, false, false)
                                    end
                                    SetPedWetnessHeight(ent, 2.0)
                                    if IsPedRagdoll(ent) then
                                        SetEntityVelocity(ent, v.x + (tvx - v.x) * k, v.y + (tvy - v.y) * k, math.max(v.z, 1.5))
                                    end
                                    if ent == ped and not hitNotified then
                                        hitNotified = true
                                        SendNUIMessage({ action = 'flash', kind = 'water' })
                                    end
                                else
                                    if e.kind == 'obj' then wakeObject(ent) end
                                    SetEntityVelocity(ent, v.x + (tvx * 0.8 - v.x) * k, v.y + (tvy * 0.8 - v.y) * k, math.max(v.z, 0.8))
                                    if e.kind == 'veh' then SetVehicleEngineHealth(ent, math.max(100.0, GetVehicleEngineHealth(ent) - 2.0)) end
                                end
                            end
                        end
                    end
                    Wait(0)
                else
                    Wait(100)
                end
            else
                Wait(500)
            end
        end
    end

    RWC.hudCountdown = nil
    oceanWaves(nil)
    RWC.setOverride(ev.id, nil)
    RWC.setWindSource(ev.id, nil)
end

---------------------------------------------------------------------
-- HURRIKAN
---------------------------------------------------------------------
Handlers.hurricane = function(ev)
    local c = Config.Events.hurricane
    local t0 = localStart(ev)
    local flickerUntil = 0

    while alive(ev) do
        local t = since(t0)
        local env = RW.envelope(t, ev.duration, 40.0, 60.0)
        local hx, hy = RW.pathPos(ev, t)
        local pos = GetEntityCoords(PlayerPedId())
        local d = dist2d(pos.x, pos.y, hx, hy)
        local now = GetGameTimer()

        if d < ev.radius and env > 0.0 then
            local f
            if d < ev.eye then
                f = 0.05
                RWC.setOverride(ev.id, 'CLEARING', 6)   -- Auge des Sturms: ploetzlich ruhig
            else
                -- Am staerksten an der Augenwand, nach aussen schwaecher
                local r = (d - ev.eye) / (ev.radius - ev.eye)
                f = (1.0 - r) ^ 0.6
                if r < 0.15 then f = 1.0 end
                RWC.setOverride(ev.id, f > 0.15 and 'THUNDER' or 'RAIN', 6)
            end
            f = f * env

            -- Wind dreht gegen den Uhrzeigersinn um das Zentrum
            local vx, vy = pos.x - hx, pos.y - hy
            local tangent = headingOf(-vy, vx)
            RWC.setWindSource(ev.id, RW.clamp(0.35 + 0.7 * f, 0.0, 1.0), tangent)
            RWC.rainOverride = f > 0.15 and (0.4 + 0.6 * f) or nil
            oceanWaves(1.0 + 8.0 * f)

            if math.random() < c.lightningChance * f then ForceLightningFlash() end

            if c.blackoutFlicker and f > 0.45 then
                if now > flickerUntil and math.random() < 0.08 then
                    flickerUntil = now + math.random(200, 3500)
                end
                RWC.blackoutFlicker = now < flickerUntil
            else
                RWC.blackoutFlicker = false
            end
            RWC.hurricaneLevel = f
        else
            RWC.setOverride(ev.id, nil)
            RWC.setWindSource(ev.id, nil)
            RWC.rainOverride = nil
            RWC.blackoutFlicker = false
            RWC.hurricaneLevel = nil
        end
        Wait(1000)
    end

    RWC.setOverride(ev.id, nil)
    RWC.setWindSource(ev.id, nil)
    RWC.rainOverride = nil
    RWC.blackoutFlicker = false
    RWC.hurricaneLevel = nil
    oceanWaves(nil)
end

---------------------------------------------------------------------
-- ERDBEBEN
---------------------------------------------------------------------
RWC.quakeActive = false

Handlers.quake = function(ev)
    local c = Config.Events.quake
    local t0 = localStart(ev)
    local shaking = false
    local nextJolt, nextScan, nextDust, nextRagdoll = 0, 0, 0, 0
    local ents = {}
    local alarmed = {}
    local magFactor = RW.clamp((ev.magnitude - 2.0) / 6.0, 0.15, 1.25)

    while alive(ev) do
        local t = since(t0)
        local now = GetGameTimer()
        local env = RW.envelope(t, ev.duration, 3.0, 6.0)
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        local d = dist2d(pos.x, pos.y, ev.x, ev.y)
        local f = 0.0
        if d < ev.radius then
            -- Wellenartig: Stoesse kommen und gehen
            local pulse = 0.75 + 0.25 * math.sin(t * 3.1) * math.sin(t * 1.3)
            f = ((1.0 - d / ev.radius) ^ 1.3) * magFactor * env * pulse
        end

        if f > 0.02 then
            RWC.quakeActive = true
            local camAmp = f * (c.camShake or 0.2)
            if camAmp > 0.0 then
                if not shaking then
                    ShakeGameplayCam('ROAD_VIBRATION_SHAKE', camAmp)
                    shaking = true
                end
                SetGameplayCamShakeAmplitude(camAmp)
            end

            if now >= nextScan then
                ents = scanEntities(pos.x, pos.y, 60.0)
                nextScan = now + 600
            end

            -- Stoesse
            if now >= nextJolt then
                nextJolt = now + 140
                for _, e in ipairs(ents) do
                    local ent = e.ent
                    if DoesEntityExist(ent) and RWC.controllable(ent) and e.kind ~= 'ped' then
                        local v = GetEntityVelocity(ent)
                        local j = f * (e.kind == 'veh' and 1.6 or 2.4)
                        if e.kind == 'obj' then wakeObject(ent) end
                        SetEntityVelocity(ent, v.x + (math.random() - 0.5) * j, v.y + (math.random() - 0.5) * j,
                            v.z + math.random() * j * 0.9)
                        if e.kind == 'veh' and f > 0.3 and not alarmed[ent] and not IsPedInAnyVehicle(ped, false) then
                            alarmed[ent] = true
                            if GetPedInVehicleSeat(ent, -1) == 0 then
                                SetVehicleAlarm(ent, true)
                                StartVehicleAlarm(ent)
                            end
                        end
                        if e.kind == 'veh' and c.damageVehicles and f > 0.6 and math.random() < 0.02 then
                            SmashVehicleWindow(ent, math.random(0, 7))
                        end
                    end
                end
            end

            -- Umfallen
            if now >= nextRagdoll then
                nextRagdoll = now + 1000
                if f > 0.35 and IsPedOnFoot(ped) and not IsPedRagdoll(ped) and math.random() < (f - 0.3) * 0.35 then
                    SetPedToRagdoll(ped, 1500, 2500, 0, false, false, false)
                end
                -- NPCs, die wir kontrollieren
                for _, e in ipairs(ents) do
                    if e.kind == 'ped' and not IsPedAPlayer(e.ent) and RWC.controllable(e.ent) and f > 0.4 and math.random() < 0.15 then
                        SetPedToRagdoll(e.ent, 1500, 2500, 0, false, false, false)
                    end
                end
            end

            -- Staub
            if now >= nextDust and f > 0.25 and not RWC.indoors then
                nextDust = now + 450
                local a, r = math.random() * math.pi * 2, 5.0 + math.random() * 30.0
                local x, y = pos.x + math.cos(a) * r, pos.y + math.sin(a) * r
                burst(P.quakeDust, x, y, groundZ(x, y, pos.z - 1.0), 1.5 + f * 2.0)
            end
            Wait(0)
        else
            if shaking then StopGameplayCamShaking(true); shaking = false end
            RWC.quakeActive = false
            Wait(d < ev.radius + 200.0 and 100 or 1000)
        end
    end

    if shaking then StopGameplayCamShaking(true) end
    RWC.quakeActive = false
end

---------------------------------------------------------------------
-- SANDSTURM (laeuft immer, wenn das Zonenwetter SANDSTORM ist)
---------------------------------------------------------------------
CreateThread(function()
    local c = Config.Events.sandstorm
    local tcActive = false
    local damageTimer, coughTimer = 0, 0
    while true do
        local wt = Config.WeatherTypes[RWC.weather]
        local target = (wt and wt.sand and not RWC.indoors) and 1.0 or 0.0
        local veh = GetVehiclePedIsIn(PlayerPedId(), false)
        if veh ~= 0 and target > 0 then target = 0.6 end
        RWC.sand = RWC.sand + (target - RWC.sand) * 0.08

        if RWC.sand > 0.02 then
            if c.timecycle and c.timecycle ~= '' then
                if not tcActive then SetTimecycleModifier(c.timecycle); tcActive = true end
                SetTimecycleModifierStrength(RWC.sand * c.timecycleStrength)
            end
        elseif tcActive then
            ClearTimecycleModifier()
            tcActive = false
        end

        -- Ohne Maske und zu Fuss: Husten + leichter Schaden
        local ped = PlayerPedId()
        if c.damage and RWC.sand > 0.7 and veh == 0 and GetPedDrawableVariation(ped, 1) == 0 and not IsEntityDead(ped) then
            damageTimer = damageTimer + 0.25
            coughTimer = coughTimer + 0.25
            if damageTimer >= 6 then
                damageTimer = 0
                local hp = GetEntityHealth(ped)
                if hp > 140 then SetEntityHealth(ped, hp - 2) end
            end
            if coughTimer >= 14 then
                coughTimer = 0
                RequestAnimDict('timetable@gardener@smoking_joint')
                local tt = GetGameTimer() + 2000
                while not HasAnimDictLoaded('timetable@gardener@smoking_joint') and GetGameTimer() < tt do Wait(0) end
                if HasAnimDictLoaded('timetable@gardener@smoking_joint') then
                    TaskPlayAnim(ped, 'timetable@gardener@smoking_joint', 'idle_cough', 8.0, -8.0, 2500, 48, 0, false, false, false)
                end
                RWC.toast('Der Sand brennt in der Lunge – eine Maske würde helfen.', 'warning')
            end
        end
        Wait(250)
    end
end)

---------------------------------------------------------------------
-- Ereignisliste synchronisieren
---------------------------------------------------------------------
local function sync(list)
    Current = list or {}
    for id, ev in pairs(Current) do
        if not Running[id] and Handlers[ev.type] then
            Running[id] = true
            CreateThread(function()
                local ok, err = pcall(Handlers[ev.type], ev)
                if not ok then print('[rose_weather] Fehler in ' .. ev.type .. ': ' .. tostring(err)) end
                Running[id] = nil
            end)
        end
    end
end

-- Wenn spaeter ein Handler dazukommt (client/sky.lua), laufende Ereignisse nachholen
function RWC.resync() sync(GlobalState.rwEvents) end

AddStateBagChangeHandler('rwEvents', 'global', function(_, _, value)
    sync(value)
end)

CreateThread(function()
    Wait(1500)
    sync(GlobalState.rwEvents)
end)

function RWC.activeEvents() return Current end

---------------------------------------------------------------------
-- Warnmeldungen
---------------------------------------------------------------------
local function placeName(x, y)
    local zoneLabel = GetLabelText(GetNameOfZone(x, y, 0.0))
    local street = GetStreetNameFromHashKey(GetStreetNameAtCoord(x, y, 0.0))
    if zoneLabel and zoneLabel ~= 'NULL' and zoneLabel ~= '' then
        if street and street ~= '' then return street .. ', ' .. zoneLabel end
        return zoneLabel
    end
    return street ~= '' and street or 'unbekannt'
end

local function distText(x, y)
    local pos = GetEntityCoords(PlayerPedId())
    local d = dist2d(pos.x, pos.y, x, y)
    if d < 1000 then return ('%d m entfernt'):format(math.floor(d / 10) * 10) end
    return ('%.1f km entfernt'):format(d / 1000)
end

-- Laeuft rose_WarnAPP, spielt die den Alarmton (Handy) -> hier nur Banner, kein zweiter Ton
local function quiet() return GetResourceState('rose_WarnAPP') == 'started' end

RegisterNetEvent('rose_weather:alert', function(ev, phase)
    local cfg = Config.Events[ev.type]
    if not cfg then return end
    local title, text, siren = cfg.label, '', false
    local zone = ev.zone and RWC.ZoneById[ev.zone]

    if phase == 'stop' then
        if ev.type == 'aurora' or ev.type == 'starfall' then return end -- Himmelsereignis: keine Entwarnung
        title = 'Entwarnung: ' .. cfg.label
        text = 'Die Gefahr ist vorbei. Bleib trotzdem vorsichtig.'
        SendNUIMessage({ action = 'alert', title = title, text = text, icon = cfg.icon, level = 'info', siren = false, quiet = quiet() })
        return
    end

    if ev.type == 'tornado' then
        text = ('Tornado bei %s (%s). Sofort Schutz in Gebäuden suchen!'):format(placeName(ev.x, ev.y), distText(ev.x, ev.y))
        siren = true
    elseif ev.type == 'meteor' then
        text = ('Meteoritenschauer über %s (%s). Freie Flächen meiden!'):format(placeName(ev.x, ev.y), distText(ev.x, ev.y))
        siren = true
    elseif ev.type == 'tsunami' then
        text = ('Tsunami trifft in ca. %d Sekunden auf %s! Sofort ins Landesinnere oder auf höheres Gelände!'):format(ev.warn, ev.label or 'die Küste')
        siren = true
    elseif ev.type == 'hurricane' then
        text = ('Hurrikan zieht auf, Zentrum bei %s (%s). Drinnen bleiben, Fenster weg!'):format(placeName(ev.x, ev.y), distText(ev.x, ev.y))
        siren = true
    elseif ev.type == 'quake' then
        text = ('Erdbeben der Stärke %.1f bei %s (%s).%s'):format(ev.magnitude, placeName(ev.x, ev.y), distText(ev.x, ev.y),
            ev.aftershock and ' (Nachbeben)' or ' Mit Nachbeben ist zu rechnen.')
    elseif ev.type == 'sandstorm' then
        text = ('Sandsturm in %s. Sicht nahe null – Maske tragen, im Fahrzeug bleiben.'):format(zone and zone.label or 'der Wüste')
    elseif ev.type == 'storm' then
        text = ('Orkanböen %s. Lose Gegenstände fliegen umher, Zweiräder meiden!'):format(
            ev.zone == 'all' and 'im ganzen Land' or ('in ' .. (zone and zone.label or 'deiner Region')))
    elseif ev.type == 'aurora' or ev.type == 'starfall' then
        -- Himmelsereignis: keine Warnung, nur ein Hinweis
        text = ev.type == 'aurora'
            and 'Heute Nacht sind Nordlichter zu sehen. Bei klarem Himmel lohnt sich ein Blick nach oben!'
            or 'Sternschnuppen-Nacht! Bei klarem Himmel ziehen viele Sternschnuppen über den Himmel.'
        SendNUIMessage({ action = 'alert', title = 'HIMMELSEREIGNIS: ' .. cfg.label, text = text, icon = cfg.icon,
            level = 'info', siren = false, quiet = quiet() })
        return
    end

    SendNUIMessage({ action = 'alert', title = 'UNWETTERWARNUNG: ' .. cfg.label, text = text, icon = cfg.icon,
        level = 'danger', siren = siren, quiet = quiet() })
end)
