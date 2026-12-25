-- What can be chosen, and on what.
--
--   local id = exports.zex_target:Add({ type = 'vehicle' }, { text = 'Wash', icon = 'car', action = function(t) … end })
--   exports.zex_target:Remove(id)
--
-- On what: { type = 'player', 'ped', 'vehicle', 'object' or 'any' }
--          { type = 'here' }: always, where the player is. With a condition, or a function: t.look is where they look
--          { model = 'thrax' }, or a list of models
--          { entity = entity }, or a list
--          { coords = vector3(…), radius = 1.5 }: a place. Something long: also ends = { vector3(…), vector3(…) }
--          Any of them, also point: a small dot is drawn on a place or an object that does not move. false: none.
--          vector3(…): exactly there (for an entity or a model: from the object). README.md
-- A choice, or a list of them: { text, icon, badge, note, distance, condition, keep, start, disabled, current, action, event, serverEvent }
-- Or a function(t) that returns the list, read again while the player aims: every line is there, they scroll.
--   condition(t)   true: shown. Read again while the player aims
--   keep           true: always shown, the last ordinary ones leave their line
--   badge          a number or a letter in the place of the icon: 3
--   note           a few words after the text: 'You are here'
--   start          true: the list opens on this line
--   disabled       true: grey, cannot be chosen
--   current        true: the one now, cannot be chosen. Better with a note
--   action(t)      or event, or serverEvent: a name, called with t
-- t: { type, entity, model, coords, distance, player, network }   player: the number of the player aimed at
--    a place also has aimed: the type of what is behind the dot
-- Everything goes away with the resource that added it.
local TYPES = { player = true, ped = true, vehicle = true, object = true, any = true, here = true }
local all, last = {}, 0   -- number → { owner, what, choices }

local function hash(model) return type(model) == 'number' and model or GetHashKey(tostring(model)) end
local function set(l, read)
  local s = {}
  for _, v in ipairs(type(l) == 'table' and l or { l }) do s[read and read(v) or v] = true end
  return s
end

-- What was asked, or an error that says how to write it: shown with the line of the script that asked.
local function whatOf(w)
  if type(w) == 'table' then
    local point = w.point
    if point ~= nil and type(point) ~= 'boolean' then
      local ok, p = pcall(function() return vector3(point.x + 0.0, point.y + 0.0, point.z + 0.0) end)
      if not ok then error('zex_target: point is true, false or vector3(x, y, z)', 4) end
      point = p
    end
    if TYPES[w.type] then return { type = w.type, point = point } end
    if w.model ~= nil then return { models = set(w.model, hash), point = point } end
    if w.entity ~= nil then return { entities = set(w.entity), point = point } end
    if w.coords then
      local a, b = table.unpack(type(w.ends) == 'table' and w.ends or {})
      if a and b then a, b = vector3(a.x + 0.0, a.y + 0.0, a.z + 0.0), vector3(b.x + 0.0, b.y + 0.0, b.z + 0.0) end
      return { at = vector3(w.coords.x + 0.0, w.coords.y + 0.0, w.coords.z + 0.0), radius = tonumber(w.radius) or 1.0, a = a, b = b and a and b or nil, point = point }
    end
  end
  error("zex_target: write { type = 'vehicle' }, { model = 'thrax' }, { entity = entity } or { coords = vector3(x, y, z), radius = 1.5 }", 4)
end

-- far: the list of a function, and the distance written with what is aimed at.
local function choicesOf(l, far)
  if type(l) ~= 'table' then error("zex_target: a choice is { text = 'Open', action = function(t) end }", 4) end
  local list = {}
  for i, c in ipairs(l.text ~= nil and { l } or l) do
    local idle = type(c) == 'table' and (c.disabled or c.current)
    if type(c) ~= 'table' or c.text == nil or not (idle or c.action or c.event or c.serverEvent) then
      error("zex_target: a choice is { text = 'Open', action = function(t) end }, or event = 'name', or serverEvent = 'name'", 4)
    end
    list[i] = { text = tostring(c.text), icon = c.icon and tostring(c.icon) or nil, badge = c.badge ~= nil and tostring(c.badge) or nil, note = c.note and tostring(c.note) or nil, start = c.start == true, distance = tonumber(c.distance) or far or Config.Distance,
      id = c.id, live = far ~= nil, condition = c.condition, keep = far ~= nil or c.keep == true, disabled = c.disabled == true, current = c.current == true, action = c.action, event = c.event, serverEvent = c.serverEvent }
  end
  return list
end

local function add(owner, what, choices)
  last = last + 1
  local meta = type(choices) == 'table' and getmetatable(choices)
  local live = (type(choices) == 'function' or type(meta) == 'table' and meta.__call) and choices or nil   -- a function of another resource can come as a table
  all[last] = { owner = owner, what = whatOf(what), choices = live and {} or choicesOf(choices), live = live, distance = tonumber(what.distance) or Config.Distance }
  PointsAgain()
  return last
end

local function caller() return GetInvokingResource() or GetCurrentResourceName() end
exports('Add', function(what, choices) return add(caller(), what, choices) end)
-- For a framework that adds them for other resources: the resource they belong to.
exports('AddFor', function(owner, what, choices) return add(tostring(owner), what, choices) end)
exports('Remove', function(id)
  if not all[id] then return false end
  all[id] = nil
  PointsAgain()
  return true
end)
AddEventHandler('onClientResourceStop', function(resource)
  for id, a in pairs(all) do if a.owner == resource then all[id] = nil end end
  PointsAgain()
end)

-- Aiming --------------------------------------------------------------------------------------------

function HasChoices() return next(all) ~= nil end
function Targets() return pairs(all) end
function TargetOf(id) return all[id] end

-- The farthest a choice can be used: the ray does not need to go further.
function Reach()
  local far = 0.0
  for _, a in pairs(all) do
    if a.live then far = math.max(far, a.distance) end
    for _, c in ipairs(a.choices) do far = math.max(far, c.distance) end
  end
  return far
end

-- A mistake is said once: a line of a function is new each time, so it is kept with the function.
local function holds(c, t, a)
  if not c.condition then return true end
  local ok, yes = pcall(c.condition, t)
  local who = c.live and a or c
  if not ok and not who.told then
    who.told = true
    print(('^1zex_target: the condition of "%s" failed: %s^7'):format(c.text, tostring(yes)))
  end
  return ok and yes ~= false and yes ~= nil
end

-- The list of a function, now. A mistake in it: no line, said once.
local function live(a, t)
  local ok, list = pcall(function()
    local l = a.live(t)
    return l and choicesOf(l, a.distance) or {}
  end)
  if ok then return list end
  if not a.told then
    a.told = true
    print(('^1zex_target: the list given by %s failed: %s^7'):format(a.owner, tostring(list)))
  end
  return {}
end

-- Is there something to choose here, once close enough? And the first choice they could take from where they stand, or nil.
function Offers(a, t)
  local any = false
  for _, c in ipairs(a.live and live(a, t) or a.choices) do
    local close = not c.disabled and not c.current and t.distance <= c.distance
    if (close or not any) and holds(c, t, a) then
      any = true
      if close then return true, c.text end
    end
  end
  return any
end

-- Is the player looking at this place? eye, look: the camera. far: where the ray stopped.
local function near(at, radius, eye, look, far)
  local to = at - eye
  local along = to.x * look.x + to.y * look.y + to.z * look.z
  if along < 0 or along - radius > far then return false end
  return #(to - look * along) <= radius
end
local STEPS = 8   -- along something long
local function seen(a, eye, look, far)
  if near(a.at, a.radius, eye, look, far) then return true end
  for i = 0, a.b and STEPS or -1 do
    if near(a.a + (a.b - a.a) * (i / STEPS), a.radius, eye, look, far) then return true end
  end
  return false
end

-- The choices of what is aimed at: { { text, icon, run, t } }, in the order they were added.
function Find(t, eye, look)
  local me, ids, found, usual = GetEntityCoords(PlayerPedId()), {}, {}, 0   -- usual: all but the lines of a function, which scroll
  for id in pairs(all) do ids[#ids + 1] = id end
  table.sort(ids)
  local far = t.coords and #(t.coords - eye) + 0.5 or math.huge
  for _, id in ipairs(ids) do
    local a = all[id]
    local w, on = a and a.what, nil
    if not w then   -- removed by a condition just called
    elseif w.type == 'here' then on = { type = 'here', coords = me, aimed = t.type, look = t.coords }
    elseif w.at then on = seen(w, eye, look, far) and { type = 'place', coords = w.at, aimed = t.type }
    -- An object of the street can have no number here: its model and its place are enough.
    elseif t.coords and ((t.entity or 0) ~= 0 or (t.model or 0) ~= 0) and (w.type == 'any' or w.type == t.type or w.models and w.models[t.model] or w.entities and w.entities[t.entity]) then on = t end
    if on then
      local d = {}
      for k, v in pairs(on) do d[k] = v end
      d.distance = #(me - d.coords)
      local close = not a.live or d.distance <= a.distance + (w.at and w.radius or 0.0)
      for _, c in ipairs(a.live and close and live(a, d) or a.choices) do
        local reach = c.distance + (w.at and w.radius or 0.0)
        if (c.keep or usual < Config.Lines) and d.distance <= reach and holds(c, d, a) then
          found[#found + 1] = { text = c.text, icon = c.icon, choice = c, t = d, from = id }
          if not c.live then usual = usual + 1 end
        end
      end
    end
  end
  for i = #found, 1, -1 do
    if usual > Config.Lines and not found[i].choice.keep then
      table.remove(found, i)
      usual = usual - 1
    end
  end
  return found
end

function Choose(f)
  local c, t = f.choice, f.t
  if t.type == 'vehicle' and SixM.GetVehicleNetworkId then t.network = SixM.GetVehicleNetworkId(t.entity) end
  if c.action then
    CreateThread(function() c.action(t) end)
  elseif c.event then TriggerEvent(c.event, t)
  else   -- an entity has another number on each PC: the server gets the network one, or the number of the player
    TriggerServerEvent(c.serverEvent, { type = t.type, model = t.model, player = t.player, network = t.network, coords = { x = t.coords.x, y = t.coords.y, z = t.coords.z } })
  end
end
