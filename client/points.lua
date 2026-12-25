-- A small dot on each fixed place where the aiming key offers something: a place, an object of the street, a weapon on
-- the ground. Never on a player, a passer-by, an animal or a vehicle. Here: which places. ZexM draws them, stuck to
-- their place when the camera turns, and hides them behind a wall. Close enough to use it, the dot opens: the aiming key and
-- the first choice. ZexM opens one at a time, the closest. Without SixM.SetPoints: no dot, and nothing runs.
local SetPoints = SixM.SetPoints
local MODE = Config.Points or 'always'                     -- an older config.lua does not have these three
local DISTANCE = tonumber(Config.PointDistance) or 6.0
local MOST = tonumber(Config.PointsMost) or 8
local QUIET, STRONG = { size = 8, alpha = 255 }, { size = 13, alpha = 255 }   -- pixels, out of 255: at rest, and aimed at
local EVERY = 250        -- milliseconds between two choices of the dots
local AROUND = 1000      -- milliseconds between two looks at what is around, up to MARGIN metres farther than the dots
local MARGIN = 10.0
local SAME = 0.6         -- metres: closer than that, one place
local STILL = 0.05       -- metres: an object that moved more since the last look is carried or rolls, it has no dot
local OBJECT = 3         -- GetEntityType

local groups, looked = {}, -AROUND   -- one for each place close enough: the first one added has the dot, the others are with it
local objects, searched = {}, -AROUND
local before = {}                    -- where each object was at the last search
local sent = ''
local looking = false                -- the key is held: aim.lua asks for the dots
local told = false

-- With 6m_points_fixes 0, the server has no dots: ZexM draws none, and nothing is searched for them.
local function on() return GetConvarInt('6m_points_fixes', 0) ~= 0 end

-- The middle of an object, or the point the script asked for, from the object. And how far a wall must be before it to
-- hide it: the object itself does not.
local function middle(o, point)
  local low, high = GetModelDimensions(o.hash)
  local p, size = type(point) ~= 'boolean' and point or (low + high) / 2, high - low
  local a = math.rad(o.heading or 0.0)
  return vector3(o.coords.x + p.x * math.cos(a) - p.y * math.sin(a), o.coords.y + p.x * math.sin(a) + p.y * math.cos(a), o.coords.z + p.z),
    math.min(3.0, math.max(0.4, size.x / 2 + 0.2, size.y / 2 + 0.2, size.z / 2 + 0.2))
end

-- Once a second, and only when a script gave a model or an entity.
local function search(me, now)
  if now - searched < AROUND then return end
  searched = now
  local list, seen, models, asked = {}, {}, {}, {}
  local function add(id, a, o)
    local key = ('%s %.0f'):format(o.hash, (o.entity or 0) ~= 0 and o.entity or 0)
    seen[#seen + 1] = { key = key, at = o.coords }
    local still = false
    for _, b in ipairs(before) do still = still or b.key == key and #(b.at - o.coords) < STILL end
    if not still or o.attached then return end
    local at, radius = middle(o, a.what.point)
    list[#list + 1] = { id = id, a = a, at = at, radius = radius, base = o.coords, entity = o.entity, model = o.hash, type = 'object' }
  end
  for id, a in Targets() do
    if a.what.point == false then   -- the script does not want one
    elseif a.what.models then
      models[#models + 1] = { id, a }
      for model in pairs(a.what.models) do asked[#asked + 1] = model end
    elseif a.what.entities then
      for e in pairs(a.what.entities) do
        if DoesEntityExist(e) and GetEntityType(e) == OBJECT then
          local c = GetEntityCoords(e)
          if #(c - me) < DISTANCE + MARGIN then
            add(id, a, { entity = e, hash = GetEntityModel(e), coords = c, heading = GetEntityHeading(e), attached = IsEntityAttached(e) })
          end
        end
      end
    end
  end
  for _, o in ipairs(#models > 0 and SixM.GetNearbyObjects and SixM.GetNearbyObjects(DISTANCE + MARGIN, asked) or {}) do
    if not o.coords then break end   -- an older ZexM does not say where they are
    for _, m in ipairs(models) do if m[2].what.models[o.hash] then add(m[1], m[2], o) end end
  end
  objects, before = list, seen
end

-- What could have a dot, by place. The same groups wherever the player is.
local function look(me, now)
  if now - looked < AROUND then return end
  looked = now
  search(me, now)
  local list = {}
  for _, o in ipairs(objects) do if TargetOf(o.id) == o.a then list[#list + 1] = o end end
  for id, a in Targets() do
    local w = a.what
    local at = w.point ~= false and (w.at or w.type == 'here') and (type(w.point) ~= 'boolean' and w.point or w.at)
    if at and #(at - me) < DISTANCE + MARGIN then
      list[#list + 1] = { id = id, a = a, at = at, radius = 0.4, base = w.at or at, type = w.at and 'place' or 'here' }
    end
  end
  table.sort(list, function(p, q)
    if p.id ~= q.id then return p.id < q.id end
    return p.at.x < q.at.x or p.at.x == q.at.x and p.at.y < q.at.y
  end)
  groups = {}
  for _, p in ipairs(list) do
    local mine
    for _, g in ipairs(groups) do if not mine and #(g.at - p.at) < SAME then mine = g end end
    if mine then mine[#mine + 1] = p else groups[#groups + 1] = { p, at = p.at, radius = p.radius } end
  end
end

local function offers(g)
  local any = false
  g.label = nil
  for _, p in ipairs(g) do
    local yes, label = Offers(p.a, { type = p.type, coords = p.base, distance = g.far, entity = p.entity, model = p.model, aimed = p.type ~= 'object' and 'none' or nil })
    any = any or yes
    if label then g.label = label break end
  end
  return any
end

-- The places aimed at. Of two objects side by side, only the one under the dot of the screen.
local function strongOf(list, found)
  local strong = {}
  for _, f in ipairs(found) do
    local best, far = nil, 2.5
    for _, g in ipairs(list) do
      for _, p in ipairs(g) do
        if p.id == f.from then
          local known = (p.entity or 0) ~= 0 and (f.t.entity or 0) ~= 0
          local d = known and (p.entity == f.t.entity and -1.0 or math.huge) or #(f.t.coords - p.base)
          if d < far then best, far = g, d end
        end
      end
    end
    if best then strong[best] = true end
  end
  return strong
end

-- The aiming key as the player chose it. The name must stay short: it is written in a round.
local function aimKey() return SixM.GetKeyMapping and SixM.GetKeyMapping('+zex_target') or 'ALT' end

local function show(list, found)
  local out, words, strong, key = {}, {}, strongOf(list, found), aimKey()
  for i, g in ipairs(list) do
    local style = strong[g] and STRONG or QUIET
    local label = not strong[g] and g.label or nil   -- aimed at: the page already shows the key and the list
    out[i] = { coords = g.at, size = style.size, alpha = style.alpha, radius = g.radius, key = label and key, label = label }
    words[i] = ('%.2f %.2f %.2f %d %s %s'):format(g.at.x, g.at.y, g.at.z, style.size, label and key or '', label or '')
  end
  table.sort(words)
  local said = table.concat(words, '|')
  if said == sent then return end
  sent = said
  SetPoints(out, { distance = DISTANCE + 2.0 })   -- the last two metres: ZexM makes them fade
end

local function choose(found)
  local ped = PlayerPedId()
  if not Possible() or IsPedInAnyVehicle(ped, false) then return show({}, found) end
  local me = GetEntityCoords(ped)
  look(me, GetGameTimer())
  local near, list = {}, {}
  for _, g in ipairs(groups) do
    g.far = #(g.at - me)
    if g.far <= DISTANCE then near[#near + 1] = g end
  end
  table.sort(near, function(a, b) return a.far < b.far end)
  for _, g in ipairs(near) do
    if #list >= MOST then break end
    if offers(g) then list[#list + 1] = g end
  end
  show(list, found)
end

-- A mistake here never stops the aiming key, nor the next dots.
local function points(found)
  local ok, err = pcall(choose, found)
  if ok then return end
  if not told then
    told = true
    print(('^1zex_target, the dots: %s^7'):format(tostring(err)))
  end
  pcall(show, {}, {})
end

-- From aim.lua, while the key is held, then once with nothing.
function PointsAimed(found)
  if not SetPoints or MODE == 'never' then return end
  looking = found ~= nil
  if not on() then return end
  if not found and MODE == 'aim' then return pcall(show, {}, {}) end
  points(found or {})
end

-- Something has just been added or taken away: seen at the next choice, not a second later.
function PointsAgain() looked = -AROUND end

if SetPoints and MODE == 'always' then
  CreateThread(function()
    while true do
      local seen = on()
      if seen and not looking then points({}) end
      Wait(seen and HasChoices() and EVERY or AROUND)
    end
  end)
end
