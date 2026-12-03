-- rose_weather | Client: NUI (Admin-Panel, Warnungen, Bildschirm-Effekte)

local panelOpen = false
local panelMeta = nil

function RWC.toast(msg, kind)
    SendNUIMessage({ action = 'toast', text = msg, kind = kind or 'info' })
end

RegisterNetEvent('rose_weather:toast', function(msg, kind) RWC.toast(msg, kind) end)

---------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------
local function eventList()
    local list = {}
    local now = GetCloudTimeAsInt()
    for id, ev in pairs(RWC.activeEvents()) do
        local cfg = Config.Events[ev.type]
        list[#list + 1] = {
            id = id, type = ev.type, label = cfg and cfg.label or ev.type, icon = cfg and cfg.icon or '',
            remaining = math.max(0, math.floor(ev.duration - (now - ev.start))),
            info = ev.magnitude and ('Stärke %.1f'):format(ev.magnitude) or ev.label or (ev.zone and RWC.ZoneById[ev.zone] and RWC.ZoneById[ev.zone].label)
                or (ev.zone == 'all' and 'Überall') or nil,
            silent = ev.silent,
        }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function panelState()
    local m = RWC.minutes()
    local st = RWC.state()
    return {
        state = st,
        time = {
            hour = math.floor(m / 60), minute = math.floor(m % 60),
            freeze = GlobalState.rwClock and GlobalState.rwClock.freeze or false,
            real = GlobalState.rwClock and GlobalState.rwClock.real or false,
        },
        events = eventList(),
        temps = GlobalState.rwTemps,
        me = { zone = RWC.zoneId, zoneLabel = RWC.zoneLabel, temp = RWC.temperature, weather = RWC.weather },
        now = GetCloudTimeAsInt(),
    }
end

RegisterNetEvent('rose_weather:openPanel', function(meta)
    panelMeta = meta
    panelOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', meta = meta, data = panelState() })
    CreateThread(function()
        while panelOpen do
            Wait(1000)
            if panelOpen then SendNUIMessage({ action = 'update', data = panelState() }) end
        end
    end)
end)

RegisterNUICallback('close', function(_, cb)
    panelOpen = false
    SetNuiFocus(false, false)
    cb('ok')
end)

RegisterNUICallback('action', function(body, cb)
    local name, data = body.name, body.data or {}
    if data.zone == 'here' then data.zone = RWC.zoneId end
    TriggerServerEvent('rose_weather:admin', name, data)
    cb('ok')
end)

---------------------------------------------------------------------
-- Bildschirm-Effekte (kein Wetter-HUD mehr): Frost, Sand, Tsunami-Countdown
---------------------------------------------------------------------
CreateThread(function()
    Wait(2000)
    while true do
        local frost = 0.0
        if RWC.cold >= Config.Cold.shiverAt then
            frost = RW.clamp((RWC.cold - Config.Cold.shiverAt) / (100 - Config.Cold.shiverAt), 0.0, 1.0)
        end
        SendNUIMessage({
            action = 'effects',
            countdown = RWC.hudCountdown,
            frost = frost,
            sand = RWC.sand,
        })
        Wait(500)
    end
end)
