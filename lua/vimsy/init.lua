-- The game around the map: title, HUD, menu, pages, rewards, quitting.
local api = vim.api
local U, ui, Sv = require('vimsy.util'), require('vimsy.ui'), require('vimsy.save')
local D, W, P, J = require('vimsy.data'), require('vimsy.world'), require('vimsy.play'), require('vimsy.journal')
local M = {}

local LOGO = {
  '██╗   ██╗██╗███╗   ███╗███████╗██╗   ██╗',
  '██║   ██║██║████╗ ████║██╔════╝╚██╗ ██╔╝',
  '██║   ██║██║██╔████╔██║███████╗ ╚████╔╝ ',
  '╚██╗ ██╔╝██║██║╚██╔╝██║╚════██║  ╚██╔╝  ',
  ' ╚████╔╝ ██║██║ ╚═╝ ██║███████║   ██║   ',
  '  ╚═══╝  ╚═╝╚═╝     ╚═╝╚══════╝   ╚═╝   ',
}
local LOGO_HL = { 'VimsyGold', 'VimsyGold', 'VimsyOrange', 'VimsyPink', 'VimsyPink', 'VimsyPurple' }

local function clip(s, w)
  if U.w(s) <= w then return s end
  return vim.fn.strcharpart(s, 0, w - 1) .. '…'
end

local function pad(s, w) return s .. string.rep(' ', w - U.w(s)) end

local function wrap(text, w, hl, pad)
  local out = {}
  for _, l in ipairs(U.rich(text, w, hl or 'VimsyText')) do
    local row = U.segs(l)
    table.insert(row, 1, { pad or '  ' })
    out[#out + 1] = row
  end
  return out
end

local function stars_line(n)
  local segs = {}
  for i = 1, 3 do
    segs[#segs + 1] = { i <= n and '★' or '☆', i <= n and 'VimsyGold' or 'VimsyFaint' }
    if i < 3 then segs[#segs + 1] = { '  ' } end
  end
  return segs
end

function M.hud()
  local S = Sv.S
  if not S or not S.name then return ui.hud({ { ' VIMSY ', 'VimsyHudGold' } }, { { 'a tiny world in your terminal ', 'VimsyHudDim' } }) end
  local l = Sv.level(S.xp)
  local lo, hi = Sv.span(l)
  local n = math.floor(10 * (S.xp - lo) / (hi - lo))
  local left = { { ' ' .. clip(S.name, 14) .. ' ', 'VimsyHudGold' }, { ' Lv ' .. l .. ' ' .. Sv.title(l) .. ' ', 'VimsyHud' },
    { string.rep('█', n), 'VimsyHudGreen' }, { string.rep('░', 10 - n), 'VimsyHudDim' }, { ' ' .. S.xp .. ' xp', 'VimsyHudDim' } }
  local right = { { '★ ' .. Sv.stars(), 'VimsyHudGold' }, { '  ◆ ' .. U.count(S.gems), 'VimsyHudCyan' } }
  if U.count(S.pets) > 0 then right[#right + 1] = { '  ♥ ' .. U.count(S.pets), 'VimsyHudPink' } end
  if (S.streak.n or 0) > 1 then right[#right + 1] = { '  ' .. S.streak.n .. ' days', 'VimsyHudGreen' } end
  right[#right + 1] = { ' ', 'VimsyHud' }
  if (J.unpushed or 0) > 0 then table.insert(right, 1, { '↑ ' .. J.unpushed .. '  ', 'VimsyHudOrange' }) end
  if J.unsaved() > 0 then table.insert(right, 1, { '± ' .. J.unsaved() .. '  ', 'VimsyHudOrange' }) end
  local function wide()
    local w = 0
    for _, list in ipairs({ left, right }) do
      for _, s in ipairs(list) do w = w + U.w(s[1]) end
    end
    return w >= vim.o.columns
  end
  -- Too much for one line: the xp number goes first, then the bar.
  for _ = 1, 3 do
    if wide() then table.remove(left) end
  end
  ui.hud(left, right)
end

-- What to do next in a zone: the first of its goals not yet met.
function M.goal(zone)
  local z = D.zone[zone or (W.room and W.room.zone) or '']
  if not z then return nil end
  for _, g in ipairs(z.goals or {}) do
    if not W.ok(g[1]) then return g[2] end
  end
  return z.after or 'All done here. Onward!'
end

local too_small
function M.size()
  local ok = vim.o.columns >= 80 and vim.o.lines >= 24
  if too_small then
    too_small.s.closed = nil
    too_small.close()
    too_small = nil
  end
  if ok then return end
  too_small = ui.open({ z = 300, geom = function()
    return { row = 1, col = 0, width = math.max(1, vim.o.columns - 2), height = 2 }
  end })
  ui.put(too_small.buf, { { { ' Vimsy needs a bigger window.', 'VimsyBad' } },
    { { (' Drag it larger: 80 x 24 or more. Now %d x %d.'):format(vim.o.columns, vim.o.lines), 'VimsyText' } } })
end

---------------------------------------------------------------- rewards

-- news: what Sv.give returned. head: {stars, name, facts, again} for a finished challenge.
-- told: someone has just said what the new keys do, so they need no card of their own.
function M.news(news, done, head, told)
  done = done or function() end
  local w, lines, queue, xp, keys = 46, {}, {}, 0, {}
  for _, n in ipairs(news or {}) do
    local kind, v = n[1], n[2]
    if kind == 'xp' then
      xp = xp + v
    elseif kind == 'key' then
      local k = D.keys[v]
      keys[#keys + 1] = '`' .. v .. '`'
      lines[#lines + 1] = ui.center({ { ' ' .. v .. ' ', 'VimsyCap' }, { '  ' .. clip(k and k[2] or 'a new key', w - U.w(v) - 4), 'VimsyText' } }, w)
    elseif kind == 'gem' then
      local g = D.gem[v]
      lines[#lines + 1] = ui.center({ { '◆ ', 'VimsyCyan' }, { clip(U.plain(g and (g.t or g.q) or v), w - 6), 'VimsyText' } }, w)
    else
      queue[#queue + 1] = n
    end
  end
  local function fancy()
    local n = table.remove(queue, 1)
    if not n then return done() end
    local kind, v, L, title = n[1], n[2], { '' }, nil
    if kind == 'pet' then
      local p = D.pet[v]
      title = 'A new friend!'
      for _, a in ipairs(p.art) do L[#L + 1] = ui.center({ { a, 'VimsyPink' } }, w) end
      L[#L + 1] = ''
      L[#L + 1] = ui.center({ { p.name, 'VimsyGold' } }, w)
      L[#L + 1] = ui.center({ { 'follows you now', 'VimsyDim' } }, w)
      L[#L + 1] = ''
      vim.list_extend(L, wrap(p.fact, w - 6, 'VimsyText', '   '))
    elseif kind == 'badge' then
      local b = D.badge[v] or { name = v, desc = '' }
      title = 'Badge!'
      L[#L + 1] = ui.center({ { '★  ', 'VimsyGold' }, { b.name, 'VimsyGold' }, { '  ★', 'VimsyGold' } }, w)
      L[#L + 1] = ''
      vim.list_extend(L, wrap(b.desc, w - 6, 'VimsyText', '   '))
    elseif kind == 'isles' then
      title = 'Land in sight!'
      local wide = 0
      for _, name in ipairs(v) do wide = math.max(wide, U.w(name)) end
      local per = #v > 8 and 2 or 1 -- columns
      for i = 1, #v, per do
        local row = {}
        for n = i, i + per - 1 do
          vim.list_extend(row, { { v[n] and '≈ ' or '  ', 'VimsyBlue' }, { pad(v[n] or '', wide + (n - i + 1 < per and 2 or 0)), 'VimsyGold' } })
        end
        L[#L + 1] = ui.center(row, w)
      end
      L[#L + 1] = ''
      L[#L + 1] = ui.center({ { 'Sail there: ', 'VimsyText' }, { ' Space ', 'VimsyCap' }, { ' ' }, { ' m ', 'VimsyCap' } }, w)
    else
      title = 'Level up!'
      L[#L + 1] = ui.center({ { 'LEVEL ' .. v, 'VimsyGold' } }, w)
      L[#L + 1] = ui.center({ { Sv.title(v), 'VimsyPink' } }, w)
    end
    L[#L + 1] = ''
    ui.card(L, { title = title, done = fancy, width = w })
  end
  if not head and (#lines == 0 or told and #lines == #keys) then
    local note = {}
    if xp > 0 then note[1] = '+' .. xp .. ' xp' end
    if #keys > 0 then note[#note + 1] = (#keys > 1 and 'new keys ' or 'new key ') .. table.concat(keys, ' ') end
    if #note > 0 then ui.toast(table.concat(note, ' · '), 'VimsyGood') end
    M.hud()
    return fancy()
  end
  local L = { '' }
  if head then
    L[#L + 1] = ui.center(stars_line(head.stars), w)
    L[#L + 1] = ''
    L[#L + 1] = ui.center({ { clip(head.name, w - 4), 'VimsyGold' } }, w)
    for _, f in ipairs(head.facts or {}) do L[#L + 1] = ui.center({ { f, 'VimsyDim' } }, w) end
    L[#L + 1] = ''
  end
  if xp > 0 then L[#L + 1] = ui.center({ { '+' .. xp .. ' xp', 'VimsyGood' } }, w) end
  vim.list_extend(L, lines)
  L[#L + 1] = ''
  M.hud()
  ui.card(L, { title = head and (head.stars == 3 and 'Perfect!' or 'Done!') or 'You found something!', width = w,
    footer = head and head.again and 'r again · Enter' or 'Enter', keys = head and head.again and { r = head.again } or nil, done = fancy })
end

---------------------------------------------------------------- pages

-- Without what belongs to an optional zone that is not open, unless it is owned.
local function open(list, own)
  return vim.tbl_filter(function(x) return own[x.id] ~= nil or Sv.open(x.zone) end, list)
end

local function zone_stats(z)
  local S, st = Sv.S, { stars = 0, max = 3 * #z.challenges, done = 0, shards = 0, got = 0 }
  for _, c in ipairs(z.challenges) do
    local d = S.done[c.id]
    if d then st.stars, st.done = st.stars + (d.stars or 0), st.done + 1 end
  end
  for _, r in ipairs(z.rooms) do
    for row, line in ipairs(r.map) do
      for col, ch in ipairs(U.chars(line)) do
        if ch == '*' and not (r.things and r.things['*']) then
          st.shards = st.shards + 1
          if S.flags[r.id .. ':' .. row .. ':' .. col] then st.got = st.got + 1 end
        end
      end
    end
  end
  return st
end
M.zone_stats = zone_stats

function M.chest()
  local S, L, w = Sv.S, { '' }, 66
  local total, have = #open(vim.tbl_values(D.gem), S.gems), U.count(S.gems)
  L[#L + 1] = { { ('  ◆ %d of %d gems'):format(have, total), 'VimsyCyan' }, { '   every gem is a flashcard', 'VimsyDim' } }
  if have == 0 then
    L[#L + 1] = ''
    L[#L + 1] = { { '  Empty for now. Finish challenges and what you learn lands here.', 'VimsyDim' } }
  end
  for _, z in ipairs(D.zones) do
    local any = false
    for _, g in ipairs(z.gems or {}) do
      if S.gems[g.id] then
        if not any then
          any = true
          L[#L + 1] = ''
          L[#L + 1] = { { '  ' .. z.name, 'VimsyGold' } }
        end
        local q = wrap(g.q, w - 6, 'VimsyText', '    ')
        q[1][1] = { '  ◆ ', 'VimsyCyan' }
        vim.list_extend(L, q)
        vim.list_extend(L, wrap(g.a, w - 6, 'VimsyDim', '    '))
      end
    end
  end
  L[#L + 1] = ''
  ui.panel('Treasure chest', L, { width = w, footer = 'j k scroll · a Anki · q close', keys = { a = function(f)
    f.close()
    M.anki()
  end } })
end

function M.pets()
  local S, L, at = Sv.S, { '' }, {}
  local pets = open(D.pets, S.pets)
  L[#L + 1] = { { ('  ♥ %d of %d bytelings'):format(U.count(S.pets), #pets), 'VimsyPink' }, { '   Enter picks who follows you', 'VimsyDim' } }
  for _, p in ipairs(pets) do
    L[#L + 1] = ''
    local own = S.pets[p.id]
    local text = own and wrap(p.fact, 46, 'VimsyDim', '') or wrap(p.how, 46, 'VimsyFaint', '')
    for i = 1, 4 do
      local art = own and p.art[i] or (i == 2 and '    ?    ' or '         ')
      local row = { { '  ' .. art .. string.rep(' ', 9 - U.w(art)) .. '  ', own and 'VimsyPink' or 'VimsyFaint' } }
      if i == 1 then
        row[#row + 1] = { own and p.name or '???', own and 'VimsyGold' or 'VimsyFaint' }
        if S.pet == p.id then row[#row + 1] = { '  following you', 'VimsyGood' } end
      elseif text[i - 1] then
        vim.list_extend(row, text[i - 1])
      end
      L[#L + 1] = row
      at[#L] = p.id
    end
  end
  L[#L + 1] = ''
  ui.panel('Bytelings', L, { width = 64, at = at, footer = 'j k move · Enter choose · q close', keys = { ['<CR>'] = function(f)
    local id = at[api.nvim_win_get_cursor(f.win)[1]]
    if not id or not S.pets[id] then return ui.toast('Not found yet!', 'VimsyDim') end
    S.pet = id
    Sv.save()
    f.close()
    W.refresh()
    ui.toast(D.pet[id].name .. ' follows you now.', 'VimsyPink')
  end } })
end

function M.badges()
  local S, L = Sv.S, { '' }
  local badges = open(D.badges, S.badges)
  L[#L + 1] = { { ('  ★ %d of %d badges'):format(U.count(S.badges), #badges), 'VimsyGold' } }
  L[#L + 1] = ''
  for pass = 1, 2 do
    for _, b in ipairs(badges) do
      local own = S.badges[b.id] ~= nil
      if own == (pass == 1) then
        L[#L + 1] = { { own and '  ★ ' or '  · ', own and 'VimsyGold' or 'VimsyFaint' },
          { b.name .. string.rep(' ', math.max(1, 20 - U.w(b.name))), own and 'VimsyGold' or 'VimsyDim' },
          { clip(b.desc, 42), own and 'VimsyText' or 'VimsyFaint' } }
      end
    end
  end
  L[#L + 1] = ''
  ui.panel('Badges', L, { width = 70 })
end

function M.keys()
  local S, L, group, hidden = Sv.S, { '' }, nil, 0
  local function close_group()
    if hidden > 0 then L[#L + 1] = { { ('       + %d more to find'):format(hidden), 'VimsyFaint' } } end
    hidden = 0
  end
  for _, k in ipairs(D.keylist) do
    if k[3] ~= group then
      close_group()
      group = k[3]
      L[#L + 1] = ''
      L[#L + 1] = { { '  ' .. group, 'VimsyGold' } }
    end
    if S.keys[k[1]] then
      L[#L + 1] = { { '  ' }, { ' ' .. k[1] .. ' ', 'VimsyCap' }, { string.rep(' ', 8 - U.w(k[1])) .. k[2], 'VimsyText' } }
    else
      hidden = hidden + 1
    end
  end
  close_group()
  L[#L + 1] = ''
  ui.panel(('Your keys: %d'):format(U.count(S.keys)), L, { width = 62 })
end

-- Modules are islands off the coast: on the map as soon as they are installed.
function M.map()
  local S, L, at = Sv.S, { '' }, {}
  local islands
  for i, z in ipairs(D.zones) do
    local seen = S.flags['seen:' .. z.start]
    if z.addon and not islands then
      islands = true
      vim.list_extend(L, { '', { { '  Islands', 'VimsyDim' } } })
    end
    if not seen and not z.addon and not Sv.open(z.id) then
      -- no such place for this player
    elseif seen or z.addon then
      local st = zone_stats(z)
      local row = { { z.addon and '   ≈  ' or ('  %2d  '):format(i), z.addon and 'VimsyBlue' or 'VimsyDim' },
        { pad(clip(z.name, 19), 20), 'VimsyGold' } }
      if z.addon and not seen and not W.ok(z.needs and z.needs[1]) then
        row[#row + 1] = { clip(z.needs[2], 40), 'VimsyFaint' }
      else
        vim.list_extend(row, { { pad(('★ %d/%d'):format(st.stars, st.max), 10), 'VimsyGold' },
          { pad(st.shards > 0 and ('◆ %d/%d'):format(st.got, st.shards) or '', 7), 'VimsyCyan' },
          { st.done == #z.challenges and '   done' or not seen and '   new' or '', 'VimsyGood' },
          { W.room and W.room.zone == z.id and '   you are here' or '', 'VimsyPink' } })
      end
      L[#L + 1] = row
      at[#L] = z
    else
      L[#L + 1] = { { ('  %2d  '):format(i), 'VimsyFaint' }, { '???', 'VimsyFaint' } }
      at[#L] = false
    end
  end
  -- What a module got wrong, for whoever is writing it.
  for _, b in ipairs(D.broken) do
    L[#L + 1] = { { '   ✗  ', 'VimsyBad' }, { clip(('%s/%s: %s'):format(b.module, b.file, b.err:gsub('%s+', ' ')), 60), 'VimsyBad' } }
  end
  if S.flags.dock then
    if not islands then vim.list_extend(L, { '', { { '  Islands', 'VimsyDim' } } }) end
    L[#L + 1] = { { '   ≡  ', 'VimsyBlue' }, { pad('The Dock', 20), 'VimsyGold' }, { 'install, update or remove islands', 'VimsyDim' } }
    at[#L] = M.dock
  end
  L[#L + 1] = ''
  local f = ui.panel('World map', L, { width = 70, at = at, footer = 'j k move · Enter open · q close', keys = { ['<CR>'] = function(f)
    local z = at[api.nvim_win_get_cursor(f.win)[1]]
    if not z then return ui.toast('You have not been there yet.', 'VimsyDim') end
    f.close()
    if z == M.dock then return z() end
    M.zone(z)
  end } })
  for n, z in pairs(at) do
    if type(z) == 'table' and W.room and W.room.zone == z.id then pcall(api.nvim_win_set_cursor, f.win, { n, 0 }) end
  end
end

-- Pocket Island as a crate to clone. A game that brings a newer island adds a commit, for `git pull`.
local CRATE = [[
R="$VIMSY_HOME/boathouse/pocket.git"
cd "$VIMSY_ROOT/samples/pocket" || exit
[ -d "$R" ] || { git init -q --bare "$R" && git --git-dir="$R" symbolic-ref HEAD refs/heads/main; }
crate() { git --git-dir="$R" --work-tree=. -c user.name=Origin -c user.email=origin@vimsy.example -c commit.gpgsign=false "$@"; }
crate add -Af . && { crate diff --cached --quiet HEAD 2>/dev/null || crate commit -q -m "Pocket Island"; }
]]

-- A terminal among the installed modules, open once the Boatyard has taught what to do in it.
function M.dock()
  local lit = Sv.S.done['lighthouse.knock']
  local crate = lit and not D.zone.pocket and '\n\nThe heron left a crate for you, *Pocket Island*: `git clone ../boathouse/pocket.git`' or ''
  P.run({ id = 'dock', type = 'shell', name = 'The Dock', real = true, at = 'modules', own = true, plain = true, needs = { 'git' }, setup = lit and CRATE or nil,
    brief = 'Every folder in here is an island, and `ls` lists them.\n\n  git clone <address>      install one\n  cd <island>, git pull    fetch what is new in one\n  vimsy check <island>     test one\n  rm -rf <island>          remove one\n\n`exit` takes you back to the map.' .. crate,
    hints = { 'An island is installed with:  git clone <address>   Whoever made it gives you the address.',
      'To update one, go into its folder and pull:  cd tidepools   then   git pull',
      'To remove one, delete its folder:  rm -rf tidepools   Your stars for it stay in your journal.' } }, W.refresh)
end

-- The crossing to an island. Any key lands at once.
local function sail(z, land)
  if U.test then return land() end
  local w, x, timer = 52, 0, vim.uv.new_timer()
  local pet = D.pet[Sv.S.pet or '']
  local isle = { '    ♣♣     ', '   ♣♣♣♣▲   ', '  ♣♣▲▲♣♣▲  ' }
  local boat = { { { [[   |\   ]] } }, { { [[   |_\  ]] } },
    { { [[ \_]], 'VimsyOrange' }, { '@', 'VimsyHero' }, { pet and pet.glyph or '_', pet and 'VimsyPet' or 'VimsyOrange' }, { '_/ ', 'VimsyOrange' } } }
  local function sea(row, n)
    local c = {}
    for i = 1, n do c[i] = (i + row * 2 + math.floor(x / 4)) % 5 < 2 and '~' or ' ' end
    return { table.concat(c), 'VimsyWater' }
  end
  local function scene()
    local L = { '' }
    for i, b in ipairs(boat) do
      local row = { { (' '):rep(x) } }
      vim.list_extend(row, b)
      row[#row + 1] = { (' '):rep(w - x - 19) }
      row[#row + 1] = { isle[i], 'VimsyTree' }
      L[#L + 1] = row
    end
    for row = 1, 3 do L[#L + 1] = { sea(row, w - 12 + row), { ('.'):rep(12 - row), 'VimsySand' } } end
    return L
  end
  local f = ui.modal({ title = 'Sailing to ' .. z.name, title_pos = 'center', lines = scene(), geom = ui.mid(w, 7), z = 90,
    key = function(_, f) f.close() end,
    closed = function()
      timer:stop()
      timer:close()
      land()
    end })
  timer:start(40, 40, vim.schedule_wrap(function()
    if f.gone then return end
    x = x + 1
    if x > w - 20 then return f.close() end
    ui.put(f.buf, scene())
    f.caret({ 4, x + 3 })
  end))
end

-- One zone: travel there, or play any finished challenge again for more stars.
function M.zone(z)
  local S, L, at = Sv.S, { '' }, {}
  local st = zone_stats(z)
  L[#L + 1] = { { ('  ★ %d/%d'):format(st.stars, st.max), 'VimsyGold' }, { st.shards > 0 and ('   ◆ %d/%d'):format(st.got, st.shards) or '', 'VimsyCyan' } }
  L[#L + 1] = ''
  L[#L + 1] = { { '  → ', 'VimsyExit' }, { 'Travel here', 'VimsyText' } }
  at[#L] = 'go'
  L[#L + 1] = ''
  for _, c in ipairs(z.challenges) do
    local d = S.done[c.id]
    local row = { { '  ' } }
    vim.list_extend(row, d and stars_line(d.stars) or { { '·  ·  ·', 'VimsyFaint' } })
    row[#row + 1] = { '   ' .. (d and clip(c.name or c.id, 36) or '???'), d and 'VimsyText' or 'VimsyFaint' }
    L[#L + 1] = row
    at[#L] = d and c.id or 'no'
  end
  L[#L + 1] = ''
  ui.panel(z.name, L, { width = 56, at = at, footer = 'j k move · Enter play · q close', keys = { ['<CR>'] = function(f)
    local a = at[api.nvim_win_get_cursor(f.win)[1]]
    if a == 'no' then return ui.toast('Not done yet. It is out there on the island!', 'VimsyDim') end
    if not a then return end
    if a == 'go' and z.addon and not W.ok(z.needs and z.needs[1]) then return ui.toast(z.needs[2], 'VimsyDim') end
    f.close()
    if a ~= 'go' then return P.start(a, W.refresh) end
    if not z.addon then return W.enter(z.start) end
    local function land()
      local was = S.flags.island
      S.flags.island = true
      if not W.enter(z.start) then S.flags.island = was end
    end
    if W.room and W.room.zone == z.id then return land() end
    sail(z, land)
  end } })
end

-- The player's own numbers, and the scoreboard of all who joined it.
function M.scores()
  local S, net, L = Sv.S, require('vimsy.net'), { '' }
  local function head()
    local l = Sv.level(S.xp)
    return { { '  ' .. S.name, 'VimsyGold' }, { ('   Lv %d %s'):format(l, Sv.title(l)), 'VimsyPink' } }
  end
  local function stats(a, x, b, y)
    L[#L + 1] = { { '  ' .. pad(a, 17), 'VimsyDim' }, { pad(tostring(x), 11), 'VimsyText' }, { pad(b, 20), 'VimsyDim' }, { tostring(y), 'VimsyText' } }
  end
  L[2] = head()
  L[3] = ''
  stats('Points (xp)', S.xp, 'Stars', Sv.stars())
  stats('Challenges done', U.count(S.done), 'Gems', U.count(S.gems))
  stats('Bytelings', U.count(S.pets), 'Badges', U.count(S.badges))
  stats('Shards', S.shards or 0, 'Days in a row', ('%d  (best %d)'):format(S.streak.n or 0, S.streak.best or 0))
  stats('Keys pressed', S.stats.keys or 0, 'Minutes of puzzles', math.floor((S.stats.secs or 0) / 60))
  L[#L + 1] = ''
  L[#L + 1] = { { '  Scoreboard', 'VimsyGold' } }
  local base = #L
  L[#L + 1] = { { '  ...', 'VimsyDim' } }

  local seen -- who sees the player there: 'all', 'friends' or, as long as they have not joined, 'nobody'
  local f
  local function draw(rows)
    if f.gone then return end
    local B, me, n = vim.list_slice(L, 1, base), nil, 1
    B[2] = head() -- the name may be a new one
    if not rows then
      B[#B + 1] = { { '  It is out of reach right now.', 'VimsyDim' } }
      B[#B + 1] = ''
      return f.fill(B)
    end
    for _, r in ipairs(rows) do
      if r.me then me = r end
      if (r.xp or 0) > S.xp then n = n + 1 end
    end
    local c = net.conf()
    seen = not c.token and 'nobody' or (me or net.info).public and 'all' or 'friends'
    local function keys(note, ...)
      local row = { { '  ' } }
      for _, k in ipairs({ ... }) do vim.list_extend(row, { { ' ' .. k[1] .. ' ', 'VimsyCap' }, { ' ' .. k[2] .. '    ', 'VimsyText' } }) end
      row[#row + 1] = { note, 'VimsyDim' }
      B[#B + 1] = row
    end
    if seen == 'all' then
      keys(me and ('You are number %d.'):format(me.n) or '', { 'x', 'take me off' }, { 'o', 'my page' })
    elseif seen == 'friends' then
      keys('Only friends see you.', { 'i', 'show me to all' }, { 'o', 'my page' })
    else
      if c.lost then
        vim.list_extend(B, wrap('The key of this game no longer works. Your *Vimsy page* has a new line to paste, under *New computer*. Or:', 60))
      end
      keys(n <= 50 and ('With %d xp you would be number %d.'):format(S.xp, n) or '', { 'i', 'put me on it' })
    end
    B[#B + 1] = ''
    for i, r in ipairs(rows) do
      local name = clip(r.name, 16)
      B[#B + 1] = { { (' %3d  '):format(r.n or i), 'VimsyDim' }, { pad(name, 18), r.me and 'VimsyGold' or 'VimsyText' },
        { ('Lv %-3d'):format(r.level or 1), 'VimsyPink' }, { ('%6d xp'):format(r.xp or 0), 'VimsyGood' }, { ('   ★ %d'):format(r.stars or 0), 'VimsyGold' } }
    end
    if #rows > 0 then B[#B + 1] = '' end
    f.fill(B)
  end
  local function show(on)
    net.show(on, function(err)
      if err then return ui.toast(err, 'VimsyOrange') end
      ui.toast(on and 'You are on the scoreboard!' or 'You are off the scoreboard.', 'VimsyGood')
      net.board(draw)
    end)
  end
  f = ui.panel('Scores', L, { width = 66, keys = {
    i = function()
      if seen ~= 'nobody' and seen ~= 'friends' then return end
      ui.ask('Your name on the scoreboard?', { max = 14, default = S.name, width = 56, footer = 'Enter join · Esc no',
        note = 'Everyone sees it, with your level, xp and stars.', done = function(name)
          if not name then return end
          S.name = name
          Sv.save()
          M.hud()
          show(true)
        end })
    end,
    x = function() if seen == 'all' then show(false) end end,
    o = function()
      if seen ~= 'all' and seen ~= 'friends' then return end
      local url = net.page()
      if not U.test then vim.ui.open(url) end
      ui.card({ '', ui.center({ { 'It opens in your browser. For your phone:', 'VimsyText' } }, 72), '', ui.center({ { url, 'VimsyCyan' } }, 72), '',
        ui.center({ { 'Your key is in it, so keep it to yourself.', 'VimsyDim' } }, 72), '' }, { title = 'My page', width = 72 })
    end,
  } })
  net.board(draw)
end

function M.help()
  local L = { '' }
  local function p(text) vim.list_extend(L, wrap(text, 60)); L[#L + 1] = '' end
  p('You are the `@`. The whole world is text, and you walk it with the keys of *Vim*, the editor that programmers have used for fifty years.')
  p('Walk into things to use them: people talk, `?` spots start a challenge, `¶` signs can be read, `■` chests open.')
  p('New keys are lying around as golden letters. Step on one to learn it. Keys you have not found yet do nothing.')
  p('`Space` opens the menu: your treasure chest, bytelings, badges, keys and the world map.')
  p('To stop playing type `:q` and press Enter. That is how you leave Vim everywhere. Your game saves by itself.')
  if Sv.S.flags.journal then
    p(('You keep your journal with *git* now. `Space` then `j` shows what is not committed, and `s` there commits it. Twig lets you carry %d pages at most.'):format(J.CAP))
  end
  p('Stuck? `Space` then `h` tells you what to do next.')
  p('`Space` then `s` shows your scores, and how players all over the world are doing.')
  ui.panel('How to play', L, { width = 66 })
end

-- Five earned gems a day, graded by you. Keeps what was learned from fading.
function M.drill()
  local S = Sv.S
  local ids = vim.tbl_keys(S.gems)
  if #ids < 3 then return ui.say('The daily drill needs at least three gems in your chest. Go and earn some!', { who = 'bit' }) end
  S.drill = S.drill or {}
  table.sort(ids, function(a, b)
    local x, y = S.drill[a] or 0, S.drill[b] or 0
    if x ~= y then return x < y end
    return a < b
  end)
  local pick, i, knew = vim.list_slice(ids, 1, math.min(5, #ids)), 0, 0
  local function card()
    i = i + 1
    if i > #pick then
      local first = not S.flags['drill:' .. U.today()]
      S.flags['drill:' .. U.today()] = true
      if first then S.stats.drills = (S.stats.drills or 0) + 1 end
      local news = Sv.give({ xp = knew * 2 + (first and 10 or 0) })
      return ui.say(('%d of %d! %s'):format(knew, #pick, first and 'Daily drill done: +10 bonus xp.' or 'Extra practice never hurts.'),
        { who = 'bit', done = function() M.news(news) end })
    end
    local g = D.gem[pick[i]]
    if not g then return card() end
    local w = 56
    local front = { '' }
    vim.list_extend(front, wrap(g.q, w - 6, 'VimsyText', '   '))
    front[#front + 1] = ''
    ui.card(front, { title = ('Drill %d/%d'):format(i, #pick), footer = 'Enter shows the answer', width = w, done = function()
      local back = vim.list_extend({}, front)
      vim.list_extend(back, wrap(g.a, w - 6, 'VimsyGood', '   '))
      back[#back + 1] = ''
      local function grade(ok)
        return function()
          S.drill[g.id] = os.time() + (ok and 86400 * 3 or 0)
          knew = knew + (ok and 1 or 0)
          card()
        end
      end
      ui.card(back, { title = ('Drill %d/%d'):format(i, #pick), footer = 'y knew it · n not yet', width = w,
        keys = { y = grade(true), n = grade(false) }, done = grade(true) })
    end })
  end
  card()
end

function M.anki()
  local net = require('vimsy.net')
  local n = U.count(Sv.S.gems)
  local L = { '' }
  vim.list_extend(L, wrap(('Your %d gems can live in *Anki*, the flashcard app, so you never forget them. Only gems you have earned are sent.'):format(n), 44, 'VimsyText', '   '))
  L[#L + 1] = ''
  L[#L + 1] = { { '    ' }, { ' p ', 'VimsyCap' }, { '  push to Anki on this computer', 'VimsyText' } }
  L[#L + 1] = { { '    ' }, { ' f ', 'VimsyCap' }, { '  save a deck file to open in Anki', 'VimsyText' } }
  if net.conf().token then
    L[#L + 1] = ''
    vim.list_extend(L, wrap('For your phone: open your Vimsy page and tap *Anki deck*.', 44, 'VimsyDim', '   '))
  end
  L[#L + 1] = ''
  ui.card(L, { title = 'Anki', footer = 'Esc close', width = 50, keys = {
    p = function()
      net.anki_push(function(msg, ok)
        if ok then Sv.give({ flag = 'anki:auto' }) end
        ui.say(msg, { who = 'bit' })
      end)
    end,
    f = function() net.anki_file(function(msg) ui.say(msg, { who = 'bit' }) end) end,
  } })
end

-- What the journal holds, and since the player keeps it with git, what is not committed yet.
function M.journal()
  local S, L, w = Sv.S, { '' }, 66
  J.sync()
  local n, keys = J.unsaved(), nil
  if S.flags.journal then
    L[#L + 1] = n > 0 and { { ('  ± %s not committed yet'):format(J.pages(n)), 'VimsyOrange' } } or { { '  ✓ Every page is committed.', 'VimsyGood' } }
    L[#L + 1] = { { ('  A page is a challenge you finished. Twig lets you carry %d.'):format(J.CAP), 'VimsyDim' } }
    L[#L + 1] = ''
    local up = J.unpushed
    L[#L + 1] = { { '  ' .. J.commits_n(J.commits), 'VimsyGold' },
      { not up and '' or up > 0 and ('   ↑ %d not pushed yet'):format(up) or '   ✓ all pushed', up == 0 and 'VimsyGood' or 'VimsyOrange' } }
    for line in (J.git('log', '-6', '--format=%h%x09%s%x09%cr') or ''):gmatch('[^\n]+') do
      local hash, text, age = line:match('^(.-)\t(.*)\t(.-)$')
      if hash then
        text = clip(text, w - 30)
        L[#L + 1] = { { '  ' .. hash .. '  ', 'VimsyCyan' }, { text .. string.rep(' ', w - 28 - U.w(text)), 'VimsyText' }, { age, 'VimsyDim' } }
      end
    end
    keys = { s = function(f)
      f.close()
      J.save()
    end }
  else
    vim.list_extend(L, wrap('Every challenge you finish is written into your journal. For now it keeps itself. Later you will keep it yourself, the way programmers keep their work.', w - 6))
  end
  local log = vim.split(vim.trim(U.read(Sv.dir .. '/logbook.md') or ''), '\n')
  local tail = vim.tbl_filter(function(l) return l:sub(1, 2) == '- ' end, vim.list_slice(log, math.max(1, #log - 5)))
  if #tail > 0 then
    L[#L + 1] = ''
    L[#L + 1] = { { '  The last lines of your logbook', 'VimsyGold' } }
    for _, l in ipairs(tail) do L[#L + 1] = { { '  ' .. clip(l, w - 4), 'VimsyText' } } end
  end
  L[#L + 1] = ''
  L[#L + 1] = { { '  ' .. vim.fn.fnamemodify(Sv.dir, ':~'), 'VimsyFaint' } }
  L[#L + 1] = ''
  ui.panel('Journal', L, { width = w, keys = keys,
    footer = keys and (J.unpushed and 's commit and push' or 's commit') .. ' · j k scroll · q close' or nil })
end

function M.hint()
  local out, goal = W.out(), 'Next up: ' .. (M.goal() or 'explore!')
  ui.say(out and { out, goal } or goal, { who = 'bit', top = false })
end

local function leave()
  if J.due() then return J.save(M.quit) end
  M.quit()
end

-- The game also updates by itself, at the start after a newer one came out. This is for now.
function M.update()
  ui.toast('Looking for a newer Vimsy...', 'VimsyDim')
  require('vimsy.net').update(function(state, err)
    if err then return ui.say(err, { who = 'bit' }) end
    if state == 'ready' then
      return ui.card({ '', ui.center({ { 'A newer Vimsy is here.', 'VimsyText' } }, 46), '' }, { title = 'Update',
        footer = 'r restart now · Enter later', keys = { r = function()
          U.write(U.home .. '/again', '') -- the launcher starts the game again
          leave()
        end } })
    end
    ui.toast(state == 'folder' and 'This Vimsy runs from its own folder: update it with git.' or 'Vimsy is up to date.', 'VimsyGood')
  end)
end

function M.menu()
  if W.trial then
    return ui.menu(W.trial.name or 'Trial', {
      { 'h', 'Hint', function() ui.say((P.hint()), { who = 'bit' }) end },
      { 'r', 'Start over', function() P.trial_again() end },
      { 'q', 'Leave trial', function() P.trial_quit() end },
    })
  end
  ui.menu('Menu', {
    { 'c', 'Chest', M.chest }, { 'p', 'Bytelings', M.pets }, { 'b', 'Badges', M.badges },
    { 'k', 'Keys', M.keys }, { 'm', 'World map', M.map }, { 's', 'Scores', M.scores },
    { 'h', 'What next?', M.hint }, { 'd', 'Daily drill', M.drill }, { 'a', 'Anki', M.anki },
    { 'j', 'Journal', M.journal }, { '?', 'How to play', M.help }, { 'u', 'Update', M.update },
    { 'q', 'Save and quit', leave },
  })
end

---------------------------------------------------------------- start and stop

function M.quit() vim.cmd('qa!') end

-- However Neovim ends (:q, the menu, a closed terminal), the game is saved first.
local function bye()
  local S = Sv.S
  if not (S and S.name) then return end
  Sv.save()
  local l = Sv.level(S.xp)
  local L = { '', ('  Saved. See you soon, %s!'):format(S.name),
    ('  Lv %d %s  |  %d stars  |  %d gems  |  day %d'):format(l, Sv.title(l), Sv.stars(), U.count(S.gems), S.streak.n or 1) }
  if J.unsaved() > 0 then L[#L + 1] = ('  ± %s of your journal not committed yet.'):format(J.pages(J.unsaved())) end
  if (J.unpushed or 0) > 0 then L[#L + 1] = ('  ↑ %s not pushed yet.'):format(J.commits_n(J.unpushed)) end
  U.write(U.home .. '/bye', table.concat(vim.list_extend(L, { '', '  Type  vimsy  to come back.', '', '' }), '\n'))
end

function M.play(after)
  local S = Sv.S
  local new_day = Sv.touch_streak()
  S.stats.launches = (S.stats.launches or 0) + 1
  if not (D.room[S.room] and W.enter(S.room, nil, S.pos)) then W.enter('back') end
  M.news(Sv.give({}), function()
    if new_day and S.streak.n > 1 then
      ui.toast(('Day %d in a row!'):format(S.streak.n), 'VimsyGold')
    elseif J.unsaved() > 0 then
      ui.toast(('± %s to commit: Space, then j'):format(J.pages(J.unsaved())), 'VimsyOrange')
    elseif (J.unpushed or 0) > 0 then
      ui.toast(('↑ %s to push: Space, then j'):format(J.commits_n(J.unpushed)), 'VimsyOrange')
    end
    if after then after() end
  end)
  require('vimsy.net').sync()
end

-- For authors and tests: puts the save in a room, or at the start of a challenge's zone, with the keys
-- and finished challenges of the zones before it. `all` adds the zone's own keys and skips the room's intro.
-- Returns the challenge when `id` names one.
function M.warp(id, all)
  local S, ch = Sv.S, D.challenge[id]
  local room = ch and D.zone[ch.zone].start or id
  local z = D.zone[D.room[room].zone]
  S.name = S.name or 'Dev'
  for _, k in ipairs(D.keylist) do
    if k[4] < z.n or (all and k[4] == z.n) then S.keys[k[1]] = true end
  end
  S.flags['cmd:w'] = true
  if all then S.flags['seen:' .. room] = true end
  for _, o in ipairs(D.zones) do
    if o.n < z.n then
      for _, c in ipairs(o.challenges) do S.done[c.id] = S.done[c.id] or { stars = 3, keys = 0, t = 0, n = 1, hints = 0 } end
      for _, r in ipairs(o.rooms) do S.flags['seen:' .. r.id] = true end
    end
  end
  S.room, S.pos = room, nil
  if all then Sv.give({}) end -- the badges all that earns, without their cards
  return ch
end

function M.title()
  local S, w, L = Sv.S, 60, { '' }
  for i, l in ipairs(LOGO) do L[#L + 1] = ui.center({ { l, LOGO_HL[i] } }, w) end
  L[#L + 1] = ''
  L[#L + 1] = ui.center({ { 'a tiny world inside your terminal', 'VimsyDim' } }, w)
  L[#L + 1] = ''
  L[#L + 1] = ui.center({ { '♣ ', 'VimsyTree' }, { '▲  ', 'VimsyRock' }, { '@', 'VimsyHero' }, { ' ö', 'VimsyPet' }, { '  ◆ ◆ ◆  ', 'VimsyShard' }, { '★', 'VimsyGoal' }, { '  ♣', 'VimsyTree' } }, w)
  L[#L + 1] = ''
  if S.name then
    local l = Sv.level(S.xp)
    L[#L + 1] = ui.center({ { 'Welcome back, ', 'VimsyText' }, { S.name, 'VimsyGold' }, { '!', 'VimsyText' } }, w)
    L[#L + 1] = ui.center({ { ('Lv %d %s  ·  ★ %d  ·  ◆ %d'):format(l, Sv.title(l), Sv.stars(), U.count(S.gems)), 'VimsyDim' } }, w)
  else
    L[#L + 1] = ui.center({ { 'Learn to drive a computer like a programmer,', 'VimsyText' } }, w)
    L[#L + 1] = ui.center({ { 'one tiny key at a time.', 'VimsyText' } }, w)
  end
  L[#L + 1] = ''
  L[#L + 1] = ui.center({ { 'press ', 'VimsyDim' }, { ' Enter ', 'VimsyCap' }, { ' to play', 'VimsyDim' } }, w)
  local go
  ui.modal({ kind = 'title', border = false, lines = L, geom = ui.mid(w, #L), cursor = 'end',
    key = function(k, f)
      if k == '<CR>' or k == '<Space>' then
        go = true
        f.close()
      end
    end,
    closed = function()
      if not go then return M.quit() end
      if S.name then return M.play() end
      ui.ask('What is your name?', { max = 14, note = 'Just type it, then press Enter.', done = function(name)
        if not name then return M.title() end
        S.name = name
        Sv.save()
        M.hud()
        M.play()
      end })
    end })
end

function M.start()
  vim.o.background = 'dark'
  Sv.load()
  J.sync()
  ui.setup()
  ui.resized = function()
    M.hud()
    M.size()
  end
  M.hud()
  M.size()
  api.nvim_create_autocmd('VimLeavePre', { callback = bye })
  local warp = vim.env.VIMSY_WARP
  if warp and (D.room[warp] or D.challenge[warp]) then
    local ch = M.warp(warp, true)
    return M.play(ch and function() P.start(ch.id, W.refresh) end)
  end
  if vim.env.VIMSY_SKIP_TITLE == '1' and Sv.S.name then return M.play() end
  M.title()
end

return M
