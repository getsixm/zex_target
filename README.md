# zex_target

Hold a key (Alt), aim at a person, a vehicle, an object or a place, choose what to do. It needs no other resource, and works with any script.

A resource for [ZexM](https://getzexm.com) servers. Version `1.1.1`, the one that comes with ZexM 0.4.6. It is public and you can modify it: see [the license](#license). What changed: [CHANGELOG](CHANGELOG.md).

> [!WARNING]
> The ZEX resources are still in beta. Names and settings can change between two versions.

| | |
|---|---|
| Needs | a ZexM server |
| Works better with | [`zexframework`](https://github.com/getsixm/zex) |
| Documentation | [getzexm.com/docs/zex/target](https://getzexm.com/docs/zex/target/) |

## Install

A server created with the ZexM launcher already has this resource. To add it to another server, or to take this version:

1. Stop the server. If it already has a folder `zex_target`, keep a copy: your changes would be lost.
2. Put this repository in the `resources` folder of the server. The folder must be named exactly `zex_target`: in the ZIP of GitHub, it is `zex_target-main`, rename it.
3. In `server.cfg`:

```cfg
ensure zex_target
```

4. Start the server.

## How it works

The player holds Alt: a dot in the middle of the screen. On something, it becomes the key to press, with the list of the choices next to it. The mouse wheel or the arrows make the list slide under the key, a click or E chooses, Alt up closes.

## In your script

```lua
-- Client. Every vehicle
exports.zex_target:Add({ type = 'vehicle' }, { text = 'Wash', icon = 'car', action = function(t) wash(t.entity) end })

-- A model, with two choices
exports.zex_target:Add({ model = 'thrax' }, {
  { text = 'Sell', icon = 'money', serverEvent = 'garage:sell' },
  { text = 'Repair', icon = 'wrench', condition = function(t) return hasTools() end, action = repair },
})

-- A place
local id = exports.zex_target:Add({ coords = vector3(-2148.2, -5613.6, 4.8), radius = 1.0 }, { text = 'Open the shop', action = openShop })
exports.zex_target:Remove(id)
```

| Function (client) | |
|---|---|
| `Add(what, choices)` | one choice or a list; returns a number |
| `Remove(number)` | `true`, or `false` if it is already gone |
| `AddFor(owner, what, choices)` | for a resource that adds them for others: `owner` is the resource they belong to |
| `IsAiming()` | `true` while the player holds the key |
| `AimsAtEntities()` | `false`: this ZexM only lets places be aimed at. Keep a key or a command for players, vehicles and objects |

Everything goes away with the resource that added it.

## The dots

A small dot shows each fixed place where something can be chosen, from 6 metres: a place, an object that does not move, a weapon on the ground. Several choices at the same place make one dot. When a `condition` hides all of them, there is none. A wall, a vehicle, a menu or death hides them. Close enough to use it, the dot opens (with a ZexM that draws it): the aiming key of the player, and the first choice they can take. One at a time, the closest. Nothing to write in your script.

Never on a player, a passer-by, an animal or a vehicle, nor on an object that someone carries, nor for `{ type = 'object' }` or `'any'`: the whole city would have one.

| `point`, next to what to aim at | |
|---|---|
| nothing, or `true` | a dot in the middle of the place or of the object |
| `false` | no dot |
| `vector3(…)` | exactly there: the button of an elevator, the handle of a door. With `entity` or `model`, in metres from the object: right, forward, up |

```lua
exports.zex_target:Add({ model = 'prop_atm_01', point = vector3(0.0, -0.3, 1.2) }, { text = 'Withdraw', action = withdraw })
```

`Config.Points`: `'always'`, `'aim'` (only while Alt is held) or `'never'`. The conditions of the places closer than 6 metres are then read four times a second, even without Alt: keep them short, and never call `Wait` in them.

| What to aim at | |
|---|---|
| `{ type = 'player' }` | or `'ped'`, `'vehicle'`, `'object'`, `'any'` |
| `{ type = 'here' }` | always, where the player is: for what is not a thing to touch. Give it a `condition` or a function; `t.look` is the point they look at |
| `{ model = 'thrax' }` | or a list: `{ 'thrax', 'sultan' }` |
| `{ entity = entity }` | or a list |
| `{ coords = vector3(…), radius = 1.0 }` | a place, seen from anywhere; better for small objects, some cannot be touched by the aim |

| A choice | |
|---|---|
| `text` | what it says, in the language of your players |
| `icon` | `hand`, `bag`, `box`, `key`, `lock`, `door`, `car`, `person`, `money`, `search`, `talk`, `wrench`, `heart`, `lift`, `garage`, `cuffs`, or the address of an image: `'https://cfx-nui-my_script/icon.png'` |
| `badge` | a number or a letter in the place of the icon: a floor |
| `note` | a few words after the text: `'You are here'`, `'Closed'` |
| `distance` | metres between the player and what they aim at, 2.5 if you write nothing |
| `condition` | a function: `true` shows the choice. Called while the player aims, keep it short |
| `keep` | `true`: always shown. With too many choices, the last ordinary ones leave their line |
| `id` | for a line whose text changes while it is shown (a countdown): the same line stays chosen |
| `disabled` | `true`: grey, cannot be chosen |
| `current` | `true`: the one now, cannot be chosen. A `note` says why |
| `start` | `true`: the list opens on this line, when it can be chosen. Without it, on the first one |
| `action`, `event` or `serverEvent` | a function, the name of an event of the client, or of the server. They receive `t` |

Instead of the choices, a function that receives `t` and returns the list: it is read again ten times a second while the player aims, so keep it short and never call `Wait` in it. Every line is there, they scroll, four on each side of the key. Its distance is written with what is aimed at: `{ coords = …, radius = 1.0, distance = 2.0 }`.

```lua
exports.zex_target:Add({ coords = lift, radius = 1.2 }, function(t)
  local list = {}
  for i, name in ipairs(floors) do
    list[i] = { text = name, badge = i, current = i == here, note = i == here and 'You are here' or nil, disabled = closed[i], action = function() goTo(i) end }
  end
  return list
end)
```

`t`: `type`, `entity`, `model`, `coords`, `distance`, for a place `aimed` (the type of what is behind the dot), and `player` (the number of the player aimed at) or `network` (a vehicle: its number on the server). A server event receives `type`, `model`, `coords`, `player` and `network`: check the distance and the right there before you do anything.

## Settings

`config.lua`: the key (`Key`), the usual distance (`Distance`), how many choices at most (`Lines`, 6), the colour (`Accent`) and the language (`Language`). With zexframework, the colour and the language are its own. The key is the same for all the players.

At rest: the dots, chosen four times a second among the closest places, and the objects around searched once a second, only when a script gave a model. `Config.Points = 'aim'` or `'never'`: nothing runs. While the key is held, it looks ten times a second.

## With zexframework

Use `ZEX.AddTarget(what, choices)`, or `ZEX.AddPoint(…)`, which shows a key to press on the servers without `zex_target`. `Config.Resources = { Target = '' }` turns it off for the scripts of ZEX, another name gives the choices to another resource.

## Another resource instead

With zexframework, its name in `Config.Resources.Target`: it needs the client exports `AddFor(owner, what, choices)` (returns a number), `Remove(number)` and `AimsAtEntities()`, with the same `what` and `choices` as above. `zex_actions`, `zex_fuel`, `zex_inventory` and your scripts that use `ZEX.AddTarget` or `ZEX.AddPoint` then use it, without a change. A script that calls `exports.zex_target:Add` itself needs `provide 'zex_target'` in your resource, and an export `Add`.

## What is not checked in the game yet

Objects of the street: their model is enough, write `{ model = 'prop_…' }`.

The dots need the ZexM that has `ZexM.SetPoints`, with `set 6m_points_fixes 1`; without it there is none, nothing is searched for them, and the rest works.

It needs the ZexM that has `ZexM.GetCameraTarget`. With an older one, only the places can be aimed at, and `AimsAtEntities()` says `false`.

## Report a problem

Open an issue with the version of ZexM, what you did and what the console says. Issues are public: never paste your `server.cfg`, a password, an IP address or the license of a player.

## License

Public and modifiable: you may use this resource and change it for your own servers. You may not redistribute or sell it, even modified. The files that your server sends to the players who join it do not count as redistribution. The whole text: [LICENSE](LICENSE). The fonts have their own license, next to them.

The framework, `zexframework` and `zex_sql`, is under another license, MIT: [github.com/getsixm/zex](https://github.com/getsixm/zex).

ZexM is not affiliated with Rockstar Games or Take-Two Interactive.
