-- zex_target: hold a key, aim at someone or something, choose what to do. It needs nothing else and works with any script.
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'zex_target'
description 'Aim at a person, a vehicle, an object or a place, and choose what to do'
version '1.1.1'

client_scripts { 'config.lua', 'client/key_names.lua', 'client/choices.lua', 'client/aim.lua', 'client/points.lua' }

ui_page 'page/index.html'
files { 'page/index.html', 'page/pose.css', 'page/pose.js', 'page/fonts/*' }
