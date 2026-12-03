Config = {}

Config.Debug = false

---------------------------------------------------------------------
-- Rechte / Befehle
---------------------------------------------------------------------
-- Wer das Panel (/wetter) und /unwetter nutzen darf.
-- group.admin hat in der server.cfg "command allow" -> passt automatisch.
Config.Ace = 'command.wetter'
Config.PanelCommand = 'wetter'      -- oeffnet das Admin-Panel
Config.EventCommand = 'unwetter'    -- /unwetter tornado | meteor | tsunami | hurrikan | beben | sandsturm | sturm | nordlicht | sternschnuppen | stop

-- Zusaetzliche eigene App "Wetter DE" im Handy (lb-phone), eingetragen wie die Warn-App.
-- AUS, weil die eingebaute Wetter-App des Handys schon dieselbe Oberflaeche zeigt
-- (lb-phone/ui/dist/gg-weather). Nur einschalten, wenn das Handy NICHT umgebaut ist
-- (siehe HANDY-ANLEITUNG.md, Weg A).
Config.Phone = {
    enabled = false,
    identifier = 'rose_weather',
    name = 'Wetter DE',
    description = 'Wetter, Temperatur, Wind, Warnungen und Vorhersage für deinen Standort.',
    developer = 'Wetterdienst',
    defaultApp = true,        -- bei jedem vorinstalliert
}

Config.SaveFile = 'data.json'       -- Zustand (Zonen, Schnee, Zeit) wird hier gespeichert

---------------------------------------------------------------------
-- Zeit
---------------------------------------------------------------------
Config.Time = {
    startHour = 12,
    msPerGameMinute = 2000,   -- GTA-Standard = 2000 (1 Ingame-Tag = 48 min)
    announceSeconds = 5,      -- so oft sagt der Server allen die Uhrzeit an (die Clients rechnen nie selbst)

    -- Echtzeit: im Spiel laeuft die echte deutsche Uhrzeit (berechnet auf dem Server, MEZ/MESZ automatisch).
    -- Im Panel unter "Welt & Zeit" an/aus schaltbar; das hier ist nur der Startwert.
    real = {
        enabled = true,
        utcOffset = 1,        -- Deutschland: UTC+1 (Winterzeit)
        summerTime = true,    -- Sommerzeit automatisch (+1 Stunde von Ende Maerz bis Ende Oktober)
    },
}

---------------------------------------------------------------------
-- Wetterzyklus
---------------------------------------------------------------------
Config.Cycle = {
    enabled = true,
    minMinutes = 15,          -- Echtzeit-Minuten bis eine Zone neues Wetter wuerfelt
    maxMinutes = 30,
    transitionSeconds = 20,   -- Uebergang beim Zonenwechsel / Wetterwechsel
}

-- Wetter, das nur ueber "bewoelkt" erreicht wird (kein Sprung von Sonne zu Gewitter)
Config.HeavyWeather = { RAIN = true, THUNDER = true, SNOW = true, BLIZZARD = true, SANDSTORM = true }
Config.CloudyWeather = { CLOUDS = true, OVERCAST = true, RAIN = true, THUNDER = true, FOGGY = true, SMOG = true,
    SNOWLIGHT = true, SNOW = true, BLIZZARD = true, SANDSTORM = true, CLEARING = true }

-- Alle Wettertypen im Panel. "gta" = echter GTA-Typ, "wind" = Grundwind 0-1, "temp" = Temperatur-Aenderung
Config.WeatherTypes = {
    EXTRASUNNY = { label = 'Strahlend',   icon = '☀️', gta = 'EXTRASUNNY', wind = 0.05, temp = 4 },
    CLEAR      = { label = 'Klar',        icon = '🌤️', gta = 'CLEAR',      wind = 0.10, temp = 2 },
    CLOUDS     = { label = 'Wolkig',      icon = '⛅', gta = 'CLOUDS',     wind = 0.15, temp = 0 },
    OVERCAST   = { label = 'Bedeckt',     icon = '☁️', gta = 'OVERCAST',   wind = 0.20, temp = -2 },
    SMOG       = { label = 'Smog',        icon = '🌫️', gta = 'SMOG',       wind = 0.05, temp = 1 },
    FOGGY      = { label = 'Nebel',       icon = '🌁', gta = 'FOGGY',      wind = 0.05, temp = -3 },
    CLEARING   = { label = 'Aufklarend',  icon = '🌦️', gta = 'CLEARING',   wind = 0.20, temp = -1 },
    RAIN       = { label = 'Regen',       icon = '🌧️', gta = 'RAIN',       wind = 0.30, temp = -4 },
    THUNDER    = { label = 'Gewitter',    icon = '⛈️', gta = 'THUNDER',    wind = 0.50, temp = -5 },
    SNOWLIGHT  = { label = 'Leichter Schnee', icon = '🌨️', gta = 'SNOWLIGHT', wind = 0.15, temp = -10, snow = true },
    SNOW       = { label = 'Schnee',      icon = '❄️', gta = 'SNOW',       wind = 0.25, temp = -14, snow = true },
    BLIZZARD   = { label = 'Blizzard',    icon = '🌬️', gta = 'BLIZZARD',   wind = 0.70, temp = -22, snow = true },
    XMAS       = { label = 'Schneedecke', icon = '⛄', gta = 'XMAS',       wind = 0.10, temp = -8,  snow = true },
    HALLOWEEN  = { label = 'Halloween',   icon = '🎃', gta = 'HALLOWEEN',  wind = 0.30, temp = -2 },
    SANDSTORM  = { label = 'Sandsturm',   icon = '🏜️', gta = 'FOGGY',      wind = 0.85, temp = 6, sand = true },
}

-- Gemischtes Wetter: GTA-Blizzard und GTA-Schnee haben so dichten Nebel, dass man kaum etwas sieht.
-- Darum werden sie nur zum Teil ueber "with" gelegt (XMAS = klare Sicht, Schnee am Boden).
-- amount: 0 = nur "with", 1 = volles GTA-Wetter. Weniger = bessere Sicht.
-- Eintrag loeschen = Original-Wetter.
Config.WeatherMix = {
    BLIZZARD = { with = 'XMAS', amount = 0.35 },
    SNOW     = { with = 'XMAS', amount = 0.5 },
}

-- Zyklus, solange der Schnee-Schalter AN ist (gilt fuer die GANZE Karte).
-- Das Wetter wechselt weiter zufaellig, bleibt aber immer Schneewetter.
-- Der Schnee selbst geht nie von allein aus – nur ueber das Panel / den Befehl.
Config.SnowCycle = { XMAS = 40, SNOWLIGHT = 30, SNOW = 20, BLIZZARD = 10 }

-- Falls eine Zone trotz Schnee-Schalter ein normales Wetter hat (z.B. festgehalten),
-- wird es fuer die Anzeige umgewandelt:
Config.SnowMap = {
    EXTRASUNNY = 'XMAS', CLEAR = 'XMAS', CLOUDS = 'XMAS', SMOG = 'XMAS', CLEARING = 'XMAS', HALLOWEEN = 'XMAS',
    OVERCAST = 'SNOWLIGHT', FOGGY = 'SNOWLIGHT',
    RAIN = 'SNOW', THUNDER = 'BLIZZARD',
}

---------------------------------------------------------------------
-- Zonen (GTA-Zonencodes aus GetNameOfZone)
---------------------------------------------------------------------
Config.Zones = {
    {
        id = 'city', label = 'Los Santos',
        codes = { 'AIRP','ALTA','BANNING','BEACH','BURTON','CHAMH','CHIL','CYPRE','DAVIS','DELBE','DELPE','DELSOL',
                  'DOWNT','DTVINE','EAST_V','EBURO','ELYSIAN','GOLF','HAWICK','HORS','KOREAT','LEGSQU','LMESA',
                  'LOSPUER','MIRR','MORN','MOVIE','MURRI','OBSERV','PBLUFF','PBOX','RANCHO','RGLEN','RICHM',
                  'ROCKF','SKID','STAD','STRAW','TERMINA','TEXTI','VCANA','VESP','VINE','WVINE','ZP_ORT','PALMPOW' },
        cycle = { EXTRASUNNY = 20, CLEAR = 25, CLOUDS = 20, OVERCAST = 10, SMOG = 8, CLEARING = 5, RAIN = 8, THUNDER = 3, FOGGY = 4 },
    },
    {
        id = 'desert', label = 'Sandy Shores & Harmony',
        codes = { 'SANDY','HARMO','DESRT','ALAMO','JAIL','ZQ_UAR','RTRAK','SLAB' },
        cycle = { EXTRASUNNY = 35, CLEAR = 30, CLOUDS = 12, SMOG = 5, SANDSTORM = 8, OVERCAST = 5, THUNDER = 2, CLEARING = 3 },
    },
    {
        id = 'north', label = 'Paleto & Norden',
        codes = { 'PALETO','PALFOR','PALCOV','PROCOB','GRAPES','MTGORDO','BRADP','BRADT','CCREAK','CALAFB','ELGORL',
                  'NCHU','MTJOSE','CMSW','SANCHIA','GALFISH','CANNY',
                  'MTCHIL' },  -- Mount Chiliad gehoert (vorerst) zu Paleto & Norden
        cycle = { CLEAR = 15, CLOUDS = 20, OVERCAST = 20, RAIN = 15, FOGGY = 12, THUNDER = 5, CLEARING = 8, EXTRASUNNY = 5 },
    },
    {
        id = 'country', label = 'Land & Küste',
        codes = { 'TONGVAH','TONGVAV','CHU','LAGO','ZANCUDO','ARMYB','GREATC','LACT','LDAM','PALHIGH','TATAMO',
                  'WINDF','HUMLAB','NOOSE','BANHAMC','BHAMCA','SANAND' },
        cycle = { EXTRASUNNY = 15, CLEAR = 25, CLOUDS = 20, OVERCAST = 12, CLEARING = 8, RAIN = 10, THUNDER = 4, FOGGY = 6 },
    },
    {
        id = 'ocean', label = 'Offenes Meer',
        codes = { 'OCEANA' },
        cycle = { EXTRASUNNY = 10, CLEAR = 20, CLOUDS = 20, OVERCAST = 15, RAIN = 15, THUNDER = 10, FOGGY = 10 },
    },
}
-- Unbekannter Zonencode: suedlich von Y = 1200 -> Stadt, sonst Land
Config.FallbackSplitY = 1200.0

---------------------------------------------------------------------
-- Gipfel des Mount Chiliad: immer Schnee, richtig kalt
-- Vorerst AUS: der Berg ist normaler Teil von "Paleto & Norden".
---------------------------------------------------------------------
Config.Summit = {
    enabled = false,          -- true = Gipfel-Sonderregeln wieder an
    alwaysSnow = true,        -- true: Gipfel immer verschneit | false: Schnee nur, wenn der Schnee-Schalter an ist
    center = vector3(501.0, 5593.0, 795.0),
    radius = 600.0,           -- horizontaler Radius um den Gipfel
    minZ = 520.0,             -- erst ab dieser Hoehe gilt "Gipfel"
    weather = 'XMAS',         -- Schneedecke; bei Sturm im Gipfelbereich -> BLIZZARD
    stormWeather = 'BLIZZARD',
    temp = -18,
    label = 'Gipfel Mount Chiliad',
}

---------------------------------------------------------------------
-- Temperatur & Kaelte
---------------------------------------------------------------------
-- Echte Temperatur aus Schleswig-Holstein (Open-Meteo, kostenlos, kein API-Key).
-- Nur die TEMPERATUR ist echt, das Wetter laeuft weiter ueber den Zyklus.
-- Jede Zone bekommt einen Ort in SH -> ueberall aehnlich, aber leichte Unterschiede.
-- Faellt die Abfrage aus, gilt Config.Temperature.base wie gewohnt.
Config.RealTemperature = {
    enabled = true,
    intervalMinutes = 30,     -- seltener abfragen = ruhigere Temperatur
    weatherInfluence = 0.25,  -- Spielwetter aendert die echte Temperatur leicht (Regen kuehler, Sonne waermer)
    places = {
        city    = { label = 'Lübeck',     lat = 53.8655, lon = 10.6866 }, -- Los Santos
        north   = { label = 'Kiel',       lat = 54.3233, lon = 10.1228 }, -- Paleto & Norden
        desert  = { label = 'Neumünster', lat = 54.0727, lon = 9.9845 },  -- Sandy Shores & Harmony
        country = { label = 'Rendsburg',  lat = 54.3057, lon = 9.6634 },  -- Land & Kueste
        ocean   = { label = 'Helgoland',  lat = 54.1811, lon = 7.8857 },  -- Offenes Meer
    },
}

Config.Temperature = {
    base = 18,                -- Grundtemperatur, falls keine echten Daten da sind
    changePerSecond = 0.02,   -- so langsam passt sich die Temperatur an (0.02 = ca. 1 Grad pro Minute)
    weatherInfluence = 0.5,   -- wie stark das Wetter die Temperatur aendert (1 = voll, 0 = gar nicht)
    nightDrop = 7,            -- so viel kaelter nachts (22-6 Uhr)
    altitudeStart = 250.0,    -- ab dieser Hoehe wird es kaelter
    altitudePerMeter = 0.03,  -- Grad pro Meter darueber
    globalSnowDrop = 12,      -- Schnee-Schalter an -> so viel kaelter
    vehicleHeater = 18,       -- im Fahrzeug mit laufendem Motor waermer
    interior = 20,            -- in Innenraeumen feste Temperatur
}

Config.Cold = {
    enabled = false,          -- AUS (Wunsch): kein Zittern, kein Frost am Bildschirm, kein Langsamer, kein Schaden.
                              -- Temperatur wird trotzdem weiter berechnet (Handy-App).
    threshold = -4,          -- unter dieser gefuehlten Temperatur steigt die Unterkuehlung
                              -- (-4, damit normales SH-Winterwetter nicht ueberall frieren laesst; Gipfel bleibt hart)
    gainPerDegree = 0.06,     -- Unterkuehlung pro Sekunde und Grad unter threshold
    recoverPerSecond = 1.5,
    shiverAt = 30,            -- Zittern (Kamera) ab diesem Wert (0-100)
    slowAt = 60,              -- langsamer laufen, Frost am Bildschirm
    damageAt = 90,            -- Schaden ab hier
    damage = 2,               -- HP alle 3 Sekunden
    minHealth = 110,          -- Kaelte toetet nicht (100 = tot). Auf 0 setzen, wenn sie toeten darf
}

---------------------------------------------------------------------
-- Schnee-Gameplay
---------------------------------------------------------------------
Config.Snow = {
    gripFactor = 0.72,        -- Reifengrip auf Schnee (1.0 = normal)
    blizzardGripFactor = 0.58,
    slipChancePerSecond = 0.03, -- Chance beim Sprinten auszurutschen
    footprints = true,
    tireTracks = true,
    staminaDrain = true,      -- Sprinten kostet mehr Ausdauer
    npcTrafficFactor = 0.6,   -- weniger NPC-Verkehr bei Schnee
}

---------------------------------------------------------------------
-- Wind / Sturm-Physik
---------------------------------------------------------------------
Config.Wind = {
    scanRadius = 70.0,
    propsFrom = 0.30,         -- ab dieser Windstaerke bewegen sich lose Gegenstaende
    vehiclesFrom = 0.65,      -- ab hier werden Fahrzeuge geschoben
    ragdollFrom = 0.80,       -- ab hier koennen Fussgaenger umgeweht werden
    ragdollChance = 0.04,     -- pro Sekunde bei voller Staerke
    propAccel = 9.0,          -- m/s^2 bei Wind 1.0
    vehicleAccel = 2.2,
    gustStrength = 0.35,      -- Boeen +/- 35 %

    -- Modelle, die der Wind bewegt (Muelltonnen, Container, Kegel, Stuehle ...)
    -- factor = wie leicht (1 = normal, 0.3 = schwer)
    props = {
        { factor = 1.4, models = { 'prop_bin_01a','prop_bin_02a','prop_bin_03a','prop_bin_04a','prop_bin_05a','prop_bin_06a',
            'prop_bin_07a','prop_bin_07b','prop_bin_07c','prop_bin_07d','prop_bin_08a','prop_bin_08open','prop_bin_09a',
            'prop_bin_10a','prop_bin_10b','prop_bin_11a','prop_bin_11b','prop_bin_12a','prop_bin_13a','prop_bin_14a',
            'prop_bin_14b','prop_bin_beach_01a','prop_bin_beach_01d','prop_bin_delpiero','prop_bin_delpiero_b',
            'prop_cs_bin_01','prop_cs_bin_01_skinned','prop_cs_bin_02','prop_cs_bin_03' } },
        { factor = 1.8, models = { 'prop_rub_binbag_01','prop_rub_binbag_01b','prop_rub_binbag_03','prop_rub_binbag_03b',
            'prop_rub_binbag_04','prop_rub_binbag_05','prop_rub_binbag_06','prop_rub_binbag_08','prop_ld_rub_binbag_01',
            'prop_cs_rub_binbag_01','prop_cs_cardbox_01','prop_cardbordbox_01a','prop_cardbordbox_02a','prop_cardbordbox_03a',
            'prop_cardbordbox_04a','prop_cardbordbox_05a','prop_paper_bag_01','prop_rub_cardpile_01','prop_rub_cardpile_02',
            'prop_rub_cardpile_03','prop_rub_cardpile_04','prop_rub_cardpile_05','prop_rub_cardpile_06','prop_rub_cardpile_07' } },
        { factor = 0.45, models = { 'prop_dumpster_01a','prop_dumpster_02a','prop_dumpster_02b','prop_dumpster_3a',
            'prop_dumpster_4a','prop_dumpster_4b','prop_cs_dumpster_01a','p_dumpster_t' } },
        { factor = 1.6, models = { 'prop_roadcone01a','prop_roadcone01b','prop_roadcone01c','prop_roadcone02a',
            'prop_roadcone02b','prop_roadcone02c','prop_mp_cone_01','prop_mp_cone_02','prop_mp_cone_03','prop_mp_cone_04',
            'prop_barrier_work01a','prop_barrier_work02a','prop_barrier_work04a','prop_barrier_work05','prop_barrier_work06a',
            'prop_mp_barrier_02b','prop_consign_01a','prop_consign_02a','prop_sign_road_restriction_10' } },
        { factor = 1.2, models = { 'prop_chair_01a','prop_chair_01b','prop_chair_02','prop_chair_03','prop_chair_04a',
            'prop_chair_05','prop_chair_06','prop_chair_08','prop_chair_09','prop_chair_10','prop_table_01','prop_table_02',
            'prop_table_03','prop_table_03b','prop_table_04','prop_table_05','prop_table_06','prop_table_07','prop_patio_lounger1',
            'prop_patio_lounger1b','prop_patio_lounger_2','prop_patio_lounger_3','prop_beach_lounger','prop_parasol_01',
            'prop_parasol_02','prop_parasol_03','prop_parasol_04','prop_beach_parasol_01','prop_beach_parasol_02',
            'prop_beach_parasol_03','prop_beach_parasol_05','prop_beach_parasol_06','prop_beach_parasol_10',
            'prop_skid_chair_01','prop_skid_chair_02','prop_skid_chair_03','prop_bucket_01a','prop_bucket_02a' } },
        { factor = 0.8, models = { 'prop_skid_box_01','prop_skid_box_02','prop_skid_box_03','prop_skid_box_04',
            'prop_pallet_01a','prop_pallet_02a','prop_pallet_03a','prop_pallet_03b','prop_barrel_01a','prop_barrel_02a',
            'prop_barrel_02b','prop_boxpile_01a','prop_boxpile_02b','prop_boxpile_06a','prop_crate_11e','prop_box_wood02a' } },
    },
}

---------------------------------------------------------------------
-- Unwetter
---------------------------------------------------------------------
Config.Events = {
    tornado = {
        label = 'Tornado', icon = '🌪️',
        duration = 180, radius = 45.0, speed = 9.0, wobble = 120.0,
        pull = 22.0,              -- Sog nach innen
        lift = 16.0,              -- Auftrieb im Kern
        swirl = 26.0,             -- Drehgeschwindigkeit
        height = 160.0,
        weather = 'THUNDER',      -- Wetter fuer Spieler in der Naehe
        damageVehicles = true,
        lightningChance = 0.003,  -- Blitze in der Naehe (pro Bild)
        -- Aussehen des Trichters: Config.Sky.tornado
    },
    meteor = {
        label = 'Meteorhagel', icon = '☄️',
        duration = 120, radius = 450.0,
        minDelay = 1.2, maxDelay = 3.5,   -- Sekunden zwischen Einschlaegen
        bigChance = 0.12,
        flightTime = 5.0,                 -- Sekunden vom Auftauchen bis zum Einschlag (laenger = besser zu sehen)
        startHeight = 520.0,              -- so hoch ueber dem Boden taucht der Meteor auf
        startDistance = 650.0,            -- so weit seitlich (flacher Einflugwinkel)
        explosion = { normal = 4, big = 29 }, -- Explosionstypen (ROCKET / BLIMP)
        damage = true,
        rockModels = { 'prop_rock_4_big2', 'prop_rock_4_big', 'prop_rock_1_a', 'prop_rock_3_a' }, -- erstes vorhandenes wird genutzt
        visibleRange = 1400.0,

        -- Gluehen: echtes Licht am Meteor (beleuchtet Boden und Haeuser beim Anflug)
        light = { r = 255, g = 110, b = 35, range = 70.0, intensity = 20.0 },
        impactFlash = { range = 160.0, intensity = 60.0, ms = 450 },

        -- Sound (wird im Spiel erzeugt, keine Audiodateien noetig)
        sound = {
            enabled = true,
            volume = 0.8,                 -- 0.0 - 1.0
            audibleRange = 1200.0,        -- ab hier hoert man den Anflug (tiefes Grollen)
        },

        -- Sternschnuppen waehrend des Schauers (Aussehen siehe Config.Sky.shootingStars)
        shootingStars = { enabled = true, perMinute = 30, maxAtOnce = 4 },

        burnTime = { normal = 35, big = 75 }, -- so lange brennt der Stein nach dem Einschlag (Sekunden)
        -- Feuer beim Einschlag: Ring aus brennenden Stellen um den Krater
        -- ACHTUNG: GTA hat feste Grenzen fuer Feuer/Partikel. Zu hohe Werte = Spiel-Absturz.
        fire = {
            enabled = true,
            normal = 3, big = 5,              -- so viele Feuerstellen pro Einschlag
            radius = 5.0, radiusBig = 9.0,    -- so weit verteilt (Meter)
            maxGroundFires = 24,              -- hoechstens so viele Feuerstellen gleichzeitig (alle Einschlaege zusammen)
            maxDistance = 450.0,              -- nur Einschlaege in dieser Naehe bekommen Feuer/Rauch
            real = false,                     -- echtes GTA-Feuer (Schaden). AUS lassen – wird an alle uebertragen, Absturzgefahr
            maxRealFires = 4,                 -- falls real = true: hoechstens so viele gleichzeitig, ohne Ausbreitung
        },
        rockCollision = true,                 -- gelandete Steine sind feste Hindernisse
        rockStay = 180,                       -- so lange bleibt der Stein insgesamt liegen (Sekunden)
    },
    aurora = {
        enabled = false,                      -- vorerst gesperrt (nicht im Panel, kein Befehl, nicht automatisch)
        label = 'Nordlichter', icon = '🌌',
        duration = 1200,                      -- 20 Minuten
        -- Nur nachts und bei klarem Himmel sichtbar. Farben: green, purple, red, blue (zufaellig)
        schemes = { 'green', 'green', 'purple', 'blue', 'red' },
        -- Vorhaenge am Himmel: Richtung relativ zueinander, Entfernung, Hoehe ueber dem Spieler, Breite, Hoehe des Vorhangs
        curtains = {
            -- alpha = Deckkraft 0-255 (mit Textur darf es hoeher sein, die Grafik ist selbst schon weich)
            { offset = 0,   distance = 1700.0, height = 380.0, width = 2600.0, tall = 900.0, wave = 380.0, alpha = 230 },
            { offset = 25,  distance = 2300.0, height = 480.0, width = 2200.0, tall = 750.0, wave = 300.0, alpha = 170 },
            { offset = -35, distance = 2000.0, height = 440.0, width = 1600.0, tall = 650.0, wave = 260.0, alpha = 130, columns = 28 },
        },
    },
    starfall = {
        label = 'Sternschnuppen-Nacht', icon = '🌠',
        duration = 900,
        perMinute = 45, maxAtOnce = 5,
        radius = 1800.0,                      -- um den Spieler herum
    },
    tsunami = {
        label = 'Tsunami', icon = '🌊',
        warnSeconds = 75, speed = 16.0, band = 70.0, maxHeight = 28.0, push = 26.0,
        weather = 'THUNDER',
    },
    hurricane = {
        label = 'Hurrikan', icon = '🌀',
        duration = 480, radius = 1600.0, eye = 140.0, speed = 6.0, wobble = 300.0,
        lightningChance = 0.08,   -- pro Sekunde
        blackoutFlicker = true,
        spawnTornados = true, tornadoEvery = 75,
    },
    quake = {
        label = 'Erdbeben', icon = '🫨',
        duration = 28, minMagnitude = 4.0, maxMagnitude = 7.5, radiusPerMagnitude = 550.0,
        aftershocks = 2,
        damageVehicles = true,
        camShake = 0.2,           -- Kamerawackeln (vorher 3.5). 0 = gar nicht, 0.5 = deutlich
    },
    sandstorm = {
        label = 'Sandsturm', icon = '🏜️',
        duration = 420, zone = 'desert',
        damage = true,            -- leichter Schaden ohne Maske / Fahrzeug
        timecycle = 'glasses_orange', -- Farbfilter (leer lassen = nur Staub-Overlay)
        timecycleStrength = 0.55,
    },
    storm = {
        label = 'Sturm', icon = '💨',
        duration = 360, strength = 0.9, weather = 'THUNDER',
    },
}

-- Zufallsorte fuer "irgendwo" (wenn Admin nicht "bei mir" waehlt)
Config.RandomSpots = {
    tornado = { vector2(1700.0, 3250.0), vector2(2000.0, 4800.0), vector2(-300.0, 2500.0), vector2(-2200.0, 2300.0),
                vector2(1200.0, 2000.0), vector2(2600.0, 3500.0), vector2(400.0, 6500.0) },
    meteor  = { vector2(200.0, -900.0), vector2(1900.0, 3700.0), vector2(-200.0, 6300.0), vector2(-1200.0, -1300.0),
                vector2(1100.0, -600.0) },
    quake   = { vector2(-500.0, -700.0), vector2(1700.0, 3500.0), vector2(400.0, 5500.0), vector2(800.0, 1800.0) },
    hurricane = { vector2(-3500.0, -1500.0), vector2(-3500.0, 2500.0), vector2(500.0, -4000.0) },
}

-- Kuesten fuer Tsunamis. heading = Richtung in die die Welle laeuft (GTA: 0 Nord, 90 West, 180 Sued, 270 Ost)
Config.TsunamiCoasts = {
    { id = 'vespucci', label = 'Vespucci & Del Perro', origin = vector2(-2350.0, -900.0),  heading = 270.0, width = 3200.0, reach = 1500.0 },
    { id = 'port',     label = 'Hafen & Terminal',     origin = vector2(300.0, -3700.0),   heading = 0.0,   width = 4200.0, reach = 1250.0 },
    { id = 'paleto',   label = 'Paleto Bay',           origin = vector2(-250.0, 7350.0),   heading = 180.0, width = 2600.0, reach = 950.0 },
    { id = 'chumash',  label = 'Chumash & Westküste',  origin = vector2(-3650.0, 1000.0),  heading = 270.0, width = 2400.0, reach = 800.0 },
    { id = 'east',     label = 'Ostküste',             origin = vector2(4200.0, 3300.0),   heading = 90.0,  width = 4200.0, reach = 750.0 },
}

-- Automatische Unwetter (Zufall). Chancen pro Pruefung.
Config.AutoEvents = {
    enabled = true,
    intervalMinutes = 25,
    chances = { storm = 0.15, sandstorm = 0.12, tornado = 0.04, quake = 0.03, meteor = 0.0, tsunami = 0.0, hurricane = 0.0,
                aurora = 0.12, starfall = 0.08 },  -- Nordlicht/Sternschnuppen nur nachts (Spielzeit)
    minPlayers = 1,
}

---------------------------------------------------------------------
-- Himmel: Streifen, Sternschnuppen, Nordlicht-Qualitaet
---------------------------------------------------------------------
Config.Sky = {
    -- NICHT EINSCHALTEN: Texturen (DrawTexturedPoly) bringen das Spiel zum Absturz
    -- (Crash "washington-montana-delta", bestaetigt). Ohne Texturen wird alles mit
    -- einfachen Flaechen gezeichnet: Streifen aus mehreren weichen Schichten, Trichter aus Flaechen.
    useTextures = false,

    -- Absturz-Schutz beim Zeichnen (Streifen, Trichter, Nordlicht):
    trails = true,                -- Notschalter: false = Meteor-/Sternschnuppen-Streifen komplett aus
    nearClip = 8.0,               -- Flaechen naeher als so viele Meter vor der Kamera (oder dahinter) nicht zeichnen
    maxPolysPerFrame = 3200,      -- hoechstens so viele Flaechen pro Bild (Trichter braucht ca. 2300)

    -- Leuchtender Streifen hinter jedem Meteor (5 Schichten = weiches Gluehen)
    -- Farbverlauf: Kopf (weiss-gelb) -> Mitte (orange) -> Ende (dunkelrot/rauchig), Deckkraft 0-255
    meteorTrail = {
        points = 36, step = 8.0, dieMs = 3000,
        -- Breite richtet sich nach dem Stein: Kern ~ Steingroesse, Schein etwas breiter
        rockFactor = 1.0,         -- 1.0 = Kern so breit wie der Stein; mehr = dickerer Streifen
        bigFactor = 1.15,         -- grosse Meteore (mehr Feuer drumherum) etwas breiter
        minWidth = 1.2, maxWidth = 5.0, -- Sicherheitsgrenzen (Meter, halbe Breite)
        tailWidth = 0.12,         -- Breite am Schweif-Ende (Anteil vom Kopf) -> laeuft spitz aus
        taper = 1.3,              -- wie schnell er schmaler wird (hoeher = frueher schmal)
        -- Schichten { Breite (x Steinradius), Deckkraft, Kern-Helligkeit }
        layers = {
            { 2.4, 0.10 },        -- ganz aussen: Hauch von Glut
            { 1.7, 0.18 },
            { 1.15, 0.32 },       -- Glut
            { 0.75, 0.55, 0.45 },
            { 0.4, 0.9, 0.9 },    -- heller Kern (kommt aus dem Stein)
        },
        head = { 255, 248, 225 }, mid = { 255, 125, 40 }, tail = { 120, 45, 30 },
        glowAlpha = 150, coreAlpha = 255,
    },
    -- Sternschnuppen (Meteorhagel und Sternschnuppen-Nacht)
    shootingStars = {
        height = { 350.0, 750.0 },        -- Hoehe ueber dem Spieler
        length = { 300.0, 700.0 },        -- so weit fliegen sie
        seconds = { 0.9, 2.0 },           -- so lange sind sie zu sehen
        width = 3.0,
        trailPoints = 26,
        colors = { { 255, 230, 180 }, { 255, 230, 180 }, { 200, 220, 255 }, { 170, 255, 200 } },
    },
    -- Nordlicht: mehr Spalten/Zeilen = weicher, kostet aber mehr Leistung
    auroraQuality = { columns = 44, rows = 6 },

    -- Tornado-Trichter: Kegel aus halbdurchsichtigen Flaechen mit sich drehenden Spiralbaendern
    tornado = {
        enabled = true,
        -- Einstellungen fuer den Trichter ohne Textur (der wird benutzt)
        flat = {
            segments = 14, rings = 11,    -- Feinheit (mehr = runder, kostet Leistung)
            rimStrength = 0.55,           -- Volumen: Raender dichter als die Mitte (0 = flach, 1 = nur Rand)
            noise = 0.14,                 -- wie stark der Rand beult (0 = glatter Kegel)
            bend = 18.0,                  -- leichte S-Kurve (Meter)
            cloudAlpha = 0.55,            -- Deckkraft der Wolkendecke oben
            -- Schalen: innen dicht und schnell, aussen duenn und langsamer -> weiche Kanten
            shells = {
                { scale = 0.7,  spin = 2.3, alpha = 0.48 },
                { scale = 1.0,  spin = 1.7, alpha = 0.50 },
                { scale = 1.3,  spin = 1.1, alpha = 0.22 },
            },
            -- Farben ueber die Hoehe (werden nachts automatisch dunkler)
            colors = {
                bottom = { 172, 150, 122 },   -- staubig braun
                middle = { 150, 150, 152 },   -- grau
                top    = { 92, 98, 110 },     -- dunkle Wolke
            },
            -- Staubwolke am Fuss
            skirt = { enabled = true, radius = 1.3, height = 38.0, spin = 3.0, alpha = 0.32 },
        },
        height = 280.0,               -- so hoch ist der Trichter (Meter)
        bottomRadius = 10.0,          -- unten (am Boden) so breit
        topScale = 2.4,               -- oben = Tornado-Radius x topScale
        flare = 2.1,                  -- wie stark er sich nach oben trichterfoermig weitet (hoeher = laenger schlank)
        sway = 28.0,                  -- wie stark der obere Teil hin und her schwankt
        segments = 16, rings = 10,    -- Feinheit (mehr = runder, kostet Leistung)
        alpha = 235,                  -- Deckkraft 0-255
        dayShade = 175, nightShade = 45, -- Helligkeit tagsueber / nachts (0-255)
        cloudScale = 3.2,             -- Groesse der Wolkendecke oben
        layers = {                    -- innen dicht und schnell, aussen duenn und langsamer
            { scale = 1.0,  spin = 1.7, alpha = 1.0 },
            { scale = 1.28, spin = 1.1, alpha = 0.45 },
        },
    },
}

-- Partikel (falls ein Effekt bei deinem Gamebuild nicht passt, hier tauschen)
Config.Particles = {
    tornadoColumn = { dict = 'core', name = 'ent_amb_smoke_foundry' },
    tornadoBase   = { dict = 'core', name = 'ent_amb_smoke_foundry_white' },
    tornadoDebris = { dict = 'core', name = 'ent_dst_rocks' },
    tornadoDust   = { dict = 'core', name = 'exp_grd_bzgas_smoke' },     -- Staubring am Boden
    meteorFire    = { dict = 'core', name = 'fire_wrecked_plane_cockpit' },   -- Feuer am Stein
    meteorTrail   = { dict = 'core', name = 'ent_amb_smoke_foundry' },        -- dicke Rauchfahne
    meteorFlame   = { dict = 'core', name = 'veh_exhaust_afterburner' },      -- Flammenschweif
    meteorGlow    = { dict = 'core', name = 'proj_flare_fuse' },              -- heller Glutkern
    meteorSparks  = { dict = 'core', name = 'ent_sht_electrical_box' },       -- Funken im Flug (einzeln)
    meteorBurst   = { dict = 'core', name = 'exp_air_molotov' },              -- Feuerballen entlang der Spur
    meteorImpact  = { dict = 'core', name = 'ent_dst_rocks' },                -- Gesteinsbrocken beim Aufprall
    meteorDust    = { dict = 'core', name = 'exp_grd_bzgas_smoke' },          -- Staubwolke beim Aufprall
    meteorSmoke   = { dict = 'scr_agencyheistb', name = 'scr_env_agency3b_smoke' }, -- Rauchsaeule danach
    starTrail     = { dict = 'core', name = 'proj_flare_fuse' },              -- Sternschnuppe
    waveSplash    = { dict = 'core', name = 'water_splash_veh_out' },
    quakeDust     = { dict = 'core', name = 'ent_dst_dust' },
}
