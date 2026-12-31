-- The map: a real buffer whose text is the world, walked with real Vim motions.
local api, fn = vim.api, vim.fn
local U, ui, Sv = require('vimsy.util'), require('vimsy.ui'), require('vimsy.save')
local D, J = require('vimsy.data'), require('vimsy.journal')
-- who: the hero and the pet, in a namespace of their own so their ids never meet the map's marks.
local W = { ns = api.nvim_create_namespace('vimsy_world'), who = api.nvim_create_namespace('vimsy_who'), cells = {}, off = {}, region = {}, used = 0, tries = 0, taken = {} }

local LEGEND = {
  [' '] = { ' ', 'floor' },
  ['@'] = { ' ', 'floor', spawn = true },
  ['#'] = { '█', 'wall', 'VimsyWall' },
  ['%'] = { '♣', 'wall', 'VimsyTree' },
  ['^'] = { '▲', 'wall', 'VimsyRock' },
  ['~'] = { ' ', 'water', 'VimsyWater' },
  [';'] = { ' ', 'water', 'VimsyPit' },
  ['"'] = { ' ', 'water', 'VimsyBog' },
  ['_'] = { ' ', 'floor', 'VimsyStone' },
  [','] = { ' ', 'floor', 'VimsyGrass' },
  ['.'] = { ' ', 'floor', 'VimsySand' },
  ['='] = { '═', 'floor', 'VimsyPlank' },
  ['!'] = { '║', 'floor', 'VimsyPlank' },
  ['+'] = { '╬', 'floor', 'VimsyPlank' },
  ['*'] = { '◆', 'shard', 'VimsyShard' },
  ['&'] = { '★', 'goal', 'VimsyGoal' },
}
local WALK = { floor = true, text = true, shard = true, exit = true, rune = true, goal = true, trigger = true }
local OPEN = { water = true }
local GROUND = { VimsySand = true, VimsyGrass = true, VimsyPlank = true, VimsyStone = true }
-- What cannot be walked but can be jumped: the words beside it, what a bump says, what a bad jump says.
local GAP = {
  VimsyWater = { 'VimsyPad', 'Splash! Too deep to walk.', '`%s` would land you in the water!' },
  VimsyPit = { 'VimsyStep', 'Whoa! A long way down.', '`%s` would drop you into the pit!' },
  VimsyBog = { 'VimsyLog', 'Squelch! Too boggy to walk.', '`%s` would land you in the bog!' },
}
local function gap(cell) return cell and cell.kind == 'water' and (GAP[cell.hl] or GAP.VimsyWater) end
local DIR = { h = { 0, -1 }, j = { 1, 0 }, k = { -1, 0 }, l = { 0, 1 } }
local JUMPS = { 'w', 'b', 'e', 'W', 'B', 'E', 'ge', '0', '^', '$', 'g_', 'gg', 'G', '{', '}', 'H', 'M', 'L', '%',
  'n', 'N', '*', '#', ';', ',' }
local MOVES = { h = 'walk', j = 'walk', k = 'walk', l = 'walk', f = 'find', F = 'find', t = 'find', T = 'find',
  ['/'] = 'search', ['?'] = 'search' }
for _, k in ipairs(JUMPS) do MOVES[k] = 'jump' end
W.MOVES, W.WALK, W.DIR = MOVES, WALK, DIR

-- cond: a challenge id or flag name, or {done=, flag=, key=, stars=, saved=, pushed=, no=cond}.
function W.ok(cond)
  local S = Sv.S
  if cond == nil or cond == true then return true end
  if cond == false then return false end
  if type(cond) == 'string' then return S.done[cond] ~= nil or S.flags[cond] == true end
  if type(cond) ~= 'table' then return false end
  local function all(v, t)
    for _, x in ipairs(type(v) == 'table' and v or { v }) do
      if not t[x] then return false end
    end
    return true
  end
  if cond.done and not all(cond.done, S.done) then return false end
  if cond.flag and not all(cond.flag, S.flags) then return false end
  if cond.key and not all(cond.key, S.keys) then return false end
  if cond.stars and Sv.stars() < cond.stars then return false end
  if cond.saved and not J.saved() then return false end
  if cond.pushed and not all(cond.pushed, J.far) then return false end
  if cond.no ~= nil and W.ok(cond.no) then return false end
  return true
end

local function took(id)
  if W.trial then return W.taken[id] end
  return Sv.S.flags[id]
end

local function thing(room, t, r, c)
  local id = room.id .. ':' .. r .. ':' .. c
  if t.when ~= nil and not W.ok(t.when) then return t.off and thing(room, t.off, r, c) or { ch = ' ', kind = 'floor' } end
  if t.npc then
    local who = D.cast[t.npc] or {}
    return { ch = t.g or who.glyph or (who.name or t.npc):sub(1, 1):upper(), kind = 'npc', hl = t.hl or 'VimsyNpc', t = t }
  elseif t.sign then
    return { ch = t.g or '¶', kind = 'sign', hl = 'VimsySign', t = t }
  elseif t.exit then
    return { ch = t.g or '→', kind = 'exit', hl = 'VimsyExit', t = t }
  elseif t.gate ~= nil then
    if W.ok(t.gate) then return { ch = ' ', kind = 'floor' } end
    return { ch = t.g or '▒', kind = 'gate', hl = 'VimsyGate', t = t }
  elseif t.spot then
    local done = Sv.S.done[t.spot]
    return { ch = done and '✓' or t.g or '?', kind = 'spot', hl = done and 'VimsySpotDone' or 'VimsySpot', t = t }
  elseif t.rune then
    if took(id) then return { ch = ' ', kind = 'floor' } end
    local keys = type(t.rune) == 'table' and t.rune or { t.rune }
    return { ch = t.g or keys[1], kind = 'rune', hl = 'VimsyRune', t = t, id = id, keys = keys }
  elseif t.chest then
    local open = took(id)
    return { ch = open and '□' or '■', kind = 'chest', hl = open and 'VimsyFaint' or 'VimsyChest', t = t, id = id, open = open }
  elseif t.goal then
    return { ch = t.g or '★', kind = 'goal', hl = 'VimsyGoal', t = t }
  elseif t.trigger then
    return { ch = ' ', kind = took(id) and 'floor' or 'trigger', t = t, id = id }
  end
  return { ch = t.g or ' ', kind = t.kind or 'floor', hl = t.hl, t = t, spawn = t.spawn }
end

-- Adds every cell one can walk to from the cells in `list`, a row and a column each. wet: over water too.
-- Returns the list and the same cells by row * 1000 + column.
local function flood(list, wet)
  local got, i = {}, 1
  for _, p in ipairs(list) do got[p[1] * 1000 + p[2]] = true end
  while list[i] do
    for _, d in pairs(DIR) do
      local r, c = list[i][1] + d[1], list[i][2] + d[2]
      local cell = W.cells[r] and W.cells[r][c]
      if cell and not got[r * 1000 + c] and (WALK[cell.kind] or (wet and OPEN[cell.kind])) then
        got[r * 1000 + c] = true
        list[#list + 1] = { r, c }
      end
    end
    i = i + 1
  end
  return list, got
end

-- Everything on the map is worked out again from the room and the save.
local function build()
  local room = W.room
  W.cells, W.spawn = {}, nil
  for r, line in ipairs(room.map) do
    local row = {}
    for c, ch in ipairs(U.chars(line)) do
      local t, l = room.things and room.things[ch], LEGEND[ch]
      local cell
      if t then
        cell = thing(room, t, r, c)
      elseif l then
        cell = { ch = l[1], kind = l[2], hl = l[3], spawn = l.spawn }
        if l[2] == 'shard' then
          cell.id = room.id .. ':' .. r .. ':' .. c
          if took(cell.id) then cell = { ch = ' ', kind = 'floor' } end
        end
      else
        cell = { ch = ch, kind = 'text' }
      end
      if cell.spawn and not W.spawn then W.spawn = { r, c } end
      cell.placed = t ~= nil or (l ~= nil and (l.spawn or l[2] == 'shard' or l[2] == 'goal'))
      row[c] = cell
    end
    W.cells[r] = row
  end
  -- Whatever was put on sand, grass or planks keeps that ground under it.
  for _ = 1, 3 do
    for r, row in ipairs(W.cells) do
      for c, cell in ipairs(row) do
        if cell.placed and not cell.ground then
          -- Out over the water it stands on the pier, not on the sand it came from.
          local from, wet
          for _, d in ipairs({ { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
            local n = W.cells[r + d[1]] and W.cells[r + d[1]][c + d[2]]
            local g = n and (n.ground or (GROUND[n.hl] and n.hl))
            wet = wet or (n and n.kind == 'water')
            if g and not from then from = { g = g, n = n } end
          end
          if from and from.g ~= 'VimsyPlank' and wet then
            for _, d in ipairs({ { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }) do
              local n = W.cells[r + d[1]] and W.cells[r + d[1]][c + d[2]]
              if n and (n.ground or n.hl) == 'VimsyPlank' then from = { g = 'VimsyPlank', n = n } end
            end
          end
          if from then
            cell.ground = from.g
            if cell.ch == ' ' and not cell.hl and cell.kind == 'floor' then
              cell.ch, cell.hl = from.n.kind == 'floor' and from.n.ch or ' ', from.g
            end
          end
        end
      end
    end
  end
  -- Words beside water are lily pads (stones over a pit, logs in a bog); other words are labels on the ground.
  for _, row in ipairs(W.cells) do
    local c = 1
    while c <= #row do
      if row[c].kind == 'text' then
        local e = c
        while row[e + 1] and row[e + 1].kind == 'text' do e = e + 1 end
        local wet = gap(row[c - 1]) or gap(row[e + 1])
        for i = c, e do row[i].hl = wet and wet[1] or 'VimsyLabel' end
        c = e + 1
      else
        c = c + 1
      end
    end
  end
  W.rows, W.cols = #W.cells, #W.cells[1]
  -- Regions: a jump may cross water but never a wall or a locked gate.
  W.region = {}
  for r = 1, W.rows do W.region[r] = {} end
  local n = 0
  for r = 1, W.rows do
    for c = 1, W.cols do
      local k = W.cells[r][c].kind
      if not W.region[r][c] and (WALK[k] or OPEN[k]) then
        n = n + 1
        for _, p in ipairs(flood({ { r, c } }, true)) do W.region[p[1]][p[2]] = n end
      end
    end
  end
end

local function draw()
  local lines = {}
  for r, row in ipairs(W.cells) do
    local parts, off, b = {}, {}, 0
    for c, cell in ipairs(row) do
      off[c], parts[c] = b, cell.ch
      b = b + #cell.ch
    end
    W.off[r], lines[r] = off, table.concat(parts)
  end
  vim.bo[W.buf].modifiable = true
  api.nvim_buf_set_lines(W.buf, 0, -1, false, lines)
  vim.bo[W.buf].modifiable = false
  vim.bo[W.buf].modified = false
  api.nvim_buf_clear_namespace(W.buf, W.ns, 0, -1)
  for r, row in ipairs(W.cells) do
    local c = 1
    while c <= #row do
      local e = c
      while row[e + 1] and row[e + 1].hl == row[c].hl do e = e + 1 end
      if row[c].hl then
        api.nvim_buf_set_extmark(W.buf, W.ns, r - 1, W.off[r][c], { end_col = W.off[r][e] + #row[e].ch, hl_group = row[c].hl, priority = 100 })
      end
      c = e + 1
    end
    for i, cell in ipairs(row) do
      if cell.ground and cell.ground ~= cell.hl then
        api.nvim_buf_set_extmark(W.buf, W.ns, r - 1, W.off[r][i], { end_col = W.off[r][i] + #cell.ch, hl_group = cell.ground, priority = 90 })
      end
    end
  end
end

local function cell_at(r, byte)
  local off = W.off[r]
  for c = #off, 1, -1 do
    if off[c] <= byte then return c end
  end
  return 1
end

-- Puts the cursor and the hero (and the pet one step behind) where the save says.
function W.cursor()
  if not (W.f and api.nvim_win_is_valid(W.f.win)) then return end
  api.nvim_win_set_cursor(W.f.win, { W.r, W.off[W.r][W.c] })
  api.nvim_buf_set_extmark(W.buf, W.who, W.r - 1, W.off[W.r][W.c],
    { id = 1, virt_text = { { Sv.S.hero or '@', 'VimsyHero' } }, virt_text_pos = 'overlay', priority = 300 })
  local pet = Sv.S.pet and D.pet[Sv.S.pet]
  local p = W.prev
  if pet and p and not (p[1] == W.r and p[2] == W.c) and W.cells[p[1]] and W.cells[p[1]][p[2]] and WALK[W.cells[p[1]][p[2]].kind] then
    api.nvim_buf_set_extmark(W.buf, W.who, p[1] - 1, W.off[p[1]][p[2]],
      { id = 2, virt_text = { { pet.glyph, 'VimsyPet' } }, virt_text_pos = 'overlay', hl_mode = 'combine', priority = 290 })
  else
    pcall(api.nvim_buf_del_extmark, W.buf, W.who, 2)
  end
end

function W.refresh()
  build()
  draw()
  W.cursor()
  -- The map always fits its window: a bigger room before must not leave it scrolled.
  if W.f and api.nvim_win_is_valid(W.f.win) then api.nvim_win_call(W.f.win, function() fn.winrestview({ topline = 1, leftcol = 0 }) end) end
  if W.f then W.f.label(W.room.name) end
  W.status()
  require('vimsy').hud()
end

-- The shards still to be had, in reading order.
local function shards()
  local left = {}
  for _, row in ipairs(W.cells) do
    for _, c in ipairs(row) do
      if c.kind == 'shard' then left[#left + 1] = c end
    end
  end
  return left
end

-- The line under the map: what to do next, the way out for who is stuck, or how a trial is going.
function W.status()
  if not (W.bar and not W.bar.gone) then return end
  local segs
  if W.trial then
    segs = { { 'keys ', 'VimsyDim' }, { tostring(W.used), 'VimsyGold' }, { '  par ', 'VimsyDim' }, { tostring(W.trial.par or 0), 'VimsyGold' } }
    if W.trial.need then
      vim.list_extend(segs, { { '  ◆ ', 'VimsyCyan' }, { #shards() .. ' left', 'VimsyDim' } })
    end
  else
    segs = U.segs(U.rich(W.tries > 1 and W.out() or require('vimsy').goal() or 'Explore!', 200, 'VimsyText')[1])
    table.insert(segs, 1, { '▸ ', 'VimsyGold' })
  end
  ui.put(W.bar.buf, { ui.center(segs, ui.stage().w) })
  api.nvim_buf_set_extmark(W.bar.buf, ui.ns, 0, 0, { virt_text = { { 'Space menu ', 'VimsyDim' } }, virt_text_pos = 'right_align' })
end

-- The map sits in the middle of the stage, above the status line.
local function geom()
  local s = ui.stage()
  return { row = s.row + math.max(0, math.floor((s.h - 2 - W.rows - 2) / 2)),
    col = s.col + math.max(0, math.floor((s.w - W.cols - 2) / 2)), width = W.cols, height = W.rows }
end

local function top()
  local s = ui.stage()
  return geom().row + W.r >= s.row + s.h - 8
end

function W.say(pages, o)
  o = o or {}
  o.top = top()
  return ui.say(pages, o)
end

-- Runs what a talk, sign, chest or trigger gives, in this order: flag, say, idea, mentor, give, start, go.
function W.act(a, who, done)
  local function fin()
    W.refresh()
    if a.go then W.enter(a.go) end
    if done then done() end
  end
  local function start()
    if a.start then require('vimsy.play').start(a.start, fin) else fin() end
  end
  local function give()
    if a.give then require('vimsy').news(Sv.give(a.give), start, nil, a.say ~= nil) else start() end
  end
  local function mentor()
    if a.mentor then require('vimsy.net').app_mentor(give) else give() end
  end
  -- The app the player wants to build: asked here, shown as {{idea}} in what anyone says later.
  local function idea()
    if not a.idea then return mentor() end
    ui.ask('What will you build?', { max = 38, default = Sv.S.idea, note = 'A few words is plenty.', done = function(text)
      if text then
        Sv.S.idea, Sv.S.flags.idea = text, true
        Sv.save()
      end
      mentor()
    end })
  end
  if a.flag then Sv.S.flags[a.flag] = true end
  if a.say then W.say(a.say, { who = a.who or who, done = idea }) else idea() end
end

local function pick(list)
  if list.say or list.start or list.give then return list end
  for _, e in ipairs(list) do
    if W.ok(e.when) then return e end
  end
end

-- A key that led nowhere. From the second one on, a spot with no way back on foot says how to leave it.
local function nope(text, hl)
  W.tries = W.tries + 1
  ui.toast(W.tries > 1 and W.out() or text, hl)
end

local BONK = { 'Bonk! No way through.', 'Oof. Solid.', 'Still solid.', 'Bonk!' }
local function bump(cell)
  if not cell then return end
  local t, k = cell.t or {}, cell.kind
  if k == 'wall' and t.say then
    W.say(t.say, { who = t.who or 'sign' })
  elseif k == 'wall' then
    Sv.S.stats.bonks = (Sv.S.stats.bonks or 0) + 1
    nope(BONK[1 + Sv.S.stats.bonks % #BONK], 'VimsyDim')
  elseif k == 'water' then
    nope(gap(cell)[2], 'VimsyBlue')
  elseif k == 'npc' then
    local e = pick(t.talk or t)
    if e then W.act(e, t.npc) end
  elseif k == 'sign' then
    W.say(t.sign, { who = 'sign' })
  elseif k == 'spot' then
    local ch = D.challenge[t.spot]
    local function go() require('vimsy.play').start(t.spot, W.refresh) end
    if t.say and not Sv.S.done[t.spot] then W.say(t.say, { who = t.who or (ch and ch.who), done = go }) else go() end
  elseif k == 'gate' then
    W.say(t.say or 'Locked. Something nearby opens it.', { who = t.who or 'sign' })
  elseif k == 'chest' then
    if cell.open then return nope('Empty now.', 'VimsyDim') end
    Sv.S.flags[cell.id] = true
    W.act({ say = t.say, give = t.chest }, 'chest')
  end
end

-- Arriving somewhere. True when the walk should stop here.
local function arrive(cell)
  local S = Sv.S
  local k = cell.kind
  if k == 'shard' then
    if W.trial then
      if W.trial.need == 'order' and shards()[1].id ~= cell.id then
        ui.toast('The other ◆ first!', 'VimsyCyan')
        return false
      end
      W.taken[cell.id] = true
    else
      S.flags[cell.id] = true
      S.shards = (S.shards or 0) + 1
      local news = Sv.give({ xp = 2 })
      W.refresh()
      -- A level or a badge earned on the way shows its card and ends the walk.
      if #news > 1 then
        require('vimsy').news(news)
        return true
      end
      ui.toast('◆ +2 xp', 'VimsyCyan')
      return false
    end
    W.refresh()
  elseif k == 'rune' then
    S.flags[cell.id] = true
    W.refresh()
    W.act({ say = cell.t.say, give = { keys = cell.keys, xp = 5 } }, 'bit')
    return true
  elseif k == 'trigger' then
    if W.trial then W.taken[cell.id] = true else S.flags[cell.id] = true end
    W.refresh()
    W.act(cell.t.trigger, cell.t.who or 'bit')
    return true
  elseif k == 'exit' then
    W.enter(cell.t.exit, W.room.id)
    return true
  elseif k == 'goal' then
    if W.trial then
      if W.trial.need and #shards() > 0 then
        ui.toast('Collect every ◆ first!', 'VimsyCyan')
        return true
      end
      require('vimsy.play').trial_done()
    end
    return true
  end
  return false
end

local function move(r, c)
  W.prev = { W.r, W.c }
  W.r, W.c = r, c
  if not W.trial then Sv.S.pos = { r, c } end
  W.cursor()
  return arrive(W.cells[r][c])
end

local function allowed(key)
  if W.room.keys then return U.has(W.room.keys, key) end
  return Sv.S.keys[key] == true
end

-- Where a motion would land from the cursor, or nil with the reason it may not.
local function land(keys)
  api.nvim_win_set_cursor(W.f.win, { W.r, W.off[W.r][W.c] })
  -- A motion with nowhere to go is an everyday thing here, not an error worth keeping.
  local err = vim.v.errmsg
  pcall(vim.cmd, 'silent! keepjumps normal! ' .. keys)
  vim.v.errmsg = err
  local pos = api.nvim_win_get_cursor(W.f.win)
  local r, c = pos[1], cell_at(pos[1], pos[2])
  if r == W.r and c == W.c then return nil, 'same' end
  local cell = W.cells[r][c]
  if not WALK[cell.kind] then return nil, cell.kind, cell end
  if W.region[r][c] ~= W.region[W.r][W.c] then return nil, 'far' end
  return { r, c }
end

local WHY = {
  same = 'Nothing to jump to that way.',
  far = 'No jumping over walls or locked gates. Find the way round.',
}
local function used(presses)
  W.used = W.used + presses
  Sv.S.stats.keys = (Sv.S.stats.keys or 0) + presses
end
local function jump(keys, shown)
  local to, why, cell = land(keys)
  if to then
    used(fn.strchars(shown or keys) + (shown and 1 or 0)) -- a search ends with Enter
    W.tries = 0
    return move(to[1], to[2])
  end
  W.cursor()
  local g = gap(cell)
  nope((g and g[3] or WHY[why] or '`%s` would land on something solid.'):format(shown or keys), 'VimsyDim')
end

function W.key(k)
  if not W.room then return end
  if k == '<Space>' then return require('vimsy').menu() end
  if k == '<F1>' then return require('vimsy').help() end
  if k == '<CR>' then return ui.toast(W.out() or W.room.tip or 'Explore! Bump into things to use them.', 'VimsyDim') end
  if k == '<Esc>' then return vim.cmd('nohlsearch') end
  if k == '<Up>' or k == '<Down>' or k == '<Left>' or k == '<Right>' then
    return ui.toast('Arrow keys are asleep here. Try `h` `j` `k` `l`')
  end
  local count, key = vim.v.count, k
  if k == 'g' then key = 'g' .. fn.getcharstr() end
  if k == 'Z' then
    local n = fn.getcharstr()
    if n == 'Z' or n == 'Q' then require('vimsy').quit() end
    return
  end
  local m = MOVES[key]
  if not m then
    if D.keys[key] then return ui.toast(('`%s` is for editing text. The map is only for moving.'):format(key), 'VimsyDim') end
    return
  end
  if not allowed(key) then
    if W.room.keys then return ui.toast('Only these work here: `' .. table.concat(W.room.keys, '` `') .. '`') end
    return ui.toast(('`%s` is a real Vim key. You have not found it yet!'):format(key), 'VimsyDim')
  end
  local arg = ''
  if m == 'find' then
    arg = fn.getcharstr()
    if #arg ~= 1 or arg:byte() < 32 then return end
  end
  local n = count > 0 and tostring(count) or ''
  if m == 'walk' then
    used(#key + #n)
    local d = DIR[key]
    for _ = 1, math.max(1, count) do
      local r, c = W.r + d[1], W.c + d[2]
      local cell = W.cells[r] and W.cells[r][c]
      if not (cell and WALK[cell.kind]) then
        bump(cell)
        break
      end
      if move(r, c) then break end
    end
  elseif m == 'search' then
    local ok, pat = pcall(fn.input, key)
    if not ok or pat == '' then return end
    fn.setreg('/', pat)
    vim.v.searchforward = key == '/' and 1 or 0
    vim.o.hlsearch = true
    jump(n .. 'n', n .. key .. pat)
  else
    jump(n .. key .. arg)
  end
  if W.f and not W.f.gone then
    W.status()
    require('vimsy').hud()
  end
end

-- The fewest key presses from the hero to the goal, found by trying every allowed
-- move for real. o.counts: a count may go before a key. o.to(r, c): another place
-- to reach. o.only: just these keys. Returns the cost, the moves and where each lands.
-- A search is tried for every whole word on the map; n N ; , are never tried.
function W.solve(o)
  o = o or {}
  local keys = o.only or W.room.keys
  if not keys then
    keys = {}
    for _, k in ipairs(D.keylist) do
      if Sv.S.keys[k[1]] then keys[#keys + 1] = k[1] end
    end
  end
  local walks, jumps, finds, searches, words = {}, {}, {}, {}, {}
  for _, k in ipairs(keys) do
    local m = MOVES[k]
    if m == 'walk' then
      walks[#walks + 1] = k
    elseif m == 'find' then
      finds[#finds + 1] = k
    elseif m == 'search' then
      searches[#searches + 1] = k
    elseif m == 'jump' and k ~= ';' and k ~= ',' and k ~= 'n' and k ~= 'N' then
      jumps[#jumps + 1] = k
    end
  end
  if #searches > 0 then
    local seen = {}
    for _, line in ipairs(api.nvim_buf_get_lines(W.buf, 0, -1, false)) do
      for word in line:gmatch('%w+') do
        if not seen[word] then
          seen[word] = true
          words[#words + 1] = word
        end
      end
    end
  end
  local pattern, forward = fn.getreg('/'), vim.v.searchforward
  local all = not o.to and W.trial and W.trial.need
  local bitof, nbits = {}, 0
  if all then
    for r, row in ipairs(W.cells) do
      for c, cell in ipairs(row) do
        if cell.kind == 'shard' then
          bitof[r * 1000 + c] = 2 ^ nbits
          nbits = nbits + 1
        end
      end
    end
  end
  local full = 2 ^ nbits
  -- A motion no longer sees a taken shard: draw the map as it is once those in `mask` are gone.
  local drawn, taken = 0, W.taken
  local function show(mask)
    if mask == drawn then return end
    drawn, W.taken = mask, setmetatable({}, { __index = taken })
    for at, b in pairs(bitof) do
      if math.floor(mask / b) % 2 == 1 then W.taken[W.room.id .. ':' .. math.floor(at / 1000) .. ':' .. at % 1000] = true end
    end
    build()
    draw()
  end
  local function take(r, c, mask)
    local b = bitof[r * 1000 + c]
    if b and math.floor(mask / b) % 2 == 0 and (all ~= 'order' or mask == b - 1) then return mask + b end
    return mask
  end
  local home = { W.r, W.c }
  local start = { W.r, W.c, 0 }
  local function id(s) return (s[1] * 1000 + s[2]) * full + s[3] end
  local best, from, frontier = { [id(start)] = 0 }, {}, { [0] = { start } }
  local cost, found, top = 0, nil, 0
  local function push(s, to, mask, keystr, presses)
    local n = { to[1], to[2], mask }
    local nc = cost + (presses or #keystr)
    if (best[id(n)] or 1e9) > nc then
      best[id(n)], from[id(n)] = nc, { s, keystr }
      frontier[nc] = frontier[nc] or {}
      table.insert(frontier[nc], n)
      top = math.max(top, nc)
    end
  end
  while cost <= top and cost < 600 do
    for _, s in ipairs(frontier[cost] or {}) do
      if best[id(s)] == cost then
        local here = W.cells[s[1]][s[2]].kind
        if o.to then
          if o.to(s[1], s[2]) then found = s end
        elseif here == 'goal' and s[3] == full - 1 then
          found = s
        end
        if found then break end
        -- Stepping on these ends the move: something happens there.
        local stop = cost > 0 and (here == 'goal' or here == 'rune' or here == 'trigger' or here == 'exit')
        for _, k in ipairs(stop and {} or walks) do
          local d, r, c, mask = DIR[k], s[1], s[2], s[3]
          for n = 1, o.counts and 99 or 1 do
            local cell = W.cells[r + d[1]] and W.cells[r + d[1]][c + d[2]]
            if not (cell and WALK[cell.kind]) then break end
            r, c = r + d[1], c + d[2]
            mask = take(r, c, mask)
            push(s, { r, c }, mask, (n > 1 and n or '') .. k)
            if cell.kind == 'goal' or cell.kind == 'rune' or cell.kind == 'trigger' or cell.kind == 'exit' then break end
          end
        end
        W.r, W.c = s[1], s[2]
        show(s[3])
        local function try(keystr)
          local to = land(keystr)
          if to then push(s, to, take(to[1], to[2], s[3]), keystr) end
        end
        for _, k in ipairs(stop and {} or jumps) do
          try(k)
          if o.counts then
            for n = 2, 9 do try(n .. k) end
          end
        end
        if #finds > 0 and not stop then
          local seen = {}
          for _, cell in ipairs(W.cells[s[1]]) do
            if cell.ch ~= ' ' and not seen[cell.ch] and #cell.ch == 1 then
              seen[cell.ch] = true
              for _, f in ipairs(finds) do try(f .. cell.ch) end
            end
          end
        end
        for _, k in ipairs(stop and {} or searches) do
          for _, word in ipairs(words) do
            fn.setreg('/', word)
            vim.v.searchforward = k == '/' and 1 or 0
            local to = land('n')
            if to then push(s, to, take(to[1], to[2], s[3]), k .. word .. '<CR>', #word + 2) end
          end
        end
      end
    end
    if found then break end
    frontier[cost] = nil
    cost = cost + 1
  end
  W.r, W.c = home[1], home[2]
  show(0)
  W.taken = taken
  W.cursor()
  if #searches > 0 then
    fn.setreg('/', pattern)
    vim.v.searchforward = forward
  end
  if not found then return nil end
  local moves, path, s = {}, {}, found
  while from[id(s)] do
    table.insert(moves, 1, from[id(s)][2])
    table.insert(path, 1, { s[1], s[2] })
    s = from[id(s)][1]
  end
  return cost, moves, path
end

-- How to leave a spot only a jump leads to, such as a ledge or a lily pad. Nil where a door can be walked to,
-- and where there is room enough to look round for a way.
function W.out()
  if W.trial or #flood({ { W.r, W.c } }) > 40 then return end
  local doors = {}
  for r, row in ipairs(W.cells) do
    for c, cell in ipairs(row) do
      if cell.kind == 'exit' then doors[#doors + 1] = { r, c } end
    end
  end
  local _, free = flood(doors)
  if #doors == 0 or free[W.r * 1000 + W.c] then return end
  local _, moves = W.solve({ to = function(r, c) return free[r * 1000 + c] end })
  if not moves then return '*Stuck?* Travel by the World map: `Space` `m`' end
  local keys = '*Stuck?* Try `' .. table.concat(moves, '` `'):gsub('<CR>', '` `Enter') .. '`'
  if moves[2] then return keys end
  local k = D.keys[moves[1]] or D.keys[moves[1]:sub(1, 1)]
  return keys .. ': ' .. (k[2]:match('^(.-)%s*[:(]') or k[2])
end

local function open()
  if W.f and not W.f.gone then return W.f.place() end
  if not (W.buf and api.nvim_buf_is_valid(W.buf)) then
    W.buf = api.nvim_create_buf(false, true)
    api.nvim_buf_set_name(W.buf, 'vimsy://world')
    vim.bo[W.buf].buftype = 'acwrite'
    vim.bo[W.buf].bufhidden = 'hide'
    ui.grab(W.buf, W.key)
    api.nvim_create_autocmd('BufWriteCmd', { buffer = W.buf, callback = function()
      vim.bo[W.buf].modified = false
      local n = J.unsaved()
      ui.toast(not Sv.S.flags.journal and 'Game saved. (It saves by itself too.)'
        or n > 0 and ('Written. ± %s to commit: Space, then j'):format(J.pages(n)) or 'Written. Every page is committed.', 'VimsyGood')
      local news = Sv.give({ flag = 'cmd:w', keys = { ':w' } })
      W.refresh()
      require('vimsy').news(news)
    end })
    -- Anything that moved the cursor without going through W.key is put back.
    api.nvim_create_autocmd('CursorMoved', { buffer = W.buf, callback = function()
      if not W.room or not W.f or W.f.gone or api.nvim_get_current_win() ~= W.f.win then return end
      local pos = api.nvim_win_get_cursor(W.f.win)
      if pos[1] ~= W.r or pos[2] ~= W.off[W.r][W.c] then W.cursor() end
    end })
  end
  W.bar = ui.open({ border = false, z = 30, geom = function()
    local s = ui.stage()
    return { row = s.row + s.h - 1, col = s.col, width = s.w, height = 1 }
  end })
  W.f = ui.open({ buf = W.buf, enter = true, z = 30, title = ' ', title_pos = 'center', geom = geom,
    closed = function()
      Sv.give({ flag = 'cmd:q', keys = { ':q' } })
      require('vimsy').quit()
    end })
end

-- The module a room came with, nil for the course.
local function addon(room)
  local z = room and D.zone[room.zone or '']
  return z and z.addon
end

-- Where a door leads. `back`: out of a module's island, to where the player sailed from.
function W.to(exit)
  if exit ~= 'back' then return exit end
  local b = Sv.S.back
  if b and D.room[b.room] and not addon(D.room[b.room]) then return b.room, b.pos end
  return D.zones[1].start
end

-- from: the room just left, so the hero steps out of the door that leads back there.
function W.enter(id, from, pos)
  if id == 'back' then
    id, pos = W.to(id)
    from = nil
  end
  local room = type(id) == 'table' and id or D.room[id]
  if not room then return ui.toast('That path is not built yet.', 'VimsyDim') end
  -- Sailing to a module's island: remember the way home.
  if addon(room) and W.room and not W.trial and not addon(W.room) then
    Sv.S.back = { room = W.room.id, pos = { W.r, W.c } }
  end
  W.tries = 0
  local was = { W.room, W.cells, W.spawn }
  W.room, W.prev = room, nil
  -- A module's room that cannot be drawn must not take the game down with it.
  if not pcall(build) then
    W.room, W.cells, W.spawn = was[1], was[2], was[3]
    return ui.toast('That place is broken: ' .. tostring(room.id), 'VimsyBad')
  end
  local at = pos
  -- A room without an `@` is entered by its first door.
  if not at and (from or not W.spawn) then
    for r, row in ipairs(W.cells) do
      for c, cell in ipairs(row) do
        if cell.kind == 'exit' and cell.t.exit == (from or cell.t.exit) then
          from = cell.t.exit
          for _, k in ipairs({ 'k', 'h', 'l', 'j' }) do
            local d = DIR[k]
            local n = W.cells[r + d[1]] and W.cells[r + d[1]][c + d[2]]
            if n and WALK[n.kind] and n.kind ~= 'exit' then at = { r + d[1], c + d[2] } end
          end
        end
      end
    end
  end
  at = at or W.spawn or { 2, 2 }
  if not (W.cells[at[1]] and W.cells[at[1]][at[2]] and WALK[W.cells[at[1]][at[2]].kind]) then at = W.spawn or at end
  W.r, W.c = at[1], at[2]
  open()
  W.refresh()
  if not W.trial then
    local S = Sv.S
    S.room, S.pos = id, { W.r, W.c }
    local seen = 'seen:' .. id
    local first = not S.flags[seen]
    S.flags[seen] = true
    Sv.save()
    if first then
      W.refresh()
      if room.intro then W.act(room.intro, room.who or 'bit') end
    end
  end
  return true
end

-- After a mission in the terminal a module may be new, changed or gone, and the room underfoot with it.
function W.reload()
  D.load()
  if not W.room or W.trial or D.room[W.room.id] == W.room then return end
  if not (D.room[W.room.id] and W.enter(W.room.id, nil, { W.r, W.c })) then W.enter('back') end
end

-- Full-screen challenges put the map away and bring it back when they end.
function W.hide()
  for _, k in ipairs({ 'f', 'bar' }) do
    local f = W[k]
    W[k] = nil
    if f and not f.gone then
      f.s.closed = nil
      f.close()
    end
  end
end

function W.show()
  if not W.room or (W.f and not W.f.gone) then return end
  open()
  W.refresh()
end

return W
