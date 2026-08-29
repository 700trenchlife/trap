fx_version "cerulean"
game "gta5"
author "bannz"
description "bannz trap phone"
version "1.0.0"

shared_script "@es_extended/imports.lua"
shared_script "@ox_lib/init.lua"
shared_script "config/main.lua"

client_scripts {
    "client/main.lua"
}

server_scripts {
    "@oxmysql/lib/MySQL.lua",
    "server/main.lua"
}

ui_page "html/ui.html"

files {
    "html/ui.html",
    "html/style.css",
    "html/script.js",
    "html/hotties-logo.png"
}

dependencies {
    "es_extended",
    "ox_inventory",
    "ox_target",
    "ox_lib",
    "oxmysql"
}
