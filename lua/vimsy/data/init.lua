-- All the content, indexed. Zones are plain data files: the course in data/zones, and modules
-- (docs/modules.md), each a folder with zones/*.lua, shipped in modules/ or installed in ~/.vimsy/modules.
local U = require('vimsy.util')
local fn = vim.fn
local M = { room = {}, challenge = {}, gem = {}, zone = {}, zones = {}, pet = {}, badge = {}, keys = {}, broken = {} }

M.cast = require('vimsy.data.cast')
M.keylist = require('vimsy.data.keys')
M.pets = require('vimsy.data.pets')
M.badges = require('vimsy.data.badges')
for _, k in ipairs(M.keylist) do M.keys[k[1]] = k end
for _, p in ipairs(M.pets) do
  M.pet[p.id] = p
  M.cast[p.id] = M.cast[p.id] or { name = p.name, art = p.art, hl = 'VimsyPink' }
end

-- VIMSY_ZONES: another folder of zones, for the tests.
local core = {}
for _, path in ipairs(fn.glob((vim.env.VIMSY_ZONES or (U.root .. '/lua/vimsy/data/zones')) .. '/*.lua', true, true)) do
  core[#core + 1] = dofile(path)
end

local TYPES = { quiz = true, trial = true, edit = true, code = true, shell = true }

-- What a module's zone must get right for the game to hold it at all. The rest is for `vimsy check`.
local function shape(z)
  if type(z) ~= 'table' then return 'the file does not return a table' end
  if type(z.id) ~= 'string' or not z.id:match('^%l[%l%d]*$') then return 'id must be lowercase letters and digits' end
  if type(z.name) ~= 'string' then return 'no name' end
  z.challenges, z.gems = z.challenges or {}, z.gems or {}
  local function list(k, each)
    if type(z[k]) ~= 'table' then return k .. ' is not a list' end
    for i, x in ipairs(z[k]) do
      if type(x) ~= 'table' or type(x.id) ~= 'string' or x.id:sub(1, #z.id + 1) ~= z.id .. '.' then
        return ('%s %d: its id must start with %s.'):format(k, i, z.id)
      end
      local e = each and each(x)
      if e then return x.id .. ': ' .. e end
    end
  end
  local e = list('challenges', function(c) return not TYPES[c.type] and 'unknown type ' .. tostring(c.type) or nil end) or list('gems')
  if e then return e end
  if z.rooms then
    local start
    e = list('rooms', function(r)
      start = start or r.id == z.start
      if type(r.map) ~= 'table' or #r.map == 0 then return 'no map' end
      for _, l in ipairs(r.map) do
        if type(l) ~= 'string' then return 'a map row that is not text' end
      end
      if r.things ~= nil and type(r.things) ~= 'table' then return 'things is not a table' end
      for k, t in pairs(r.things or {}) do
        if type(t) ~= 'table' or (t.g ~= nil and type(t.g) ~= 'string') or (t.off ~= nil and type(t.off) ~= 'table') then
          return 'thing ' .. tostring(k) .. ' is not as docs/zones.md has it'
        end
      end
    end)
    if e then return e end
    if not start then return 'start is not one of its rooms' end
  end
  for i, g in ipairs(type(z.goals) == 'table' and z.goals or {}) do
    if type(g) ~= 'table' or type(g[2]) ~= 'string' then return ('goal %d is not { condition, text }'):format(i) end
  end
  if z.goals ~= nil and type(z.goals) ~= 'table' then return 'goals is not a list' end
  if z.needs ~= nil and (type(z.needs) ~= 'table' or type(z.needs[2]) ~= 'string') then return 'needs is not { condition, text }' end
end

-- A zone with no rooms of its own gets a hall: a desk for each challenge, opened one after the other
-- (`any = true`: all open at once).
local function hall(z)
  local per, id = 12, z.id .. '.hall'
  local things = { ['<'] = { exit = 'back', g = '←' }, ['¶'] = { sign = z.about or ('Welcome to ' .. z.name .. '.') } }
  local wide = 8 + 4 * math.max(4, math.min(per, #z.challenges))
  local sea = string.rep('~', wide + 4)
  local map, row = { sea, '~~' .. string.rep('.', wide) .. '~~' }, nil
  z.goals = z.goals or {}
  local own = #z.goals > 0
  for i, c in ipairs(z.challenges) do
    if i % per == 1 then
      if row then vim.list_extend(map, { row .. string.rep('.', wide - fn.strchars(row) + 2) .. '~~', '~~' .. string.rep('.', wide) .. '~~' }) end
      row = i == 1 and '<=.@.¶..' or '~~......'
    end
    local mark = fn.nr2char(0x100 + i)
    local before = z.challenges[i - 1]
    things[mark] = { spot = c.id, when = not z.any and before and before.id or nil, off = { g = '·', hl = 'VimsyFaint' } }
    row = row .. '..' .. mark .. '.'
    if not own then z.goals[#z.goals + 1] = { c.id, fn.strcharpart('Next: ' .. (c.name or c.id), 0, 50) } end
  end
  row = row or '<=.@.¶..'
  vim.list_extend(map, { row .. string.rep('.', wide - fn.strchars(row) + 2) .. '~~', '~~' .. string.rep('.', wide) .. '~~', sea })
  z.start, z.after = id, z.after or 'Island cleared!'
  z.rooms = { { id = id, name = z.name, map = map, things = things, intro = z.intro and { say = z.intro } or nil } }
end

-- Every module folder: the game's own, then the player's. VIMSY_CHECK: that one alone (`vimsy check`).
local function modules()
  if vim.env.VIMSY_CHECK then return { vim.env.VIMSY_CHECK } end
  local dirs = {}
  for _, base in ipairs({ vim.env.VIMSY_MODULES or (U.root .. '/modules'), U.home .. '/modules' }) do
    local found = fn.glob(base .. '/*/zones', true, true)
    table.sort(found)
    for _, d in ipairs(found) do dirs[#dirs + 1] = fn.fnamemodify(d, ':h') end
  end
  return dirs
end

local function add(z)
  M.zones[#M.zones + 1] = z
  M.zone[z.id] = z
  for _, r in ipairs(z.rooms) do
    r.zone = z.id
    M.room[r.id] = r
  end
  for _, c in ipairs(z.challenges) do
    c.zone = z.id
    M.challenge[c.id] = c
  end
  for _, g in ipairs(z.gems or {}) do
    g.zone = z.id
    M.gem[g.id] = g
  end
  local id = z.id
  M.badges[#M.badges + 1] = { id = 'zone:' .. id, zone = id, auto = true, name = z.badge or z.name, desc = 'Finished everything in ' .. z.name .. '.',
    test = function(S)
      local zone = M.zone[id]
      for _, c in ipairs(zone and zone.challenges or {}) do
        if not S.done[c.id] then return false end
      end
      return zone ~= nil and #zone.challenges > 0
    end }
end

-- Run again after a mission in the terminal: a module may have been installed, changed or removed there.
local lent = {}
function M.load()
  for _, t in ipairs({ M.room, M.challenge, M.gem, M.zone, M.zones, M.badge, M.broken }) do
    for k in pairs(t) do t[k] = nil end
  end
  for i = #M.badges, 1, -1 do
    if M.badges[i].auto then table.remove(M.badges, i) end
  end
  for id in pairs(lent) do M.cast[id] = nil end
  lent = {}
  for _, z in ipairs(core) do
    add(z)
    for id, c in pairs(z.cast or {}) do M.cast[id] = c end
  end
  table.sort(M.zones, function(a, b) return a.n < b.n end)
  local n = 100
  for _, dir in ipairs(modules()) do
    local name = fn.fnamemodify(dir, ':t')
    local found = {}
    for _, path in ipairs(fn.glob(dir .. '/zones/*.lua', true, true)) do
      local ok, z = pcall(dofile, path)
      local e = not ok and tostring(z):gsub('^.-:(%d+): ', 'line %1: ') or shape(z)
      if not e and M.zone[z.id] then e = 'there is a zone called ' .. z.id .. ' already' end
      if e then
        M.broken[#M.broken + 1] = { module = name, file = fn.fnamemodify(path, ':t'), err = e }
      else
        found[#found + 1] = z
      end
    end
    -- A module orders its own zones with `n`.
    table.sort(found, function(a, b) return (tonumber(a.n) or 0) < (tonumber(b.n) or 0) end)
    for _, z in ipairs(found) do
      if M.zone[z.id] then
        M.broken[#M.broken + 1] = { module = name, file = z.id, err = 'there is a zone called ' .. z.id .. ' already' }
      else
        n = n + 1
        z.n, z.addon, z.dir, z.optional = n, name, dir, nil
        if not z.rooms then hall(z) end
        add(z)
        for id, c in pairs(type(z.cast) == 'table' and z.cast or {}) do
          if type(c) == 'table' and id:sub(1, #z.id + 1) == z.id .. '_' and not M.cast[id] then M.cast[id], lent[id] = c, true end
        end
      end
    end
  end
  -- Islands come in the order the course opens them.
  local function at(z)
    if not z.addon then return z.n end
    local c = M.challenge[type(z.needs) == 'table' and z.needs[1] or '']
    return (c and M.zone[c.zone].n or 0) * 1000 + z.n
  end
  table.sort(M.zones, function(a, b) return at(a) < at(b) end)
  for _, b in ipairs(M.badges) do M.badge[b.id] = b end
end
M.load()

return M
