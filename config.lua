Config = {}

Config.Key = 'LMENU'      -- the key to hold: Alt. The same for all the players
Config.Lines = 6          -- the most choices shown at the same time
Config.Distance = 2.5     -- metres between the player and what they aim at, when the choice does not say

-- A small dot on each fixed place where something can be chosen: an elevator, a garage, a machine, a weapon on the ground.
Config.Points = 'always'       -- 'always', 'aim': only while the key is held, or 'never'
Config.PointDistance = 6.0     -- metres
Config.PointsMost = 8          -- the most dots at the same time, the closest ones

-- With zexframework, the colour and the language are the ones of its config.lua.
Config.Accent = '#cf1236'
Config.Language = 'en'
