-- rose_weather | Server: Echte Temperatur aus Schleswig-Holstein (Open-Meteo)
-- Eine Abfrage fuer alle Orte, Ergebnis landet in GlobalState.rwTemps = { [zone] = { temp, label } }.
-- Nur die Temperatur ist echt, das Wetter bleibt beim Zyklus.

local RT = Config.RealTemperature
if not RT or not RT.enabled then return end

-- Feste Reihenfolge, damit Antwort-Index und Zone zusammenpassen
local order = {}
for zoneId in pairs(RT.places) do order[#order + 1] = zoneId end
table.sort(order)

local lats, lons = {}, {}
for i, zoneId in ipairs(order) do
    local p = RT.places[zoneId]
    lats[i] = ('%.4f'):format(p.lat)
    lons[i] = ('%.4f'):format(p.lon)
end
local URL = ('https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s&current=temperature_2m&timezone=Europe%%2FBerlin')
    :format(table.concat(lats, ','), table.concat(lons, ','))

local function fetch()
    PerformHttpRequest(URL, function(status, body)
        if status ~= 200 or not body then
            print(('[rose_weather] Temperatur aus SH nicht abrufbar (HTTP %s), nutze letzte Werte'):format(tostring(status)))
            return
        end
        local ok, data = pcall(json.decode, body)
        if not ok or type(data) ~= 'table' then return end
        if data.current then data = { data } end -- nur ein Ort -> kein Array

        local temps = {}
        for i, zoneId in ipairs(order) do
            local cur = data[i] and data[i].current
            if cur and tonumber(cur.temperature_2m) then
                temps[zoneId] = { temp = tonumber(cur.temperature_2m), label = RT.places[zoneId].label }
            end
        end
        if next(temps) then
            GlobalState.rwTemps = temps
            RW.debug('Temperaturen SH aktualisiert')
        end
    end, 'GET', '', { ['User-Agent'] = 'rose_weather' })
end

CreateThread(function()
    while true do
        fetch()
        Wait(RT.intervalMinutes * 60000)
    end
end)

exports('GetRealTemperatures', function() return GlobalState.rwTemps end)
