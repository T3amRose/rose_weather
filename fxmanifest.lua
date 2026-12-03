fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rose_weather'
author 'Rose'
description 'Eigenes Zonen-Wettersystem: Schnee mit Gameplay, Kaelte, Sturm-Physik, Tornado, Meteorhagel, Tsunami, Hurrikan, Erdbeben, Sandsturm'
version '1.0.0'

shared_scripts {
    'config.lua',
    'shared/utils.lua',
}

server_scripts {
    'server/main.lua',
    'server/events.lua',
    'server/temperature.lua',
}

client_scripts {
    'client/main.lua',
    'client/wind.lua',
    'client/snow.lua',
    'client/cold.lua',
    'client/events.lua',
    'client/sky.lua',
    'client/nui.lua',
    'client/phone.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/phone/index.html',
    'html/phone/app.css',
    'html/phone/app.js',
    'html/phone/icon.svg',
    'html/sky/aurora.html',
    'html/sky/glow.html',
    'html/sky/tornado.html',
}
