RW = {}

-- GTA-Heading (Grad, 0 = Nord, gegen den Uhrzeigersinn) -> Richtungsvektor
function RW.dir(heading)
    local r = math.rad(heading)
    return -math.sin(r), math.cos(r)
end

function RW.clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end

function RW.lerp(a, b, t) return a + (b - a) * t end

-- Position eines wandernden Ereignisses (Tornado, Hurrikan) nach t Sekunden.
-- Server und Clients rechnen identisch -> alle sehen dasselbe ohne staendiges Syncen.
function RW.pathPos(ev, t)
    local dx, dy = RW.dir(ev.heading or 0.0)
    local dist = (ev.speed or 0.0) * t
    local w = (ev.wobble or 0.0) * math.sin(t * 0.045 + (ev.seed or 0)) * math.min(1.0, t / 20.0)
    -- Senkrecht zur Laufrichtung pendeln
    return ev.x + dx * dist + (-dy) * w, ev.y + dy * dist + dx * w
end

-- Weiche Ein-/Ausblendung fuer Ereignisse
function RW.envelope(t, duration, fadeIn, fadeOut)
    if t < 0 or t > duration then return 0.0 end
    local a = fadeIn > 0 and math.min(1.0, t / fadeIn) or 1.0
    local b = fadeOut > 0 and math.min(1.0, (duration - t) / fadeOut) or 1.0
    return math.min(a, b)
end

-- Boeen: deterministisch aus der Zeit, damit alle Clients aehnliche Boeen haben
function RW.gust(seconds, seed)
    seed = seed or 0
    return (math.sin(seconds * 0.9 + seed) * 0.5 + math.sin(seconds * 2.3 + seed * 2) * 0.3
        + math.sin(seconds * 0.27 + seed * 3) * 0.2)
end

function RW.debug(...)
    if Config.Debug then print('[rose_weather]', ...) end
end
