-- Plays the whole game from inside Neovim, the way a careful player would:
-- every room, every thing, every challenge with its author's answer, every menu page.
-- Started by tests/run.sh. Fails on any Lua error, dead end or challenge below 3 stars.
local api, fn = vim.api, vim.fn
local U, ui, Sv, D = require('vimsy.util'), require('vimsy.ui'), require('vimsy.save'), require('vimsy.data')
local W, P, G, J = require('vimsy.world'), require('vimsy.play'), require('vimsy'), require('vimsy.journal')

local B = { ticks = 0, still = 0, seen = {}, npc = {}, visits = {}, notes = {}, stars = {}, dead = {}, phase = 'play', swept = 0, tour = 0 }
local ONLY = vim.env.BOT_ZONE
-- BOT_UNTIL: stop on the map once this challenge or flag is done, leaving a home part-way through (for screenshots).
local UNTIL = vim.env.BOT_UNTIL
local FAKE = vim.env.BOT_FAKE
-- The whole game leaves out a zone that is shut here (the Lighthouse without a server).
local function mine(z)
  if ONLY then return z.id == ONLY end
  return Sv.open(z.id)
end
local MS = tonumber(vim.env.BOT_MS) or 4

local function out(s)
  io.stdout:write(s .. '\n')
  io.stdout:flush()
end

local function top()
  for i = #ui.owners, 1, -1 do
    if api.nvim_win_is_valid(ui.owners[i]) then return ui.all[ui.owners[i]] end
  end
end

local function screen()
  local L = {}
  for _, w in ipairs(api.nvim_list_wins()) do
    local c = api.nvim_win_get_config(w)
    if c.relative ~= '' then
      L[#L + 1] = ('--- win %d z%d %s'):format(w, c.zindex or 0, ui.all[w] and (ui.all[w].s.kind or ui.all[w].title or '') or 'UNKNOWN')
      vim.list_extend(L, api.nvim_buf_get_lines(api.nvim_win_get_buf(w), 0, 30, false))
    end
  end
  return table.concat(L, '\n')
end

local function state()
  local f = top()
  return vim.inspect({ phase = B.phase, room = W.room and W.room.id, at = { W.r, W.c }, trial = W.trial and W.trial.id,
    cur = P.cur and P.cur.ch.id, top = f and (f.s.kind or 'window') or 'none', goal = G.goal(), mode = api.nvim_get_mode(),
    toast = ui.last_toast, xp = Sv.S.xp, ticks = B.ticks, last = B.last })
end

local stopped
local function finish(code, why)
  if stopped then return end
  stopped = true
  if code ~= 0 then
    out('BOT FAIL: ' .. why)
    out(state())
    out(screen())
    out(fn.execute('messages'))
  end
  for _, n in ipairs(B.notes) do out('note: ' .. n) end
  vim.cmd(code == 0 and 'qa!' or 'cquit 1')
end
local function fail(why) finish(1, why) end
local function note(s)
  if not U.has(B.notes, s) then B.notes[#B.notes + 1] = s end
end

local function send(keys)
  B.last = keys
  api.nvim_input(keys)
end

local real_ask = J.ask
J.ask = function(done)
  B.capped = (B.capped or 0) + 1
  return real_ask(done)
end

-- Every finished challenge must be worth three stars when played from its own answer.
local real_finish = P.finish
P.finish = function(res, facts)
  local id = P.cur.ch.id
  B.stars[id] = math.max(B.stars[id] or 0, res.stars)
  if res.stars < 3 then note(('%s: only %d stars (%s)'):format(id, res.stars, vim.inspect(res):gsub('%s+', ' '))) end
  return real_finish(res, facts)
end

local function unmet()
  local list = {}
  for _, z in ipairs(D.zones) do
    if mine(z) then
      for _, g in ipairs(z.goals or {}) do
        local room = type(g[1]) == 'string' and g[1]:match('^seen:(.+)$')
        if room and not D.room[room] then
          -- Played alone, a zone's way on leads to a zone that is not loaded.
          if not ONLY then note('goal needs a room that does not exist: ' .. room) end
        elseif not W.ok(g[1]) then
          list[#list + 1] = { zone = z.id, cond = g[1], text = g[2] }
        end
      end
    end
  end
  return list
end

-- BOT_ZONE: start in that zone, with the keys the zones before it teach.
local function warp()
  G.warp(D.zone[ONLY].start)
  if W.room.zone ~= ONLY then W.enter(D.zone[ONLY].start) end
end

local function walkkeys()
  local ks = {}
  for _, k in ipairs({ 'h', 'j', 'k', 'l' }) do
    if Sv.S.keys[k] then ks[#ks + 1] = k end
  end
  return ks
end

local function pick(list)
  if list.say or list.start or list.give then return list end
  for _, e in ipairs(list) do
    if W.ok(e.when) then return e end
  end
end

-- Where to stand, and which key then walks into the thing.
local FROM = { h = { 0, 1 }, l = { 0, -1 }, k = { 1, 0 }, j = { -1, 0 } }
local function candidates()
  local c, S, left = {}, Sv.S, {}
  local function bump(r, col, what, mark)
    left[#left + 1] = what
    for key, d in pairs(FROM) do
      local rr, cc = r + d[1], col + d[2]
      local n = W.cells[rr] and W.cells[rr][cc]
      if n and (n.kind == 'floor' or n.kind == 'text' or n.kind == 'shard') and S.keys[key] and not c[rr * 1000 + cc] then
        c[rr * 1000 + cc] = { what = what, key = key, mark = mark }
      end
    end
  end
  for r, row in ipairs(W.cells) do
    for col, cell in ipairs(row) do
      local id = W.room.id .. ':' .. r .. ':' .. col
      local k, t = cell.kind, cell.t or {}
      if k == 'rune' or k == 'shard' or k == 'trigger' then
        c[r * 1000 + col] = { what = k .. ' ' .. id }
        left[#left + 1] = k .. ' ' .. id
      elseif k == 'chest' and not cell.open then
        bump(r, col, 'chest ' .. id)
      elseif (k == 'sign' or k == 'gate') and not B.seen[id] then
        bump(r, col, k .. ' ' .. id, function() B.seen[id] = true end)
      elseif k == 'npc' then
        local e = pick(t.talk or t)
        if e and B.npc[id] ~= e then bump(r, col, 'npc ' .. id, function() B.npc[id] = e end) end
      elseif k == 'spot' and not S.done[t.spot] then
        if D.challenge[t.spot] then bump(r, col, 'spot ' .. t.spot) else note('spot without a challenge: ' .. t.spot) end
      end
    end
  end
  return c, left
end

-- The way to the nearest place wanted: on foot when that gets there, else with every key found so far.
-- That takes a while, so the way is kept and followed, and what could not be reached is not tried again
-- until something changes. Returns how far it is, nil when there is no way.
local function plan(tag, want)
  local S = Sv.S
  local cost, moves, path = W.solve({ only = walkkeys(), to = want })
  if not cost then
    local sig = table.concat({ tag, W.room.id, W.r, W.c, U.count(S.done), U.count(S.flags), U.count(S.keys) }, '|')
    if B.dead[sig] then return end
    cost, moves, path = W.solve({ to = want })
    if not cost then
      B.dead[sig] = true
      return
    end
  end
  B.route = { room = W.room.id, moves = moves, path = path, i = 1, r = W.r, c = W.c }
  return cost
end

-- The next move of the way planned, while the hero is where the plan expects.
local function follow()
  local rt = B.route
  if rt and rt.room == W.room.id and rt.r == W.r and rt.c == W.c and rt.moves[rt.i] then
    send(rt.moves[rt.i])
    rt.r, rt.c = rt.path[rt.i][1], rt.path[rt.i][2]
    rt.i = rt.i + 1
    return true
  end
  B.route = nil
end

-- One step towards the nearest thing left to do here. False when nothing can be reached.
local function work()
  local c, left = candidates()
  if next(c) then
    local cost = plan('work', function(r, col) return c[r * 1000 + col] ~= nil end)
    if cost then
      if cost > 0 then
        follow()
      else
        local here = c[W.r * 1000 + W.c]
        if here.mark then here.mark() end
        send(here.key)
      end
      return true
    end
  end
  return false, left
end

-- A gate here that waits for nothing but a commit.
local function gate_wants_commit()
  for _, row in ipairs(W.cells) do
    for _, cell in ipairs(row) do
      local g = cell.kind == 'gate' and cell.t.gate
      if type(g) == 'table' and (g.saved or g.pushed) and W.ok(vim.tbl_extend('force', g, { saved = false, pushed = false })) then
        return true
      end
    end
  end
end

-- A module's island is sailed to from the world map.
local function sail(z)
  if not z then return fail('no island to sail to') end
  B.sail = z.id
  send('<Space>m')
end

local function explore()
  local goal = unmet()[1]
  local first, zone = goal.cond, D.zone[goal.zone]
  if first == 'cmd:w' then return send(':w<CR>') end
  if zone.addon and W.room.zone ~= zone.id then
    if not W.ok(zone.needs and zone.needs[1]) then return fail('an island shut by something no goal before it asks for: ' .. zone.id) end
    return sail(zone)
  end
  if first == 'island' then
    for _, z in ipairs(D.zones) do
      if z.addon and W.ok(z.needs and z.needs[1]) then return sail(z) end
    end
    return sail(nil)
  end
  if type(first) == 'table' and (first.saved or first.pushed) or gate_wants_commit() then
    -- The journal page of the menu, then its commit key.
    B.panel = 's'
    return send('<Space>j')
  end
  if work() then return end
  -- Nothing left here that can be reached: take the door walked through least.
  local exits, wanted = {}, {}
  for _, g in ipairs(unmet()) do
    local room = type(g.cond) == 'string' and g.cond:match('^seen:(.+)$')
    if room then wanted[room] = true end
  end
  for r, row in ipairs(W.cells) do
    for col, cell in ipairs(row) do
      if cell.kind == 'exit' then
        local to = D.room[(W.to(cell.t.exit))]
        if to and ONLY and to.zone ~= ONLY and not wanted[to.id] then
          -- Playing one zone: a door out of it is taken only when a goal asks for the room behind it.
        elseif to then
          exits[#exits + 1] = { r, col, to = to.id }
        elseif not ONLY then
          note('door to a room that does not exist: ' .. W.room.id .. ' -> ' .. cell.t.exit)
        end
      end
    end
  end
  table.sort(exits, function(a, b) return (B.visits[a.to] or 0) < (B.visits[b.to] or 0) end)
  for _, e in ipairs(exits) do
    local cost = plan('exit ' .. e.to, function(r, col) return r == e[1] and col == e[2] end)
    if cost and cost > 0 then return follow() end
  end
  fail('nowhere left to go, but goals remain: ' .. vim.inspect(unmet()))
end

local function trial()
  local ch, cur = W.trial, P.cur
  if ch.solve then
    if cur.bot_sent then return end
    cur.bot_sent = true
    return send(ch.solve)
  end
  local cost, moves = W.solve({ counts = ch.counts })
  if not cost then return fail('no way to finish trial ' .. ch.id) end
  if not cur.bot_cost then
    cur.bot_cost = cost
    if cost ~= ch.par then note(('%s: par %s but the solver needs %d'):format(ch.id, tostring(ch.par), cost)) end
  end
  send(moves[1])
end

local function challenge(cur)
  local ch, sc = cur.ch, P.screen
  if ch.type == 'edit' then
    if cur.bot_sent then return end
    cur.bot_sent = true
    if not ch.solve then return fail('edit challenge without solve: ' .. ch.id) end
    send(ch.solve)
  elseif ch.type == 'code' then
    if not ch.solution then return fail('code challenge without solution: ' .. ch.id) end
    cur.bot_step = cur.bot_step or 0
    if cur.bot_step == 0 then
      -- The starting code must not pass by itself.
      cur.bot_step, cur.bot_runs = 1, P.runs or 0
      send(':w<CR>')
    elseif cur.bot_step == 1 and (P.runs or 0) > cur.bot_runs then
      if P.last and P.last.ok and not Sv.S.done[ch.id] then return fail('the starting code of ' .. ch.id .. ' already passes') end
      cur.bot_step = 2
      api.nvim_buf_set_lines(sc.buf, 0, -1, false, ch.solution)
      send(':w<CR>')
    end
  elseif ch.type == 'shell' then
    if not ch.solve then return fail('shell challenge without solve: ' .. ch.id) end
    -- BOT_FAKE: a command that PATH has a stand-in for, in place of the game's own shell function.
    local solve = vim.list_extend(FAKE and { 'unset -f ' .. FAKE } or {}, ch.solve)
    cur.bot_i = cur.bot_i or 0
    local log = vim.split(vim.trim(U.read(sc.ctl .. '/log') or ''), '\n', { trimempty = true })
    if #log < cur.bot_i then return end
    sc.check()
    if cur.bot_i >= #solve then return end
    cur.bot_i = cur.bot_i + 1
    local step = solve[cur.bot_i]
    fn.chansend(sc.job, U.fill(type(step) == 'table' and step[1] or step) .. '\n')
    if type(step) == 'table' and step.keys then
      vim.defer_fn(function() pcall(fn.chansend, sc.job, step.keys) end, step.wait or 400)
    end
    B.last = 'shell: ' .. (type(step) == 'table' and step[1] or step)
  else
    fail('unknown challenge type ' .. tostring(ch.type))
  end
end

-- After the story: every room again for what was left, then every page of the menu.
-- Worked out each time: a mission may have installed a module.
local function rooms()
  local list = {}
  for _, z in ipairs(D.zones) do
    if mine(z) then
      for _, r in ipairs(z.rooms) do list[#list + 1] = r.id end
    end
  end
  return list
end

local function sweep()
  local did, left = false, {}
  -- The last goal of a zone may lie behind its door out: the room there is not this run's to play.
  if mine(D.zone[W.room.zone]) then did, left = work() end
  if did then return end
  if #left > 0 and B.swept > 0 then
    for _, what in ipairs(left) do
      if not what:match('^gate') and not what:match('^sign') then note('cannot be reached: ' .. what) end
    end
  end
  B.swept = B.swept + 1
  if B.swept > #rooms() then
    B.phase = 'tour'
    return
  end
  W.enter(rooms()[B.swept])
end

local TOUR = {
  { '<Space>c' }, { '<Space>p' }, { '<Space>p', 'jj<CR>' }, { '<Space>b' }, { '<Space>k' }, { '<Space>m' },
  { '<Space>m', '<CR>', 'jj<CR>' }, { '<Space>m', '<CR>', '<CR>' }, { '<Space>s' }, { '<Space>h' }, { '<Space>?' },
  { '<F1>' }, { '<Space>d' }, { '<Space>a', 'f' }, { '<Space>a', 'p' }, { '<CR>' }, { 'x' }, { '<Up>' }, { ':w<CR>' },
  { '<Space>j' }, { '<Space>j', 's' }, { '<Space>u' },
}
local function tour()
  local step = TOUR[B.tour]
  if step and #step > 0 then return send(table.remove(step, 1)) end
  B.tour = B.tour + 1
  if TOUR[B.tour] then return send(table.remove(TOUR[B.tour], 1)) end
  B.phase = 'end'
end

local function ending()
  Sv.save()
  local saved = U.json_read(Sv.dir .. '/progress.json')
  if not saved or saved.name ~= Sv.S.name then return fail('the save file did not survive') end
  local S = Sv.S
  for _, z in ipairs(D.zones) do
    if mine(z) then
      local st = G.zone_stats(z)
      out(('%-18s stars %d/%d  shards %d/%d'):format(z.name, st.stars, st.max, st.got, st.shards))
      if st.got < st.shards then note(('%s: %d shards never picked up'):format(z.id, st.shards - st.got)) end
      for _, c in ipairs(z.challenges) do
        if not S.done[c.id] then note('challenge never played: ' .. c.id) end
      end
      for _, g in ipairs(z.gems or {}) do
        if not S.gems[g.id] then note('gem never earned: ' .. g.id) end
      end
    end
  end
  out(('xp %d  level %d  gems %d  pets %d  badges %d  keys %d  ticks %d'):format(S.xp, Sv.level(S.xp), U.count(S.gems),
    U.count(S.pets), U.count(S.badges), U.count(S.keys), B.ticks))
  if S.flags.journal then
    out(('journal: %d commits, %d saves asked for by the limit'):format(J.commits, B.capped or 0))
    if J.unsaved() >= J.CAP then note('more pages uncommitted than the limit allows') end
    if vim.env.VIMSY_CAP and not B.capped then note('the limit on uncommitted pages never came up') end
  end
  local bad = #unmet() > 0 or #B.notes > 0
  if #unmet() > 0 then out('goals not met: ' .. vim.inspect(unmet())) end
  out(bad and 'BOT DONE WITH NOTES' or 'BOT OK')
  finish(bad and 1 or 0, 'see the notes')
end

local function tick()
  B.ticks = B.ticks + 1
  if vim.v.errmsg ~= '' then return fail('error: ' .. vim.v.errmsg) end
  if api.nvim_get_mode().blocking or fn.getchar(1) ~= 0 then return end
  local S = Sv.S
  local f = top()
  local kind = f and f.s.kind
  local sig = table.concat({ S.xp, U.count(S.done), U.count(S.flags), U.count(S.keys), W.room and W.room.id or '', W.r or 0, W.c or 0,
    kind or '', P.cur and P.cur.ch.id or '', B.phase, B.tour, B.swept, P.runs or 0 }, '|')
  B.still = sig == B.sig and B.still + 1 or 0
  B.sig = sig
  if B.still > (tonumber(vim.env.BOT_PATIENCE) or 15000) then return fail('stuck: nothing changes') end
  if B.ticks > 400000 then return fail('took too long') end
  local goal = G.goal()
  if goal ~= B.goal then
    B.goal = goal
    out(('[%6d] %s | %s'):format(B.ticks, W.room and W.room.id or '-', tostring(goal)))
  end
  if W.room and not W.trial and B.at ~= W.room.id then
    B.at = W.room.id
    B.visits[B.at] = (B.visits[B.at] or 0) + 1
    -- Room after room with nothing gained: what the goal needs cannot be reached.
    local gained = table.concat({ S.xp, U.count(S.done), U.count(S.flags), U.count(S.keys) }, '|')
    B.wander = gained == B.gained and (B.wander or 0) + 1 or 0
    B.gained = gained
    if B.phase == 'play' and B.wander > 2 * #rooms() + 4 then
      return fail('wandering: goals remain that nothing reachable leads to: ' .. vim.inspect(unmet()))
    end
  end

  if kind == 'title' then
    send('<CR>')
  elseif kind == 'ask' then
    send('Bot<CR>')
  elseif kind == 'say' or kind == 'card' then
    send('<CR>')
  elseif kind == 'quiz' then
    send(tostring(P.cur.q.answer))
  elseif B.phase == 'tour' and (kind == 'panel' or kind == 'menu') and TOUR[B.tour] and #TOUR[B.tour] > 0 then
    send(table.remove(TOUR[B.tour], 1))
  elseif kind == 'menu' then
    send('<Esc>')
  elseif kind == 'panel' and B.sail then
    -- The island's row of the map, then `Travel here` on its page.
    for row, a in pairs(f.at or {}) do
      if a == 'go' or (type(a) == 'table' and a.id == B.sail) then
        api.nvim_win_set_cursor(f.win, { row, 0 })
        if a == 'go' then B.sail = nil end
        return send('<CR>')
      end
    end
    fail('the map has no way to ' .. B.sail)
  elseif kind == 'panel' then
    send(B.panel or 'q')
    B.panel = nil
  elseif api.nvim_get_mode().mode == 'c' then
    return
  elseif P.cur and P.cur.ch.type ~= 'trial' then
    challenge(P.cur)
  elseif W.trial then
    if f == W.f then trial() end
  elseif W.f and f == W.f then
    if ONLY and not B.warped then
      B.warped = true
      return warp()
    end
    -- A warp pays no rewards: a zone that works in the journal gets one from the mission that starts it.
    if ONLY and not B.journal and not S.flags.journal and ONLY ~= D.challenge['grove.journal'].zone then
      B.journal = true
      for _, c in ipairs(D.zone[ONLY].challenges) do
        if c.at == 'journal' then
          S.done['grove.journal'] = nil
          return P.start('grove.journal', W.refresh)
        end
      end
    end
    if UNTIL and W.ok(UNTIL) then
      Sv.save()
      out('BOT STOPPED: ' .. UNTIL)
      return finish(0)
    end
    if (B.phase == 'play' or B.phase == 'sweep') and follow() then return end
    if B.phase == 'play' then
      if #unmet() == 0 then B.phase = 'sweep' else explore() end
    elseif B.phase == 'sweep' then
      sweep()
    elseif B.phase == 'tour' then
      tour()
    else
      ending()
    end
  end
end

local timer = vim.uv.new_timer()
local function arm()
  timer:start(MS, 0, vim.schedule_wrap(function()
    local ok, err = xpcall(tick, debug.traceback)
    if not ok then return fail(err) end
    if not stopped then arm() end
  end))
end
arm()
