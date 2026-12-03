-- rose_weather | Client: Himmel
-- * Leuchtende Schweife (Streifen) hinter Meteoren und Sternschnuppen
-- * Sternschnuppen (beim Meteorhagel und als eigene "Sternschnuppen-Nacht")
-- * Nordlichter (Polarlicht-Vorhaenge am Nachthimmel)
--
-- Schoen weich wird es mit Texturen: html/sky/aurora.html (animiert) und html/sky/glow.html
-- werden als DUI-Texturen geladen und mit DrawTexturedPoly an den Himmel gespannt.
-- Gibt es DrawTexturedPoly im Gamebuild nicht (oder Config.Sky.useTextures = false),
-- wird mit einfarbigen DrawPoly-Flaechen gezeichnet (Ersatzweg).

local SKY = Config.Sky
local RES = GetCurrentResourceName()
local U -- Hilfen aus client/events.lua (RWC.evUtil)
local function util()
    U = U or RWC.evUtil
    return U
end

---------------------------------------------------------------------
-- Texturen (DUI)
---------------------------------------------------------------------
local TexPoly = DrawTexturedPoly or DrawSpritePoly
local useTex = SKY.useTextures ~= false and TexPoly ~= nil
local TXD = 'rose_weather_sky'
local txd = nil
local duis = {}
local loading = {}

local function duiTexture(name, file, w, h)
    if not useTex then return false end
    if duis[name] then return true end
    if loading[name] then
        while loading[name] do Wait(50) end
        return duis[name] ~= nil
    end
    loading[name] = true
    txd = txd or CreateRuntimeTxd(TXD)
    local dui = CreateDui(('https://cfx-nui-%s/html/sky/%s'):format(RES, file), w, h)
    local t = GetGameTimer() + 5000
    while not IsDuiAvailable(dui) and GetGameTimer() < t do Wait(0) end
    CreateRuntimeTextureFromDuiHandle(txd, name, GetDuiHandle(dui))
    duis[name] = dui
    loading[name] = nil
    return true
end

local function duiMessage(name, data)
    if duis[name] then SendDuiMessage(duis[name], json.encode(data)) end
end

AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    for _, dui in pairs(duis) do DestroyDui(dui) end
end)

---------------------------------------------------------------------
-- Zeichnen
---------------------------------------------------------------------
local DrawPoly = DrawPoly

---------------------------------------------------------------------
-- Absturz-Schutz fuer DrawPoly
-- Flaechen, die hinter oder direkt an der Kamera liegen, bringen GTA zum Absturz
-- (Verdacht beim Meteoreinschlag neben dem Spieler). Darum: nur zeichnen, was klar
-- vor der Kamera liegt, und nie mehr als ein festes Limit pro Bild.
---------------------------------------------------------------------
local camX, camY, camZ, fwdX, fwdY, fwdZ = 0.0, 0.0, 0.0, 0.0, 1.0, 0.0
local camFrame, polyBudget = -1, 0
local NEAR = SKY.nearClip or 8.0

local function camUpdate()
    local f = GetFrameCount()
    if f == camFrame then return end
    camFrame = f
    local p = GetFinalRenderedCamCoord()
    local r = GetFinalRenderedCamRot(2)
    local pitch, yaw = math.rad(r.x), math.rad(r.z)
    camX, camY, camZ = p.x, p.y, p.z
    fwdX, fwdY, fwdZ = -math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)
    polyBudget = SKY.maxPolysPerFrame or 1200
end

-- liegt der Punkt sicher vor der Kamera?
local function ahead(x, y, z)
    return (x - camX) * fwdX + (y - camY) * fwdY + (z - camZ) * fwdZ > NEAR
end

local function safeQuad(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
    camUpdate()
    if polyBudget < 4 then return false end
    if not (ahead(ax, ay, az) and ahead(bx, by, bz) and ahead(cx, cy, cz) and ahead(dx, dy, dz)) then return false end
    polyBudget = polyBudget - 4
    return true
end

-- Einfarbiges Viereck A-B-C-D, von beiden Seiten sichtbar
local function quad(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, r, g, b, a)
    if a < 1 then return end
    if not safeQuad(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz) then return end
    a = math.floor(math.min(255, a))
    r = math.floor(RW.clamp(r, 0, 255))
    g = math.floor(RW.clamp(g, 0, 255))
    b = math.floor(RW.clamp(b, 0, 255))
    DrawPoly(ax, ay, az, bx, by, bz, cx, cy, cz, r, g, b, a)
    DrawPoly(ax, ay, az, cx, cy, cz, dx, dy, dz, r, g, b, a)
    DrawPoly(cx, cy, cz, bx, by, bz, ax, ay, az, r, g, b, a)
    DrawPoly(dx, dy, dz, cx, cy, cz, ax, ay, az, r, g, b, a)
end

-- Texturiertes Viereck A-B-C-D mit UVs (u1,v1)=A ... von beiden Seiten sichtbar
local function tquad(tex, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, r, g, b, a, uA, vA, uB, vB, uC, vC, uD, vD)
    if a < 1 then return end
    if not safeQuad(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz) then return end
    a = math.floor(math.min(255, a))
    r, g, b = math.floor(r), math.floor(g), math.floor(b)
    TexPoly(ax, ay, az, bx, by, bz, cx, cy, cz, r, g, b, a, TXD, tex, uA, vA, 1.0, uB, vB, 1.0, uC, vC, 1.0)
    TexPoly(ax, ay, az, cx, cy, cz, dx, dy, dz, r, g, b, a, TXD, tex, uA, vA, 1.0, uC, vC, 1.0, uD, vD, 1.0)
    TexPoly(cx, cy, cz, bx, by, bz, ax, ay, az, r, g, b, a, TXD, tex, uC, vC, 1.0, uB, vB, 1.0, uA, vA, 1.0)
    TexPoly(dx, dy, dz, cx, cy, cz, ax, ay, az, r, g, b, a, TXD, tex, uD, vD, 1.0, uC, vC, 1.0, uA, vA, 1.0)
end

-- Wie dunkel ist der Himmel? 1 = tiefe Nacht, 0 = Tag
function RWC.nightFactor()
    local h = RWC.minutes() / 60.0
    if h >= 21.0 or h < 4.5 then return 1.0 end
    if h >= 19.0 then return (h - 19.0) / 2.0 end   -- Abenddaemmerung
    if h < 6.5 then return (6.5 - h) / 2.0 end      -- Morgendaemmerung
    return 0.0
end

-- Wie klar ist der Himmel? (Nordlicht/Sterne hinter Wolken unsichtbar)
local CLEAR_SKY = {
    EXTRASUNNY = 1.0, CLEAR = 1.0, XMAS = 0.9, CLOUDS = 0.55, CLEARING = 0.4, SMOG = 0.35, HALLOWEEN = 0.6,
    SNOWLIGHT = 0.3, OVERCAST = 0.15, FOGGY = 0.1, RAIN = 0.05, THUNDER = 0.0, SNOW = 0.05, BLIZZARD = 0.0, SANDSTORM = 0.0,
}
function RWC.skyClarity()
    return CLEAR_SKY[RWC.weather or 'CLEAR'] or 0.5
end

local function lerp3(a, b, t)
    return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

---------------------------------------------------------------------
-- Schweife (Streifen)
-- RWC.newTrail{ points, step, width, head = {r,g,b}, mid = {r,g,b}, tail = {r,g,b}, glowAlpha, coreAlpha, dieMs }
-- RWC.trailMove(tr, x, y, z) jeden Frame, RWC.trailEnd(tr) am Ende (blendet aus)
---------------------------------------------------------------------
local Trails = {}

function RWC.newTrail(o)
    local tr = {
        pts = {}, head = nil,
        max = o.points or 40, step = o.step or 7.0, width = o.width or 5.0,
        cHead = o.head or { 255, 245, 220 }, cMid = o.mid or { 255, 130, 45 }, cTail = o.tail or { 110, 55, 40 },
        glowAlpha = o.glowAlpha or 140, coreAlpha = o.coreAlpha or 255,
        layers = o.layers, tailWidth = o.tailWidth or 0.35, taper = o.taper or 0.8,
        fade = 1.0, dying = false, dieMs = o.dieMs or 2000,
    }
    -- Notschalter: Streifen komplett aus (Config.Sky.trails = false) -> nichts wird gezeichnet
    if SKY.trails == false then return tr end
    if useTex and not duis.glow and not loading.glow then
        CreateThread(function() duiTexture('glow', 'glow.html', 64, 128) end)
    end
    Trails[tr] = true
    return tr
end

function RWC.trailMove(tr, x, y, z)
    tr.head = { x, y, z }
    local p = tr.pts[1]
    if not p then tr.pts[1] = { x, y, z } return end
    local dx, dy, dz = x - p[1], y - p[2], z - p[3]
    if dx * dx + dy * dy + dz * dz >= tr.step * tr.step then
        table.insert(tr.pts, 1, { x, y, z })
        if #tr.pts > tr.max then tr.pts[#tr.pts] = nil end
    end
end

function RWC.trailEnd(tr)
    if tr.dying then return end
    tr.dying = true
    tr.dieAt = GetGameTimer()
end

-- Schichten: { Breite, Deckkraft-Anteil, Kern (wie stark Richtung Kopf-Farbe) }
local TEX_LAYERS = {
    { 3.2, 0.55 },             -- weiter, weicher Schein
    { 1.6, 1.0 },              -- Glut
    { 0.55, 1.0, 0.7 },        -- heller Kern
}
local SOFT_LAYERS = {
    { 3.6, 0.10 },             -- ganz aussen: Hauch
    { 2.5, 0.16 },
    { 1.6, 0.26 },             -- Glut
    { 0.85, 0.45, 0.4 },
    { 0.35, 0.85, 0.85 },      -- heller Kern
}

-- Farbe entlang des Schweifs: Kopf weiss-gelb -> Mitte orange -> Ende dunkelrot/rauchig
local function trailColor(tr, f)
    if f > 0.75 then return lerp3(tr.cMid, tr.cHead, (f - 0.75) / 0.25) end
    return lerp3(tr.cTail, tr.cMid, f / 0.75)
end

local function drawTrail(tr, cam, fade, texReady)
    local list = { tr.head }
    for i = 1, #tr.pts do list[#list + 1] = tr.pts[i] end
    local n = #list
    if n < 2 then return end
    local flicker = 0.9 + math.random() * 0.1
    for i = 1, n - 1 do
        local a, b = list[i], list[i + 1]
        local f1 = 1.0 - (i - 1) / (n - 1)   -- 1 am Kopf, 0 am Ende
        local f2 = 1.0 - i / (n - 1)
        -- Breite immer zur Kamera ausgerichtet
        local sx, sy, sz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
        local vx, vy, vz = a[1] - cam.x, a[2] - cam.y, a[3] - cam.z
        local px, py, pz = sy * vz - sz * vy, sz * vx - sx * vz, sx * vy - sy * vx
        local pl = math.sqrt(px * px + py * py + pz * pz)
        if pl > 0.0001 then
            px, py, pz = px / pl, py / pl, pz / pl
            local r, g, bl = trailColor(tr, f1)
            -- Breite: am Kopf breit, nach hinten schmaler (aber nicht spitz)
            local tw, tp = tr.tailWidth, tr.taper
            local wA, wB = tw + (1.0 - tw) * f1 ^ tp, tw + (1.0 - tw) * f2 ^ tp
            -- Ohne Textur: fuenf Schichten uebereinander (aussen breit + fast durchsichtig,
            -- innen schmal + hell). Uebereinander wirkt das wie ein weich auslaufendes Gluehen.
            local layers = texReady and TEX_LAYERS or tr.layers or SOFT_LAYERS
            for li, L in ipairs(layers) do
                local w1, w2 = tr.width * L[1] * wA, tr.width * L[1] * wB
                local base = L[3] and tr.coreAlpha or tr.glowAlpha
                local alpha = base * L[2] * (f1 ^ (L[3] and 1.6 or 1.1)) * fade * flicker
                local cr, cg, cb = r, g, bl
                if L[3] then cr, cg, cb = lerp3({ r, g, bl }, tr.cHead, L[3]) end -- Kern heller
                local ax1, ay1, az1 = a[1] + px * w1, a[2] + py * w1, a[3] + pz * w1
                local ax2, ay2, az2 = a[1] - px * w1, a[2] - py * w1, a[3] - pz * w1
                local bx2, by2, bz2 = b[1] - px * w2, b[2] - py * w2, b[3] - pz * w2
                local bx1, by1, bz1 = b[1] + px * w2, b[2] + py * w2, b[3] + pz * w2
                if texReady then
                    tquad('glow', ax1, ay1, az1, ax2, ay2, az2, bx2, by2, bz2, bx1, by1, bz1,
                        cr, cg, cb, alpha, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 0.0)
                else
                    quad(ax1, ay1, az1, ax2, ay2, az2, bx2, by2, bz2, bx1, by1, bz1, cr, cg, cb, alpha)
                end
            end
        end
    end
end

CreateThread(function()
    while true do
        if next(Trails) then
            local cam = GetFinalRenderedCamCoord()
            local now = GetGameTimer()
            local texReady = useTex and duis.glow ~= nil
            for tr in pairs(Trails) do
                local fade = tr.fade or 1.0
                if tr.dying then
                    fade = fade * (1.0 - (now - tr.dieAt) / tr.dieMs)
                    if fade <= 0.0 then Trails[tr] = nil end
                end
                if fade > 0.0 and tr.head then drawTrail(tr, cam, fade, texReady) end
            end
            Wait(0)
        else
            Wait(200)
        end
    end
end)

---------------------------------------------------------------------
-- Sternschnuppe: zieht ueber den Himmel und verglüht
-- cx, cy = Mitte des Gebiets, radius = Streuung, brightness 0-1
---------------------------------------------------------------------
local starSeq = 0
function RWC.shootingStar(cx, cy, radius, brightness)
    local u = util()
    local ss = SKY.shootingStars
    local pos = GetEntityCoords(PlayerPedId())
    local ra, rr = math.random() * math.pi * 2, math.sqrt(math.random()) * radius
    local mx, my = cx + math.cos(ra) * rr, cy + math.sin(ra) * rr
    local h = ss.height[1] + math.random() * (ss.height[2] - ss.height[1])
    local hd = math.random() * math.pi * 2
    local len = ss.length[1] + math.random() * (ss.length[2] - ss.length[1])
    local drop = 80.0 + math.random() * 160.0
    local sx, sy, sz = mx - math.cos(hd) * len / 2, my - math.sin(hd) * len / 2, pos.z + h
    local ex, ey, ez = mx + math.cos(hd) * len / 2, my + math.sin(hd) * len / 2, pos.z + h - drop
    local dur = (ss.seconds[1] + math.random() * (ss.seconds[2] - ss.seconds[1])) * 1000

    -- Farbe: meist weiss-gelb, manchmal gruenlich oder blaeulich
    local col = ss.colors[math.random(#ss.colors)]
    local bright = brightness or 1.0
    local tr = RWC.newTrail({
        points = ss.trailPoints, step = len / ss.trailPoints * 0.9, width = ss.width * (0.7 + math.random() * 0.6),
        head = { 255, 252, 240 }, mid = col, tail = { col[1] * 0.4, col[2] * 0.4, col[3] * 0.5 },
        glowAlpha = 150 * bright, coreAlpha = 255 * bright, dieMs = 900,
    })

    -- Kopf als Partikel (sieht man von Nahem)
    local anchor = u.makeAnchor(sx, sy, sz)
    local fx = {}
    if anchor then
        RWC.orient(anchor, ex - sx, ey - sy, ez - sz)
        fx[1] = u.attachFx(anchor, Config.Particles.starTrail, 2.5 + math.random() * 1.5)
    end

    starSeq = starSeq + 1
    local sid = 'st' .. starSeq
    local range = 900.0
    local d0, p0 = RWC.hearing(sx, sy, sz)
    RWC.meteorSound({ type = 'start', id = sid, kind = 'star', flight = dur / 1000, gain = RWC.loudness(d0, range, 0.35), pan = p0 })

    local s = GetGameTimer()
    local nextSound = 0
    while GetGameTimer() - s < dur do
        local k = (GetGameTimer() - s) / dur
        local x, y, z = RW.lerp(sx, ex, k), RW.lerp(sy, ey, k), RW.lerp(sz, ez, k)
        if anchor then SetEntityCoordsNoOffset(anchor, x, y, z, false, false, false) end
        -- hell aufleuchten und wieder verglühen
        tr.fade = math.min(1.0, math.sin(k * math.pi) * 1.6)
        RWC.trailMove(tr, x, y, z)
        if GetGameTimer() >= nextSound then
            nextSound = GetGameTimer() + 120
            local dd, pp = RWC.hearing(x, y, z)
            RWC.meteorSound({ type = 'update', id = sid, gain = RWC.loudness(dd, range, 0.35) * tr.fade, pan = pp })
        end
        Wait(0)
    end
    RWC.meteorSound({ type = 'stop', id = sid })
    RWC.trailEnd(tr)
    u.cleanupFx(fx, { anchor })
end

---------------------------------------------------------------------
-- STERNSCHNUPPEN-NACHT (eigenes Ereignis, nur Effekt)
---------------------------------------------------------------------
local function starfall(ev)
    local u = util()
    local c = Config.Events.starfall
    local t0 = u.localStart(ev)
    local active = 0
    while u.alive(ev) do
        local env = RW.envelope(u.since(t0), ev.duration, 20.0, 20.0)
        local vis = env * RWC.nightFactor() * RWC.skyClarity()
        if vis > 0.05 and active < c.maxAtOnce then
            local pos = GetEntityCoords(PlayerPedId())
            active = active + 1
            CreateThread(function()
                local ok, err = pcall(RWC.shootingStar, pos.x, pos.y, c.radius, vis)
                if not ok then RW.debug('Sternschnuppe: ' .. tostring(err)) end
                active = active - 1
            end)
        end
        local perMin = c.perMinute * math.max(vis, 0.2)
        Wait(math.floor(60000 / perMin * (0.3 + math.random() * 1.4)))
    end
end

---------------------------------------------------------------------
-- NORDLICHTER
-- Mehrere leuchtende Vorhaenge hoch am Himmel, die sich langsam wellen.
-- Sie "wandern" mit dem Spieler mit -> wirken unendlich weit weg wie echter Himmel.
---------------------------------------------------------------------
local SCHEMES = {
    green  = { bottom = { 60, 255, 140 }, top = { 40, 200, 120 } },
    purple = { bottom = { 70, 255, 160 }, top = { 170, 90, 255 } },
    red    = { bottom = { 80, 255, 150 }, top = { 255, 60, 110 } },
    blue   = { bottom = { 90, 220, 255 }, top = { 120, 90, 255 } },
}

-- Punkte entlang eines Vorhangs (Kurve quer zur Blickrichtung, sanft gewellt)
local function curtainPoints(o, t, pos, cols)
    local fx, fy = RW.dir(o.heading)
    local rx, ry = fy, -fx
    local cx, cy = pos.x + fx * o.distance, pos.y + fy * o.distance
    local baseZ = pos.z + o.height
    local px, py, bz, tz = {}, {}, {}, {}
    for i = 0, cols do
        local u = i / cols * 2.0 - 1.0
        local wave = math.sin(u * 2.6 + t * 0.05 + o.seed) * o.wave + math.sin(u * 5.1 - t * 0.08 + o.seed * 2) * o.wave * 0.3
        px[i] = cx + rx * u * o.width + fx * wave
        py[i] = cy + ry * u * o.width + fy * wave
        bz[i] = baseZ + math.sin(u * 3.3 + t * 0.07 + o.seed) * 40.0
        tz[i] = bz[i] + o.tall
    end
    return px, py, bz, tz
end

-- Mit Textur: wenige grosse Flaechen, die animierte Nordlicht-Grafik zeigen
local function drawCurtainTex(o, t, vis, pos)
    local segs = 18
    local px, py, bz, tz = curtainPoints(o, t, pos, segs)
    local alpha = o.alpha * vis
    for i = 0, segs - 1 do
        -- Jeder Vorhang zeigt einen anderen Ausschnitt der Grafik -> nicht alle gleich
        local u1 = o.u0 + (i / segs) * o.uSpan
        local u2 = o.u0 + ((i + 1) / segs) * o.uSpan
        -- A = unten links, B = unten rechts, C = oben rechts, D = oben links (Grafik: v=1 unten, v=0 oben)
        tquad('aurora',
            px[i], py[i], bz[i], px[i + 1], py[i + 1], bz[i + 1],
            px[i + 1], py[i + 1], tz[i + 1], px[i], py[i], tz[i],
            255, 255, 255, alpha, u1, 1.0, u2, 1.0, u2, 0.0, u1, 0.0)
    end
end

-- Ohne Textur (Ersatzweg): viele kleine einfarbige Flaechen
local function drawCurtainFlat(o, t, vis, colors, pos)
    local cols, rows = o.columns, o.rows
    local px, py, bz, tz = curtainPoints(o, t, pos, cols)
    local alpha = o.alpha * vis
    for i = 0, cols - 1 do
        local u = i / cols * 2.0 - 1.0
        local edge = 1.0 - math.abs(u) ^ 3
        local br = edge * (0.6 + 0.4 * math.sin(u * 23.0 + t * 0.9 + o.seed))
        for r = 0, rows - 1 do
            local f1, f2 = r / rows, (r + 1) / rows
            local fall = (1.0 - f1) ^ 1.6
            local cr, cg, cb = lerp3(colors.bottom, colors.top, f1)
            quad(px[i], py[i], RW.lerp(bz[i], tz[i], f1), px[i + 1], py[i + 1], RW.lerp(bz[i + 1], tz[i + 1], f1),
                px[i + 1], py[i + 1], RW.lerp(bz[i + 1], tz[i + 1], f2), px[i], py[i], RW.lerp(bz[i], tz[i], f2),
                cr, cg, cb, alpha * fall * br * 0.8)
        end
    end
end

local function aurora(ev)
    local u = util()
    local c = Config.Events.aurora
    local t0 = u.localStart(ev)
    local colors = SCHEMES[ev.scheme] or SCHEMES.green
    local vis = 0.0
    local texReady = useTex and duiTexture('aurora', 'aurora.html', 1024, 512)
    local paused = nil

    local curtains = {}
    for i, layer in ipairs(c.curtains) do
        curtains[i] = {
            heading = (ev.heading or 0) + layer.offset, distance = layer.distance, height = layer.height,
            width = layer.width, tall = layer.tall, wave = layer.wave, alpha = layer.alpha,
            columns = layer.columns or SKY.auroraQuality.columns, rows = layer.rows or SKY.auroraQuality.rows,
            seed = (ev.seed or 0) + i * 1.7,
            u0 = ((i - 1) * 0.31) % 0.5, uSpan = 0.5,
        }
    end
    if texReady then duiMessage('aurora', { scheme = ev.scheme or 'green', seed = (ev.seed or 0) % 100 }) end

    local function setPaused(p)
        if texReady and paused ~= p then
            paused = p
            duiMessage('aurora', { paused = p })
        end
    end

    while u.alive(ev) do
        local t = u.since(t0)
        local target = RW.envelope(t, ev.duration, 30.0, 40.0) * RWC.nightFactor() * RWC.skyClarity()
        vis = vis + (target - vis) * 0.01
        if vis > 0.01 then
            setPaused(false)
            local pos = GetEntityCoords(PlayerPedId())
            for _, o in ipairs(curtains) do
                if texReady then drawCurtainTex(o, t, vis, pos) else drawCurtainFlat(o, t, vis, colors, pos) end
            end
            Wait(0)
        else
            setPaused(true) -- Grafik anhalten, spart Leistung
            Wait(500)
        end
    end
    setPaused(true)
end

---------------------------------------------------------------------
-- TORNADO-TRICHTER
-- Wolken-Textur (html/sky/tornado.html) um einen Kegel gewickelt: unten schmal, oben breit,
-- dreht sich, schwankt oben leicht. Oben eine dunkle, kreisende Wolkendecke.
-- Gibt false zurueck, wenn (noch) nicht mit Textur gezeichnet werden kann.
---------------------------------------------------------------------
local TWO_PI = math.pi * 2

-- Radius des Trichters in Hoehe f (0 = Boden, 1 = oben) – auch fuer die Rauchsaeule in events.lua
function RWC.tornadoRadiusAt(f, radius)
    local TT = SKY.tornado
    local topR = radius * TT.topScale
    return TT.bottomRadius + (topR - TT.bottomRadius) * f ^ TT.flare
end

-- Ringe von unten nach oben: { x, y, z, radius } (oben schwankt er leicht)
local function tornadoRings(x, y, gz, radius, t, seed, M)
    local TT = SKY.tornado
    local rings = {}
    for j = 0, M do
        local f = j / M
        local swayF = f ^ 1.3
        rings[j] = {
            x + math.sin(t * 0.5 + seed + f * 2.2) * TT.sway * swayF,
            y + math.cos(t * 0.37 + seed * 1.3 + f * 1.7) * TT.sway * 0.6 * swayF,
            gz + f * TT.height,
            RWC.tornadoRadiusAt(f, radius),
        }
    end
    return rings
end

-- OHNE Textur (sicher, kein Absturz): Wolkenschlauch aus halbdurchsichtigen Flaechen.
-- * Volumen: Raender (schraeg zur Kamera) dichter, Mitte durchsichtiger -> wirkt wie ein Schlauch
-- * Licht von oben: Sonnenseite heller, Schattenseite dunkler
-- * Unruhiger Rand: Beulen, die mitwirbeln
-- * mehrere Schalen fuer weiche Kanten, Farbverlauf Staub -> Grau -> dunkle Wolke
local LIGHT_X, LIGHT_Y, LIGHT_Z = 0.38, -0.30, 0.87 -- Licht von schraeg oben

local function lerpC(a, b, t)
    return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end

local function heightColor(C, f)
    if f < 0.35 then return lerpC(C.bottom, C.middle, f / 0.35) end
    return lerpC(C.middle, C.top, (f - 0.35) / 0.65)
end

-- Eine Schale: Gitter aus Ringen x Segmenten, jede Flaeche mit eigenem Licht und Rand-Dichte
local function drawShell(F, rings, fs, N, M, shell, t, env, seed, dayShade, colors, rimOnly)
    local rot = t * shell.spin
    local noise = F.noise
    -- Gitterpunkte vorberechnen (i = N ist wieder i = 0, Beulen sind periodisch -> keine Naht)
    local grid = {}
    for j = 0, M do
        local R = rings[j]
        local row = {}
        for i = 0, N do
            local a = i / N * TWO_PI + rot
            local f = fs[j]
            local bump = 1.0 + noise * (math.sin(a * 5.0 + f * 9.0 + t * 2.0 + seed) * 0.6
                + math.sin(a * 11.0 - f * 5.0 - t * 3.1 + seed * 2.0) * 0.4)
            local r = R[4] * shell.scale * bump
            row[i] = { R[1] + math.cos(a) * r, R[2] + math.sin(a) * r, R[3], a }
        end
        grid[j] = row
    end

    local fadeTop = shell.fadeTop or 0.0
    for j = 0, M - 1 do
        local f = (fs[j] + fs[j + 1]) * 0.5
        -- unten aus dem Boden einblenden, oben in die Wolke ueberblenden
        local density = math.min(1.0, f * 25.0) * (f > 0.82 and (1.0 - (f - 0.82) / 0.18 * 0.6) or 1.0)
        -- optional nach oben auslaufen lassen (Staubwolke am Fuss)
        density = density * (1.0 - fadeTop * ((j + 0.5) / M) ^ 1.5)
        local cr, cg, cb = heightColor(colors, f)
        local lowRow, highRow = grid[j], grid[j + 1]
        for i = 0, N - 1 do
            local A, B, C, D = lowRow[i], lowRow[i + 1], highRow[i + 1], highRow[i]
            -- Flaechen-Normale (nach aussen)
            local ex, ey, ez = B[1] - A[1], B[2] - A[2], B[3] - A[3]
            local ux, uy, uz = D[1] - A[1], D[2] - A[2], D[3] - A[3]
            local nx, ny, nz = ey * uz - ez * uy, ez * ux - ex * uz, ex * uy - ey * ux
            local nl = math.sqrt(nx * nx + ny * ny + nz * nz)
            if nl > 0.0001 then
                nx, ny, nz = nx / nl, ny / nl, nz / nl
                -- Blickrichtung zur Flaechenmitte
                local mx = (A[1] + C[1]) * 0.5 - camX
                local my = (A[2] + C[2]) * 0.5 - camY
                local mz = (A[3] + C[3]) * 0.5 - camZ
                local ml = math.sqrt(mx * mx + my * my + mz * mz)
                local facing = ml > 0.01 and math.abs((nx * mx + ny * my + nz * mz) / ml) or 1.0
                -- Rand dichter als Mitte -> Volumen
                local rim = (1.0 - F.rimStrength) + F.rimStrength * (1.0 - facing) ^ 1.4
                -- Licht
                local lit = 0.68 + 0.42 * (nx * LIGHT_X + ny * LIGHT_Y + nz * LIGHT_Z)
                -- feine Wirbel-Baender
                local band = 0.5 + 0.5 * math.sin((A[4] + B[4]) * 1.5 - f * 7.0 + seed)
                local s = dayShade * lit * (0.85 + 0.25 * band)
                local alpha = 255 * shell.alpha * env * density * rim * (0.7 + 0.3 * band)
                quad(A[1], A[2], A[3], B[1], B[2], B[3], C[1], C[2], C[3], D[1], D[2], D[3],
                    cr * s, cg * s, cb * s, alpha)
            end
        end
    end
end

local function drawTornadoFlat(x, y, gz, radius, t, env, seed)
    local TT = SKY.tornado
    local F = TT.flat
    local N, M = F.segments, F.rings
    camUpdate()
    local night = RWC.nightFactor()
    -- unbeleuchtete Flaechen -> nachts abdunkeln (Farbe * Faktor)
    local dayShade = (TT.dayShade * (1.0 - night) + TT.nightShade * night) / 175.0

    -- Ringe: unten enger gesetzt (dort ist der Trichter schmal und braucht mehr Feinheit)
    local fs, rings = {}, {}
    for j = 0, M do
        local f = (j / M) ^ 1.35
        fs[j] = f
        -- Biegung: leichte S-Kurve, die langsam wandert + Schwanken oben
        local swayF = f ^ 1.3
        local bend = math.sin(f * math.pi) * F.bend
        rings[j] = {
            x + math.sin(t * 0.5 + seed + f * 2.2) * TT.sway * swayF + math.sin(t * 0.21 + seed) * bend,
            y + math.cos(t * 0.37 + seed * 1.3 + f * 1.7) * TT.sway * 0.6 * swayF + math.cos(t * 0.17 + seed) * bend,
            gz + f * TT.height,
            RWC.tornadoRadiusAt(f, radius),
        }
    end

    for _, shell in ipairs(F.shells) do
        drawShell(F, rings, fs, N, M, shell, t, env, seed, dayShade, F.colors)
    end

    -- Staubwolke am Fuss: breit, flach, dreht schnell
    local S = F.skirt
    if S and S.enabled ~= false then
        local base = rings[0]
        local sk, sfs = {}, {}
        local SM = 5
        for j = 0, SM do
            local f = j / SM
            sfs[j] = 0.04 + f * 0.04 -- Farbe: Staub (unten voll eingeblendet)
            -- bauchig: unten eng, in der Mitte am breitesten, oben wieder etwas enger
            sk[j] = { base[1], base[2], gz + f * S.height, radius * S.radius * (0.55 + 0.85 * math.sin(f * math.pi * 0.75)) }
        end
        local skirtF = { noise = F.noise * 2.0, rimStrength = F.rimStrength * 0.6 }
        drawShell(skirtF, sk, sfs, N, SM, { scale = 1.0, spin = S.spin, alpha = S.alpha, fadeTop = 0.95 }, t, env,
            seed + 3.0, dayShade, { bottom = F.colors.bottom, middle = F.colors.bottom, top = F.colors.bottom })
    end

    -- Wolkendecke oben: mehrere Ringe, nach aussen immer durchsichtiger, mit Beulen
    local top = rings[M]
    local topR = top[4]
    local tc = F.colors.top
    local CN = N * 2
    local rot = t * 0.25
    -- beginnt in der Mitte (schliesst die Trichteroeffnung), laeuft nach aussen weich aus
    local steps = { { 0.0, 1.0 }, { 0.55, 1.0 }, { 1.0, 0.9 }, { 1.6, 0.65 }, { 2.3, 0.35 }, { TT.cloudScale, 0.0 } }
    for k = 1, #steps - 1 do
        local z1, z2 = top[3] - 6.0 - 3.0 * k, top[3] - 6.0 - 3.0 * (k + 1)
        local alpha = 255 * F.cloudAlpha * env * (steps[k][2] + steps[k + 1][2]) * 0.5
        for i = 0, CN - 1 do
            local a1 = i / CN * TWO_PI + rot
            local a2 = (i + 1) / CN * TWO_PI + rot
            local b1 = 1.0 + 0.12 * math.sin(a1 * 6.0 + k * 1.7 + t * 0.4 + seed)
            local b2 = 1.0 + 0.12 * math.sin(a2 * 6.0 + k * 1.7 + t * 0.4 + seed)
            local r1a, r2a = topR * steps[k][1] * b1, topR * steps[k + 1][1] * b1
            local r1b, r2b = topR * steps[k][1] * b2, topR * steps[k + 1][1] * b2
            local band = 0.78 + 0.22 * math.sin(a1 * 4.0 + k + seed)
            local s = dayShade * 0.85 * band
            local c1, s1, c2, s2 = math.cos(a1), math.sin(a1), math.cos(a2), math.sin(a2)
            quad(top[1] + c1 * r1a, top[2] + s1 * r1a, z1, top[1] + c2 * r1b, top[2] + s2 * r1b, z1,
                top[1] + c2 * r2b, top[2] + s2 * r2b, z2, top[1] + c1 * r2a, top[2] + s1 * r2a, z2,
                tc[1] * s, tc[2] * s, tc[3] * s, alpha * band)
        end
    end
    return true
end

function RWC.drawTornado(x, y, gz, radius, t, env, seed)
    local TT = SKY.tornado
    if not TT or TT.enabled == false then return false end
    if not useTex then return drawTornadoFlat(x, y, gz, radius, t, env, seed) end
    if not duis.tornado then
        if not loading.tornado then CreateThread(function() duiTexture('tornado', 'tornado.html', 512, 512) end) end
        return false
    end

    local H, N, M = TT.height, TT.segments, TT.rings
    local night = RWC.nightFactor()
    local shade = TT.dayShade * (1.0 - night) + TT.nightShade * night -- unbeleuchtet -> nachts abdunkeln
    local topR = radius * TT.topScale

    -- Ringe von unten nach oben: Mitte (schwankt oben), Hoehe, Radius
    local rings = {}
    for j = 0, M do
        local f = j / M
        local swayF = f ^ 1.3
        rings[j] = {
            x + math.sin(t * 0.5 + seed + f * 2.2) * TT.sway * swayF,
            y + math.cos(t * 0.37 + seed * 1.3 + f * 1.7) * TT.sway * 0.6 * swayF,
            gz + f * H,
            TT.bottomRadius + (topR - TT.bottomRadius) * f ^ TT.flare,
        }
    end

    -- Trichter: zwei Schichten (innen dichter und schneller, aussen duenner und langsamer)
    for _, L in ipairs(TT.layers) do
        local rot = t * L.spin -- Drehung ueber die Geometrie (Textur bleibt 0..1)
        local alpha = TT.alpha * L.alpha * env
        for j = 0, M - 1 do
            local A, B = rings[j], rings[j + 1]
            local rA, rB = A[4] * L.scale, B[4] * L.scale
            local v1, v2 = 1.0 - j / M, 1.0 - (j + 1) / M
            -- unten etwas staubiger/heller, oben dunkler
            local s = shade * (1.0 - 0.25 * (j / M))
            for i = 0, N - 1 do
                local a1 = i / N * TWO_PI + rot
                local a2 = (i + 1) / N * TWO_PI + rot
                local c1, s1, c2, s2 = math.cos(a1), math.sin(a1), math.cos(a2), math.sin(a2)
                tquad('tornado',
                    A[1] + c1 * rA, A[2] + s1 * rA, A[3],
                    A[1] + c2 * rA, A[2] + s2 * rA, A[3],
                    B[1] + c2 * rB, B[2] + s2 * rB, B[3],
                    B[1] + c1 * rB, B[2] + s1 * rB, B[3],
                    s, s, s, alpha, i / N, v1, (i + 1) / N, v1, (i + 1) / N, v2, i / N, v2)
            end
        end
    end

    -- Wolkendecke oben (Ring um die Trichter-Oeffnung, faellt nach aussen weich aus)
    local top = rings[M]
    local cloudR = topR * TT.cloudScale
    local cs = shade * 0.7
    local rot = t * 0.25
    local CN = TT.segments + 4
    local radii = { topR * 0.5, topR * 1.4, cloudR }
    local vs = { 0.35, 0.2, 0.02 }
    for k = 1, #radii - 1 do
        local r1, r2 = radii[k], radii[k + 1]
        local z1, z2 = top[3] - 6.0 * k, top[3] - 6.0 * (k + 1)
        for i = 0, CN - 1 do
            local a1 = i / CN * TWO_PI + rot
            local a2 = (i + 1) / CN * TWO_PI + rot
            local c1, s1, c2, s2 = math.cos(a1), math.sin(a1), math.cos(a2), math.sin(a2)
            tquad('tornado',
                top[1] + c1 * r1, top[2] + s1 * r1, z1,
                top[1] + c2 * r1, top[2] + s2 * r1, z1,
                top[1] + c2 * r2, top[2] + s2 * r2, z2,
                top[1] + c1 * r2, top[2] + s1 * r2, z2,
                cs, cs, cs, TT.alpha * env, i / CN, vs[k], (i + 1) / CN, vs[k], (i + 1) / CN, vs[k + 1], i / CN, vs[k + 1])
        end
    end
    return true
end

---------------------------------------------------------------------
-- Anmelden bei client/events.lua
---------------------------------------------------------------------
CreateThread(function()
    while not RWC.registerHandler do Wait(100) end
    RWC.registerHandler('aurora', aurora)
    RWC.registerHandler('starfall', starfall)
end)
