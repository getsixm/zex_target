-- The key is held: a dot in the middle of the screen, and the list of what can be done. At rest, nothing runs.
-- While this runs, the game no longer shows its own prompts, nor does what they offered (tills, cameras, alarms), even with
-- 6m_interactions_jeu 1. Doors and getting in a vehicle stay with the game. Given back by itself when this stops.
if SixM and SixM.TakeInteractions then SixM.TakeInteractions(true) end

local NAME = '+zex_target'
local UP, DOWN, TAKE = { 15, 172 }, { 14, 173 }, { 24, 38 }   -- wheel or arrows; left click or E
-- The game does not get them meanwhile: the wheel, E, the weapons, then every shot, blow and aim.
local CUT = { 14, 15, 16, 17, 37, 38, 44, 45, 172, 173, 24, 25, 68, 69, 91, 92, 140, 141, 142, 257, 263, 264 }
local function cut()
  for _, k in ipairs(CUT) do DisableControlAction(0, k, true) end
  DisablePlayerFiring(PlayerId(), true)
end
-- Right now, instead of a quarter of a second later.
local function giveBack()
  for _, k in ipairs(CUT) do EnableControlAction(0, k, true) end
  DisablePlayerFiring(PlayerId(), false)
end
local BUTTONS = { 24, 25, 38 }   -- still held when the aiming key goes up: they stay cut until released, or they would strike
local EVERY = 100            -- milliseconds between two looks
local STILL = 400            -- the camera does not move: between two rays. Each one costs the game 4 ms
local aiming, ready = false, false
local again = false          -- the key came back before the end of the last time
local server = GetConvar('zex_language', '')   -- zexframework: one language for all its scripts
local style = { accent = Config.Accent, lang = server ~= '' and server or Config.Language }

local function page(m) SendNUIMessage(m) end
local function pressed(keys)
  for _, k in ipairs(keys) do if IsDisabledControlJustPressed(0, k) then return true end end
  return false
end
local function released(keys)
  for _, k in ipairs(keys) do if IsDisabledControlJustReleased(0, k) then return true end end
  return false
end
local function held(keys)
  for _, k in ipairs(keys) do if IsDisabledControlPressed(0, k) then return true end end
  return false
end
function Possible()
  return ready and not IsNuiFocused() and not IsPauseMenuActive() and not IsEntityDead(PlayerPedId())
end

-- False: this ZexM cannot tell what the camera looks at. Only the places can be aimed at: not a player, a vehicle or an object.
local function aimsAtEntities() return SixM.GetCameraTarget ~= nil end
exports('AimsAtEntities', aimsAtEntities)

-- Where the camera looks.
local function view()
  local r = GetFinalRenderedCamRot(2)
  local pitch, yaw = math.rad(r.x), math.rad(r.z)
  return GetFinalRenderedCamCoord(), vector3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))
end

local function hide(on) if SixM.SetKeyMappingHidden then SixM.SetKeyMappingHidden(NAME, on) end end

local function free(f) return f and not f.choice.disabled and not f.choice.current end
-- The next line that can be chosen, 0 if there is none.
local function step(found, at, by)
  for _ = 1, #found do
    at = (at + by - 1) % #found + 1
    if free(found[at]) then return at end
  end
  return 0
end
-- Where the list opens: on the line of 'start', else on the first that can be chosen.
local function opening(found)
  for i, f in ipairs(found) do if f.choice.start and free(f) then return i end end
  return step(found, 0, 1)
end
-- What a line is: who added it, for what, and its id, else its text and its number among those with the same text.
local function name(found, at)
  local f = found[at]
  if not f then return end
  local t, p = f.t, f.t.position   -- an object of the street has no number: its place says which one
  local whose = ('%d %s '):format(f.from, (t.entity or 0) == 0 and p and ('%.1f %.1f %.1f'):format(p.x, p.y, p.z) or tostring(t.entity or 0))
  if f.choice.id ~= nil then return whose .. 'id ' .. tostring(f.choice.id) end
  local n = 0
  for i = 1, at do if found[i].text == f.text and found[i].from == f.from then n = n + 1 end end
  return whose .. n .. ' ' .. f.text
end
-- The list has changed: the same line stays chosen, wherever it is now.
local function follow(found, at, was)
  for i, f in ipairs(found) do if name(found, i) == was and free(f) then return i end end
  return opening(found)
end

local function aim()
  local found, at, shown, next = {}, 1, '', 0
  local taking = nil   -- the choice under the click or E, done when the key goes up: the press never reaches the game
  local target, cast, from, toward = nil, 0, nil, nil   -- what the last ray touched, when, and from where
  hide(true)
  local chosen = false
  page({ action = 'aim', on = true })
  while aiming and Possible() do
    cut()
    local now = GetGameTimer()
    if now >= next then
      next = now + EVERY
      local eye, look = view()
      if not target or now - cast >= STILL or #(eye - from) > 0.05 or #(look - toward) > 0.01 then
        target, cast, from, toward = aimsAtEntities() and SixM.GetCameraTarget(math.min(50.0, Reach() + 1.0)) or { type = 'none' }, now, eye, look
      end
      local was = name(found, at)
      found = Find(target, eye, look)
      PointsAimed(found)
      local texts = {}
      for i, f in ipairs(found) do texts[i] = { text = f.text, icon = f.icon, badge = f.choice.badge, note = f.choice.note, disabled = f.choice.disabled or nil, current = f.choice.current or nil } end
      local same = json.encode(texts)
      local to = follow(found, at, was)
      if to ~= at or name(found, to) ~= was then taking = nil end   -- another line under the click, even with the same words: nothing is done
      if same ~= shown then
        shown, at = same, to
        page({ action = 'list', choices = texts, at = at })
      elseif to ~= at then
        at = to
        page({ action = 'at', at = at })
      end
    end
    if #found > 0 then
      local to = pressed(DOWN) and step(found, at, 1) or pressed(UP) and step(found, at, -1) or at
      if to ~= at then
        at = to
        page({ action = 'at', at = at })
      end
      if pressed(TAKE) then taking = at end
      if taking and released(TAKE) then
        if taking == at and free(found[at]) then
          page({ action = 'taken', at = at })
          chosen = true
          Choose(found[at])
          break
        end
        taking = nil
      end
    end
    Wait(0)
  end
  page({ action = 'aim', on = false })
  PointsAimed(nil)
  again = false   -- released and pressed again in one frame: that was still this time
  -- The click that chose must not also strike: the keys stay cut while the click or E is held, even when a window of
  -- the choice has the focus, then 300 ms more; and while the aiming key is held. Without a choice there is no such
  -- wait: the aiming key pressed again at once must open the menu.
  local after = chosen and GetGameTimer() + 300 or 0
  local function dead() return IsEntityDead(PlayerPedId()) end
  while not again and not dead() and (held(BUTTONS) or GetGameTimer() < after or (aiming and Possible())) do
    if held(TAKE) then after = GetGameTimer() + 300 end
    cut()
    Wait(0)
  end
  if dead() or not chosen and not again and not IsNuiFocused() then giveBack() end   -- after a choice, the click fades out by itself
  hide(false)
end

local running = false
RegisterCommand(NAME, function()
  if aiming or not HasChoices() or not Possible() then return end
  aiming, again = true, running
  if running then return end
  running = true
  CreateThread(function()
    local ok, err
    repeat
      again = false
      ok, err = pcall(aim)
    until not ok or not again
    aiming, running, again = false, false, false
    if not ok then
      hide(false)
      page({ action = 'aim', on = false })
      PointsAimed(nil)
      print(('^1zex_target: %s^7'):format(tostring(err)))
    end
  end)
end, false)
RegisterCommand('-zex_target', function() aiming = false end, false)
exports('IsAiming', function() return aiming end)

-- The key that chooses, as it is on the keyboard of the player: E.
local function keyName()
  local name = tostring(GetControlInstructionalButton(0, TAKE[2], true)):gsub('^t_', '')
  return (name == '' or name == '?') and 'E' or name
end

-- The colour and the language. zexframework gives its own.
local styled = false
local function sendStyle()
  if ready then page({ action = 'settings', accent = style.accent, lang = style.lang, key = keyName() }) end
end
AddEventHandler('zex_target:style', function(s)
  if type(s) ~= 'table' then return end
  style.accent = type(s.accent) == 'string' and s.accent:match('^#%x%x%x%x%x%x$') or style.accent
  style.lang = type(s.lang) == 'string' and s.lang or style.lang
  styled = true
  sendStyle()
end)
RegisterNUICallback('ready', function(_, answer)
  answer({})
  ready = true
  TriggerEvent('zex_target:ready')
  sendStyle()
end)

-- The key, once its name is known in the language of the server.
CreateThread(function()
  local stop = GetGameTimer() + 10000
  while not styled and GetResourceState('zexframework') == 'started' and GetGameTimer() < stop do
    TriggerEvent('zex_target:ready')
    Wait(200)
  end
  RegisterKeyMapping(NAME, KeyNames[style.lang] or KeyNames[tostring(style.lang):sub(1, 2)] or KeyNames.en, 'keyboard', Config.Key)
end)
AddEventHandler('onClientResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() then return end
  if running then giveBack() end
  hide(false)
end)
