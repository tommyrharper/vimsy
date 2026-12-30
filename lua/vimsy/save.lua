-- The player's progress, and every way it grows. It lives in the journal, a folder she learns to keep
-- with git: progress.json and logbook.md. What only this computer needs is kept beside it, in state.json.
local U = require('vimsy.util')
local M = { dir = U.home .. '/journal' }
local FILE, STATE, BAK = M.dir .. '/progress.json', U.home .. '/state.json', U.home .. '/progress.bak'
-- Never in the journal: it would change between two commits with nothing won.
local VOLATILE = { room = true, pos = true, pet = true, stats = true, streak = true, drill = true, sent = true, box = true, saved = true, back = true }

M.TITLES = { 'Hatchling', 'Pebble Hopper', 'Key Finder', 'Word Skipper', 'Line Dancer', 'Shell Whisperer',
  'Loop Tamer', 'Bug Catcher', 'Pipe Dreamer', 'Function Smith', 'Packet Pilot', 'Branch Climber',
  'Algo Ranger', 'App Maker', 'Vim Wizard' }
local XP = { quiz = 15, trial = 20, edit = 20, code = 30, shell = 25, ssh = 40, task = 30 }

local function fresh()
  local d = vim.empty_dict
  return { v = 1, hero = '@', created = os.time(), keys = d(), done = d(), flags = d(), gems = d(), pets = d(),
    badges = d(), sent = d(), xp = 0, shards = 0, streak = { last = '', n = 0, best = 0 },
    stats = { keys = 0, hints = 0, secs = 0, runs = 0, bonks = 0 } }
end

-- The same progress is always the same text, or git would see changes where there are none.
-- One entry a line two levels deep, so a diff reads well.
local function enc(v, pad)
  if type(v) ~= 'table' then return vim.json.encode(v) end
  local out, open, close = {}, '{', '}'
  if #v > 0 and vim.islist(v) then
    open, close = '[', ']'
    for i, x in ipairs(v) do out[i] = enc(x) end
  else
    local keys = vim.tbl_keys(v)
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i, k in ipairs(keys) do out[i] = vim.json.encode(tostring(k)) .. ': ' .. enc(v[k], pad == '' and '  ' or nil) end
  end
  if not pad or #out == 0 then return open .. table.concat(out, ', ') .. close end
  return open .. '\n' .. pad .. '  ' .. table.concat(out, ',\n' .. pad .. '  ') .. '\n' .. pad .. close
end

local function parse(text)
  local ok, t = pcall(vim.json.decode, text or '', { luanil = { object = true, array = true } })
  return ok and type(t) == 'table' and t.name and type(t.done) == 'table' and t or nil
end

-- A progress file lost or broken (a slip in a mission, a merge gone wrong) falls back on the last commit
-- or the copy made at the last start, whichever got further.
function M.load()
  local s = fresh()
  local text = U.read(FILE)
  local p = parse(text)
  if p then
    M.text = text
    if text ~= U.read(BAK) then U.write(BAK, text) end
  else
    M.text = nil
    local head = vim.fn.isdirectory(M.dir .. '/.git') == 1 and vim.fn.executable('git') == 1
      and vim.system({ 'git', '-C', M.dir, 'show', 'HEAD:progress.json' }, { text = true }):wait().stdout
    local bak = parse(U.read(BAK))
    p = parse(head)
    if bak and (not p or (bak.xp or 0) > (p.xp or 0)) then p = bak end
    p = p or U.json_read(U.home .. '/save.json')
  end
  for k, v in pairs(p or {}) do s[k] = v end
  for k, v in pairs(U.json_read(STATE) or {}) do s[k] = v end
  M.S = s
  return s
end

function M.save()
  local S = M.S
  if not S or not S.name then return end
  S.saved = os.time()
  local keep, rest = {}, {}
  for k, v in pairs(S) do (VOLATILE[k] and rest or keep)[k] = v end
  U.json_write(STATE, rest)
  local text = enc(keep, '') .. '\n'
  if text ~= M.text then
    U.write(FILE, text)
    M.text = text
  end
end

-- After a mission in the journal: what git or her own hand made of the file is the truth now.
function M.reload()
  local text = U.read(FILE)
  if text == M.text then return end
  local p = parse(text)
  M.text = nil
  if not p then return end
  -- In place: the table is held all over the game.
  local S = M.S
  for k in pairs(S) do
    if not VOLATILE[k] then S[k] = nil end
  end
  for _, from in ipairs({ fresh(), p }) do
    for k, v in pairs(from) do
      if not VOLATILE[k] then S[k] = v end
    end
  end
  M.text = text
  return true
end

-- One line in the logbook, under the day it happened.
function M.note(line)
  local S = M.S
  if not S.name then return end
  local file = M.dir .. '/logbook.md'
  local old = U.read(file) or ('# The journal of %s\n'):format(S.name)
  local day = '## ' .. vim.trim(os.date('%A %e %B %Y'):gsub('%s+', ' '))
  if not old:find('\n' .. day .. '\n', 1, true) then old = old .. '\n' .. day .. '\n\n' end
  U.write(file, old .. '- ' .. line .. '\n')
end

function M.level(xp)
  local l = 1
  while xp >= 30 * l * (l + 1) do l = l + 1 end
  return l
end

function M.span(l) return 30 * (l - 1) * l, 30 * l * (l + 1) end

function M.title(l) return M.TITLES[math.min(l, #M.TITLES)] end

-- An optional zone (the Lighthouse needs a server that has one) counts once its flag, named after it, is set.
-- A pet or badge tied to a zone that is not in this copy of the game stays out of sight.
function M.open(id)
  if not id then return true end
  local z = require('vimsy.data').zone[id]
  return z ~= nil and (not z.optional or M.S.flags[id] == true)
end

function M.stars()
  local n = 0
  for _, d in pairs(M.S.done) do n = n + (d.stars or 0) end
  return n
end

-- Counts a day of play once; a missed day starts the streak again.
function M.touch_streak()
  local st, today = M.S.streak, U.today()
  if st.last == today then return false end
  st.n = st.last == U.today(os.time() - 86400) and st.n + 1 or 1
  st.best = math.max(st.best or 0, st.n)
  st.last = today
  return true
end

-- r: xp, gems, keys, pet, badge, flag. Returns what was new, as {kind, value}.
function M.give(r)
  local S, news = M.S, {}
  local before = M.level(S.xp)
  if r.xp and r.xp > 0 then
    S.xp = S.xp + r.xp
    news[#news + 1] = { 'xp', r.xp }
  end
  for _, k in ipairs(r.keys or {}) do
    if not S.keys[k] then
      S.keys[k] = true
      news[#news + 1] = { 'key', k }
    end
  end
  for _, g in ipairs(r.gems or {}) do
    if not S.gems[g] then
      S.gems[g] = os.time()
      news[#news + 1] = { 'gem', g }
    end
  end
  local D = require('vimsy.data')
  local function pet(id)
    S.pets[id] = os.time()
    news[#news + 1] = { 'pet', id }
    M.note('New friend: ' .. D.pet[id].name)
  end
  if r.pet and not S.pets[r.pet] then
    pet(r.pet)
    S.pet = r.pet
  end
  if r.flag then S.flags[r.flag] = true end
  local function badge(id)
    if not S.badges[id] then
      S.badges[id] = os.time()
      news[#news + 1] = { 'badge', id }
      M.note('Badge: ' .. D.badge[id].name)
    end
  end
  if r.badge then badge(r.badge) end
  for _, b in ipairs(D.badges) do
    if b.test and not S.badges[b.id] and b.test(S, M) then badge(b.id) end
  end
  for _, p in ipairs(D.pets) do
    if p.test and not S.pets[p.id] and p.test(S, M) then pet(p.id) end
  end
  -- Islands that can be sailed to from now on, told once and all together.
  local isles = {}
  for _, z in ipairs(D.zones) do
    local flag = 'isle:' .. z.id
    if z.addon and z.needs and not S.flags[flag] and require('vimsy.world').ok(z.needs[1]) then
      S.flags[flag] = true
      if not S.flags['seen:' .. z.start] then isles[#isles + 1] = z.name end
    end
  end
  if isles[1] then news[#news + 1] = { 'isles', isles } end
  local l = M.level(S.xp)
  if l > before then
    news[#news + 1] = { 'level', l }
    M.note(('Level %d: %s'):format(l, M.title(l)))
  end
  M.save()
  return news
end

-- res: stars, keys, hints. The first clear pays in full; a replay pays for new stars.
function M.complete(ch, res)
  local S, old = M.S, M.S.done[ch.id]
  local best = math.max(res.stars, old and old.stars or 0)
  S.done[ch.id] = { stars = best, keys = math.min(res.keys or 9999, old and old.keys or 9999),
    t = old and old.t or os.time(), n = (old and old.n or 0) + 1, hints = res.hints }
  local r = { xp = (best - (old and old.stars or 0)) * 5 }
  if not old then
    M.note(('Solved: %s %s'):format(ch.name or ch.id, ('★'):rep(best)))
    r.xp = r.xp + (ch.xp or XP[ch.type] or 20)
    for k, v in pairs(ch.reward or {}) do r[k] = v end
    r.gems = ch.gems or r.gems
    r.keys = ch.teach or r.keys
  end
  return M.give(r), not old
end

return M
