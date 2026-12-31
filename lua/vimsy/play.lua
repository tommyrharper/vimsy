-- Challenges: quiz, trial, edit, code, shell. Each ends in P.finish or P.leave.
local api, fn = vim.api, vim.fn
local U, ui, Sv = require('vimsy.util'), require('vimsy.ui'), require('vimsy.save')
local D, W, J = require('vimsy.data'), require('vimsy.world'), require('vimsy.journal')
local P = {}
local ns = api.nvim_create_namespace('vimsy_play')

-- A `ran` pattern may name the player's own server: {{user}}, {{box}}.
local function pat(p)
  return (p:gsub('{{%l+}}', function(k) return (U.fill(k):gsub('%p', '%%%0')) end))
end

-- By its table: also for a challenge the game makes itself, like saving the journal.
function P.run(ch, done)
  P.cur = { ch = ch, done = done or function() end, hints = 0, t0 = os.time() }
  if ch.type ~= 'quiz' and ch.type ~= 'trial' then
    W.hide()
    if ui.toastf then ui.toastf.close() end
  end
  -- A module's challenge that cannot even start must not take the game down with it.
  local ok, err = pcall(P[ch.type] or error, ch, P.cur)
  if not ok and P.cur and P.cur.ch == ch then
    W.trial = nil
    if P.sc and not P.sc.gone then pcall(P.sc.close) end
    P.leave()
    ui.toast('This challenge is broken: ' .. tostring(err):gsub('^.-:%d+: ', ''), 'VimsyBad')
  end
end

function P.start(id, done)
  local ch = D.challenge[id]
  if not ch then
    ui.toast('This one is not built yet.', 'VimsyDim')
    return done and done()
  end
  -- A new challenge waits while the journal is full of pages not committed.
  if not Sv.S.done[id] and J.full() then
    return J.ask(function(ok)
      if ok then return P.run(ch, done) end
      if done then done() end
    end)
  end
  P.run(ch, done)
end

local function clock(cur)
  local st = Sv.S.stats
  st.secs = (st.secs or 0) + os.time() - cur.t0
end

function P.finish(res, facts)
  local cur = P.cur
  P.cur = nil
  clock(cur)
  res.hints = cur.hints
  local ch = cur.ch
  if ch.type == 'shell' then
    J.settle()
    W.reload()
  end
  if ch.plain then
    Sv.save()
    W.show()
    return cur.done()
  end
  local news = Sv.complete(ch, res)
  W.show()
  require('vimsy').news(news, cur.done, { stars = res.stars, name = ch.name or 'Solved!', facts = facts,
    again = cur.again and res.stars < 3 and function() P.start(ch.id, cur.done) end })
  require('vimsy.net').sync()
end

function P.leave()
  local cur = P.cur
  if not cur then return end
  P.cur = nil
  clock(cur)
  if cur.ch.type == 'shell' then
    J.settle()
    W.reload()
  end
  Sv.save()
  W.show()
  cur.done()
end

-- The next rung of the hint ladder; the last one repeats.
function P.hint()
  local cur = P.cur
  local hints = cur.ch.hints or (cur.ch.hint and { cur.ch.hint }) or {}
  if #hints == 0 then return 'No hints for this one. You can do it!' end
  cur.hints = math.min(cur.hints + 1, #hints)
  Sv.S.stats.hints = (Sv.S.stats.hints or 0) + 1
  return hints[cur.hints], cur.hints == #hints
end

local function by_hints(n) return n == 0 and 3 or n == 1 and 2 or 1 end

local function indent(lines, pad)
  local out = {}
  for _, l in ipairs(lines) do
    local row = U.segs(l)
    table.insert(row, 1, { pad or '  ' })
    out[#out + 1] = row
  end
  return out
end

-- A macro still recording would go on to record the walk across the map.
local function unrecord()
  if fn.reg_recording() ~= '' then vim.cmd('normal! q') end
end

-- Several floats that live and die together.
local function screen()
  local sc = { fs = {} }
  P.sc = sc
  function sc.add(s)
    local f = ui.open(s)
    sc.fs[#sc.fs + 1] = f
    return f
  end
  function sc.close()
    sc.gone = true
    vim.o.showmode = true
    vim.cmd('stopinsert')
    unrecord()
    for _, f in ipairs(sc.fs) do
      f.s.closed = nil
      f.close()
    end
  end
  return sc
end

---------------------------------------------------------------- quiz

function P.quiz(ch, cur)
  local qs = ch.qs or { ch }
  local qi, wrong = 1, 0
  local ask
  local function answered()
    qi = qi + 1
    if qi <= #qs then return ask() end
    P.finish({ stars = wrong == 0 and 3 or wrong <= #qs and 2 or 1 })
  end
  function ask()
    local q = qs[qi]
    local sel, tried, right = 1, {}, false
    local width = 60
    local first
    local function lines()
      local out = { '' }
      vim.list_extend(out, indent(U.rich(q.ask, width - 4, 'VimsyText')))
      out[#out + 1] = ''
      first = #out
      for i, opt in ipairs(q.options) do
        local hl = tried[i] and 'VimsyFaint' or i == sel and 'VimsySel' or 'VimsyText'
        out[#out + 1] = { { '  ' }, { tried[i] and ' x ' or (' %d '):format(i), tried[i] and 'VimsyFaint' or 'VimsyCap' },
          { ' ' .. U.plain(opt) .. ' ', hl } }
      end
      out[#out + 1] = ''
      return out
    end
    local function pick(i, f)
      if not q.options[i] or tried[i] then return end
      if i == q.answer then
        right = true
        return f.close()
      end
      tried[i], wrong = true, wrong + 1
      for n = 1, #q.options do
        local j = (i + n - 1) % #q.options + 1
        if not tried[j] then
          sel = j
          break
        end
      end
      ui.toast('Not that one. Try again!', 'VimsyBad')
      ui.put(f.buf, lines())
      f.caret({ first + sel, 3 })
    end
    cur.q = q
    ui.modal({
      kind = 'quiz', title = (ch.name or 'Quiz') .. (#qs > 1 and (' %d/%d'):format(qi, #qs) or ''), title_pos = 'center',
      footer = 'j k choose · Enter', lines = lines(), geom = ui.mid(width, #lines()), cursor = { first + 1, 3 },
      key = function(k, f)
        if k == 'j' or k == 'k' or k == '<Down>' or k == '<Up>' or k == '<Tab>' then
          local step = (k == 'j' or k == '<Down>' or k == '<Tab>') and 1 or -1
          for _ = 1, #q.options do
            sel = (sel - 1 + step) % #q.options + 1
            if not tried[sel] then break end
          end
          ui.put(f.buf, lines())
          f.caret({ first + sel, 3 })
        elseif k == '<CR>' or k == '<Space>' then
          pick(sel, f)
        elseif k:match('^%d$') then
          pick(tonumber(k), f)
        elseif k == '<Esc>' or k == 'q' then
          f.close()
        end
      end,
      closed = function()
        if not right then return P.leave() end
        if q.why then ui.say(q.why, { who = q.who or ch.who or 'bit', done = answered }) else answered() end
      end,
    })
  end
  ask()
end

---------------------------------------------------------------- trial

function P.trial(ch, cur)
  cur.back = { W.room.id, { W.r, W.c } }
  cur.again = true
  W.trial, W.taken, W.used = ch, {}, 0
  if not W.enter({ id = ch.id, name = ch.name, map = ch.map, things = ch.things, keys = ch.keys }) then error('its map cannot be drawn') end
  if not ch.par then ch.par = ch.solve and P.keycount(ch.solve) or W.solve({ counts = ch.counts }) or 99 end
  W.refresh()
  if ch.brief and not Sv.S.done[ch.id] then W.say(ch.brief, { who = ch.who or 'bit' }) end
end

local function untrial()
  local back = P.cur.back
  W.trial = nil
  W.enter(back[1], nil, back[2])
end

function P.trial_done()
  local used, par = W.used, W.trial.par
  untrial()
  P.finish({ stars = used <= par and 3 or used <= math.floor(par * 1.5) + 1 and 2 or 1, keys = used },
    { ('%d keys · par %d'):format(used, par) })
end

function P.trial_quit()
  untrial()
  P.leave()
end

function P.trial_again()
  local cur = P.cur
  W.taken, W.used = {}, 0
  W.enter(W.room)
  W.refresh()
  return cur
end

---------------------------------------------------------------- edit

local function keycount(s)
  local n = 0
  s = s:gsub('<%a[%w%-]*>', function()
    n = n + 1
    return ''
  end)
  return n + fn.strchars(s)
end
P.keycount = keycount

local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do
    if a[i]:gsub('%s+$', '') ~= b[i]:gsub('%s+$', '') then return false end
  end
  return true
end

local function scratch(lines, ft)
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  local ul = vim.bo[buf].undolevels
  vim.bo[buf].undolevels = -1
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].undolevels = ul
  if ft then vim.bo[buf].filetype = ft end
  return buf
end

-- Counts the keys typed into `win` until the returned function is called.
local function count_keys(win, each)
  local id = api.nvim_create_namespace('')
  vim.on_key(function(_, typed)
    if typed and typed ~= '' and api.nvim_get_current_win() == win then
      local keys = fn.keytrans(typed)
      each(keycount(keys), keys)
    end
  end, id)
  return function() vim.on_key(nil, id) end
end

function P.edit(ch, cur)
  cur.again = true
  local par = ch.par or keycount(ch.solve or '')
  local used, sc, fin = 0, screen(), false
  local brief = indent(U.rich(ch.brief or '', math.min(ui.stage().w - 2, 96) - 6, 'VimsyText'), ' ')
  local bh = #brief
  local function lay()
    local s = ui.stage()
    local w = math.min(s.w - 2, 96)
    local col, left = s.col + math.floor((s.w - w) / 2), math.floor((w - 4) / 2)
    local h = math.min(s.h - bh - 4, math.max(#ch.start, #ch.goal) + 3)
    -- Centred, but high enough to leave the seven rows a dialog takes, when there is room.
    local free = s.h - h - bh - 4
    local row = s.row + math.max(0, math.min(math.floor(free / 2), free - 7))
    return { top = { row = row, col = col, width = w - 2, height = bh },
      a = { row = row + bh + 2, col = col, width = left, height = h },
      b = { row = row + bh + 2, col = col + left + 2, width = w - 4 - left, height = h } }
  end
  local top = sc.add({ title = ch.name, title_pos = 'center', geom = function() return lay().top end })
  ui.put(top.buf, brief)
  local goalf = sc.add({ title = 'make it this', footer = ' ', geom = function() return lay().b end })
  local buf = scratch(ch.start, ch.ft)
  local stop
  local function leave()
    if fin then return end
    fin = true
    stop()
    sc.close()
    P.leave()
  end
  local work = sc.add({ buf = buf, enter = true, title = 'your text', footer = ' ', geom = function() return lay().a end, closed = leave })
  vim.wo[work.win].number = ch.nu or false
  vim.wo[goalf.win].number = ch.nu or false
  -- A text taller than its pane scrolls, and the goal follows it.
  vim.wo[work.win].scrollbind, vim.wo[goalf.win].scrollbind = true, true
  local function foot() work.label(nil, ('keys %d · par %d · Space menu'):format(used, par)) end
  -- ch.must: keys the puzzle is about. What was typed outside insert mode is kept to look for them.
  local typed, nagged = '', false
  local fresh = 0 -- letters typed since insert mode or a command line began
  local check
  stop = count_keys(work.win, function(n, keys)
    local ins, cmd = fn.mode():find('^i'), fn.mode() == 'c'
    if not ins and not cmd then fresh = 0 end
    if (ins or cmd) and keys == '<BS>' and fresh > 0 then
      -- A typo wiped with Backspace is free: stars are for clever commands, not for perfect typing.
      fresh, used, n = fresh - 1, used - 1, 0
      if cmd then typed = typed:match('^(.*)<%a[^<>]*>$') or typed:match('^(.*)[%z\1-\127\194-\244][\128-\191]*$') or typed end
    else
      if ins or cmd then fresh = fresh + n end
      used = used + n
      if not ins then typed = typed .. keys end
    end
    Sv.S.stats.keys = (Sv.S.stats.keys or 0) + n
    vim.schedule(function()
      if fin then return end
      foot()
      -- A key that moves the view changes no text, and may be the very key the puzzle wants.
      if not ins then check() end
    end)
  end)
  local function missing()
    for _, k in ipairs(ch.must or {}) do
      if not typed:find(fn.keytrans(vim.keycode(k)), 1, true) then return (k:gsub('<[Cc]%-(.)>', 'Ctrl-%1')) end
    end
  end
  function check()
    if fin or not api.nvim_buf_is_valid(buf) then return end -- `:q` wipes it before `leave` runs
    local now, goal, out, ok = api.nvim_buf_get_lines(buf, 0, -1, false), ch.goal, {}, 0
    for i, g in ipairs(goal) do
      local hit = now[i] and now[i]:gsub('%s+$', '') == g:gsub('%s+$', '')
      ok = ok + (hit and 1 or 0)
      out[i] = { { g, hit and 'VimsyGood' or 'VimsyText' } }
    end
    ui.put(goalf.buf, out)
    goalf.label(nil, ('%d of %d lines match'):format(ok, #goal))
    local want = same(now, goal) and fn.mode() == 'n' and missing()
    if want and used > 0 and not nagged then ui.toast(('It matches! But this one is about `%s`. Use it to finish.'):format(want)) end
    nagged = want ~= nil and want ~= false
    if same(now, goal) and fn.mode() == 'n' and not want then
      fin = true
      stop()
      U.after(350, function()
        sc.close()
        P.finish({ stars = used <= par and 3 or used <= math.floor(par * 1.6) + 2 and 2 or 1, keys = used },
          { ('%d keys · par %d'):format(used, par) })
      end)
    end
  end
  api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'InsertLeave', 'ModeChanged' }, { buffer = buf, callback = function() vim.schedule(check) end })
  local function reset()
    vim.cmd('stopinsert')
    unrecord()
    api.nvim_buf_set_lines(buf, 0, -1, false, ch.start)
    used, typed = 0, ''
    pcall(api.nvim_win_set_cursor, work.win, ch.cursor or { 1, 0 })
    foot()
    check()
  end
  ui.guard(buf, function()
    used = math.max(0, used - 1) -- the Space that opened this menu is free
    foot()
    ui.menu(ch.name, {
      { 'h', 'Hint', function() ui.say((P.hint()), { who = ch.who or 'bit' }) end },
      { 'r', 'Start over', reset },
      { 'q', 'Leave', leave },
    })
  end)
  for _, k in ipairs(ch.deny or {}) do
    vim.keymap.set({ 'n', 'x' }, k, function() ui.toast(('No `%s` this time. There is a smarter key!'):format(k)) end, { buffer = buf, nowait = true })
  end
  if not ch.macro then vim.keymap.set('n', 'q', '<Nop>', { buffer = buf, nowait = true }) end
  pcall(api.nvim_win_set_cursor, work.win, ch.cursor or { 1, 0 })
  foot()
  check()
  P.screen = { buf = buf, win = work.win }
end

---------------------------------------------------------------- code

local py
local function python()
  if py == nil then
    py = false
    for _, c in ipairs({ 'python3', 'python' }) do
      if fn.executable(c) == 1 and vim.trim(fn.system({ c, '-c', 'import sys; print(sys.version_info[0])' })) == '3' then
        py = c
        break
      end
    end
  end
  return py
end
P.python = python

-- The program a puzzle needs is not on this computer: say so, and how to get it.
local function missing(tool, cur)
  P.cur = nil
  W.show()
  ui.say(('This one needs `%s`, and I cannot find it on this computer. On a Mac, quit with `:q` and type:\n  xcode-select --install\nthen come back!'):format(tool),
    { who = 'bit', done = cur.done })
end

-- Whether a program drew something: four rows or more, with more ink than letters and digits.
local function drawing(text)
  local _, rows = text:gsub('\n', '')
  local _, ink = text:gsub('%S', '')
  local _, words = text:gsub('%w', '')
  return rows >= 4 and words * 2 < ink
end

function P.code_path(id) return U.home .. '/code/' .. id:gsub('[^%w]', '_') .. '.py' end

function P.code(ch, cur)
  if not python() then return missing('python3', cur) end
  local path = P.code_path(ch.id)
  if not vim.uv.fs_stat(path) then U.write(path, table.concat(ch.start or { '' }, '\n') .. '\n') end
  local sc, fin, running, shown = screen(), false, false, false
  local rows = 0 -- what the last run has to show: the output pane grows for it, the editor keeps seven rows
  local function lay()
    local s = ui.stage()
    local w = math.min(s.w - 2, 98)
    local col, bw = s.col + math.floor((s.w - w) / 2), math.max(30, math.floor(w * 0.38))
    local oh = math.max(5, math.floor((s.h - 4) * 0.3), math.min(rows, s.h - 11))
    return { brief = { row = s.row, col = col, width = bw, height = s.h - 2 },
      edit = { row = s.row, col = col + bw + 2, width = w - 4 - bw, height = s.h - 4 - oh },
      out = { row = s.row + s.h - oh - 2, col = col + bw + 2, width = w - 4 - bw, height = oh } }
  end
  local brieff = sc.add({ title = ch.name, title_pos = 'center', geom = function() return lay().brief end })
  ui.put(brieff.buf, indent(U.rich(ch.brief or '', lay().brief.width - 2, 'VimsyText'), ' '))
  local outf = sc.add({ title = 'output', footer = ':w runs your code', geom = function() return lay().out end })
  local buf = fn.bufadd(path)
  fn.bufload(buf)
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].buflisted = false
  vim.bo[buf].filetype = 'python'
  local function leave()
    if fin then return end
    fin = true
    sc.close()
    P.leave()
  end
  local work = sc.add({ buf = buf, enter = true, title = fn.fnamemodify(path, ':t'), footer = 'Space menu', geom = function() return lay().edit end, closed = leave })
  -- So that `:w` names the file, not the whole path to it.
  api.nvim_win_call(work.win, function() vim.cmd.lcd(fn.fnameescape(fn.fnamemodify(path, ':h'))) end)
  vim.wo[work.win].number = true
  vim.wo[work.win].winhighlight = vim.wo[work.win].winhighlight .. ',LineNr:VimsyFaint'
  local function out(lines) ui.put(outf.buf, lines) end
  out({ '', { { ' Write your code, then type ', 'VimsyDim' }, { ':w', 'VimsyKey' }, { ' and Enter.', 'VimsyDim' } } })

  local function show(r)
    local w, L = lay().out.width - 2, {}
    local function add(text, hl, pad)
      for _, l in ipairs(indent(U.rich(text, w - #(pad or ' '), hl), pad or ' ')) do L[#L + 1] = l end
    end
    if r.error then
      L[#L + 1] = { { ' ✗ ' .. r.error.kind .. (r.error.line and (' on line ' .. r.error.line) or ''), 'VimsyBad' } }
      add(r.error.msg, 'VimsyText', '   ')
      if r.error.tip then add(r.error.tip, 'VimsyGold', '   ') end
    end
    for _, t in ipairs(r.tests or {}) do
      -- As it is, not as markup: a star or a space too many may be the very mistake.
      local function raw(text, hl)
        for i = 0, fn.strchars(text) - 1, w - 3 do L[#L + 1] = { { '   ' .. fn.strcharpart(text, i, w - 3), hl or 'VimsyDim' } } end
      end
      local top = #L + 1
      raw(t.say, t.ok and 'VimsyGood' or 'VimsyText')
      L[top] = { { t.ok and ' ✓ ' or ' ✗ ', t.ok and 'VimsyGood' or 'VimsyBad' }, { L[top][1][1]:sub(4), L[top][1][2] } }
      if not t.ok and t.want then
        raw('wanted: ' .. t.want)
        raw('got:    ' .. (t.got or ''))
        if t.printed then raw('printed: ' .. t.printed:gsub('\n', ' / ')) end
      end
    end
    -- The verdict is never pushed out of sight: what the program printed is cut to the rows left above it.
    local printed = r.out and r.out ~= '' and vim.split(r.out:gsub('\n$', ''), '\n') or {}
    local keep = math.max(2, ui.stage().h - 11 - #L)
    local head = {}
    for i = 1, #printed > keep and keep - 1 or #printed do head[i] = { { ' ' .. printed[i], 'VimsyCode' } } end
    if #printed > keep then head[keep] = { { (' ... and %d more lines'):format(#printed - keep + 1), 'VimsyDim' } } end
    L = vim.list_extend(head, L)
    rows = #L
    work.place()
    outf.place()
    -- A file that fits is shown whole, whatever the pane's new height did to the view.
    if api.nvim_buf_line_count(buf) <= api.nvim_win_get_height(work.win) then
      api.nvim_win_call(work.win, function() fn.winrestview({ topline = 1 }) end)
    end
    out(L)
    pcall(api.nvim_win_set_cursor, outf.win, { 1, 0 })
    outf.label(nil, r.ok and 'all green!' or ':w runs your code')
  end

  local function run()
    if running or fin then return end
    running = true
    Sv.S.stats.runs = (Sv.S.stats.runs or 0) + 1
    local spec = U.home .. '/code/.spec.json'
    U.json_write(spec, { file = path, checks = ch.check and (ch.check.kind and { ch.check } or ch.check) or {}, stdin = ch.stdin, limit = ch.limit or 4 })
    vim.system({ python(), U.root .. '/runner.py', spec }, { text = true, timeout = 10000 }, vim.schedule_wrap(function(res)
      running = false
      if fin then return end
      local ok, r = pcall(vim.json.decode, res.stdout or '', { luanil = { object = true, array = true } })
      if not ok or type(r) ~= 'table' then
        r = { error = { kind = 'Stuck', msg = 'Your program did not finish.', tip = 'Is there a loop that never ends?' } }
      end
      P.last, P.runs = r, (P.runs or 0) + 1
      show(r)
      if r.ok then
        fin = true
        U.after(900, function()
          local function go()
            sc.close()
            P.finish({ stars = shown and 1 or by_hints(cur.hints) })
          end
          if U.test or not drawing(r.out or '') then return go() end
          local rows, wide = vim.split((r.out:gsub('%s+$', '')), '\n'), 0
          for _, l in ipairs(rows) do wide = math.max(wide, U.w(l)) end
          local width = math.max(wide, U.w(ch.name)) + 6
          local L = { '' }
          for _, l in ipairs(rows) do L[#L + 1] = { { (' '):rep(math.floor((width - wide) / 2)) .. l, 'VimsyGold' } } end
          L[#L + 1] = ''
          ui.panel(ch.name, L, { width = width, footer = 'Enter', done = go })
        end)
      end
    end))
  end
  api.nvim_create_autocmd('BufWritePost', { buffer = buf, callback = run })

  local function hint()
    local text, last = P.hint()
    cur.last_hint = last
    ui.say(text, { who = ch.who or 'ada' })
  end
  ui.guard(buf, function()
    local items = {
      { 'h', 'Hint', hint },
      { 'r', 'Start over', function()
        api.nvim_buf_set_lines(buf, 0, -1, false, ch.start or { '' })
        ui.toast('Back to the start. `u` brings your code back.')
      end },
      { 'm', 'Ask a mentor', function() require('vimsy.net').mentor(ch, api.nvim_buf_get_lines(buf, 0, -1, false), P.last) end },
      { 'q', 'Leave', leave },
    }
    if cur.last_hint and ch.solution then
      table.insert(items, 2, { 's', 'Show answer', function()
        shown = true
        local L = { '', { { '  One way to do it. Type it yourself: that is how it sticks.', 'VimsyDim' } }, '' }
        for _, l in ipairs(ch.solution) do L[#L + 1] = { { '  ' .. l, 'VimsyCode' } } end
        L[#L + 1] = ''
        ui.panel('An answer', L, { width = 64 })
      end })
    end
    ui.menu(ch.name, items)
  end)
  vim.keymap.set('n', 'q', '<Nop>', { buffer = buf, nowait = true })
  pcall(api.nvim_win_set_cursor, work.win, { api.nvim_buf_line_count(buf), 0 })
  P.screen = { buf = buf, win = work.win, run = run }
end

---------------------------------------------------------------- shell

local function term(buf, cmd, o)
  return api.nvim_buf_call(buf, function()
    if fn.has('nvim-0.11') == 1 then
      o.term = true
      return fn.jobstart(cmd, o)
    end
    return fn.termopen(cmd, o)
  end)
end

function P.shell(ch, cur)
  -- Run, not just looked up: on a Mac without the developer tools, git and python3 are stubs that only fail.
  for _, tool in ipairs(ch.needs or {}) do
    local ok, job = pcall(vim.system, { tool, tool == 'ssh' and '-V' or '--version' })
    if not ok or job:wait(8000).code ~= 0 then return missing(tool, cur) end
  end
  Sv.save() -- what she finds in her journal is how things stand
  local id = ch.id:gsub('[^%w]', '_')
  local box, ctl = U.home .. '/sandbox/' .. id, U.home .. '/ctl/' .. id
  for _, d in ipairs({ box, ctl }) do
    fn.delete(d, 'rf')
    fn.mkdir(d, 'p')
  end
  for path, body in pairs(ch.files or {}) do
    if path:sub(-1) == '/' then
      fn.mkdir(box .. '/' .. path, 'p')
    else
      U.write(box .. '/' .. path, U.fill(type(body) == 'table' and table.concat(body, '\n') .. '\n' or body))
    end
  end
  for _, path in ipairs(ch.exec or {}) do fn.setfperm(box .. '/' .. path, 'rwxr-xr-x') end
  -- A `real` one checks its goals in the real home folder, and never fills it. `at` names a folder
  -- of the game's own to start and check in, such as the journal.
  local home = ch.real and vim.env.HOME or box
  local base = ch.at and U.home .. '/' .. ch.at or home
  fn.mkdir(base, 'p')
  -- For a module's missions: where its own folder is, to copy what it brought.
  local zone = D.zone[ch.zone or '']
  local places = { HOME = home, VIMSY_HOME = U.home, VIMSY_ROOT = U.root, VIMSY_MODULE = zone and zone.dir or '' }
  -- On the island, vim and git read no settings of the real computer.
  if not ch.real then
    for k, d in pairs({ XDG_CONFIG_HOME = '/.config', XDG_DATA_HOME = '/.local/share', XDG_STATE_HOME = '/.local/state', XDG_CACHE_HOME = '/.cache' }) do
      places[k] = box .. d
    end
  end
  if ch.setup then vim.system({ 'bash', '-c', U.fill(ch.setup) }, { cwd = box, env = places }):wait() end
  local goals = ch.goals or {}
  -- The word an `answer` goal waits for. One that comes from a file may change while the mission runs.
  local function want(g)
    if type(g.answer) ~= 'table' then return U.fill(tostring(g.answer)):lower() end
    local word = vim.trim(U.read(base .. '/' .. g.answer.file) or ''):lower()
    return word ~= '' and word or nil
  end
  local expected
  local function expect()
    local words = {}
    for _, g in ipairs(goals) do
      if g.answer then words[#words + 1] = want(g) end
    end
    if vim.deep_equal(words, expected) then return end
    expected = words
    U.write(ctl .. '/expect', table.concat(vim.tbl_map(function(w) return vim.trim(fn.system({ 'cksum' }, w)) end, words), '\n') .. '\n')
  end
  expect()
  U.write(ctl .. '/hints', U.fill(table.concat(ch.hints or { 'No hints for this one. You can do it!' }, '\n')) .. '\n')

  local sc, fin, met = screen(), false, {}
  local brief = indent(U.rich(ch.brief or '', math.min(ui.stage().w - 2, 96) - 6, 'VimsyText'), ' ')
  local bh = #brief + #goals
  local function lay()
    local s = ui.stage()
    local w = math.min(s.w - 2, 96)
    local col = s.col + math.floor((s.w - w) / 2)
    return { top = { row = s.row, col = col, width = w - 2, height = bh },
      term = { row = s.row + bh + 2, col = col, width = w - 2, height = s.h - bh - 4 } }
  end
  local top = sc.add({ title = ch.name, title_pos = 'center', geom = function() return lay().top end })
  local function draw()
    local L, cur_goal = vim.list_extend({}, brief), true
    for i, g in ipairs(goals) do
      local hl = met[i] and 'VimsyGood' or cur_goal and 'VimsyText' or 'VimsyDim'
      local row = U.segs(U.rich(g.say or '', 200, hl)[1])
      table.insert(row, 1, { met[i] and ' ✓ ' or cur_goal and ' ▸ ' or '   ', met[i] and 'VimsyGood' or 'VimsyGold' })
      L[#L + 1] = row
      if not met[i] then cur_goal = false end
    end
    ui.put(top.buf, L)
  end
  draw()

  local buf = api.nvim_create_buf(false, true)
  local job, timer
  local function stop()
    if timer then
      timer:stop()
      timer:close()
      timer = nil
    end
    if job then pcall(fn.jobstop, job) end
  end
  local function leave()
    if fin then return end
    fin = true
    stop()
    sc.close()
    P.leave()
  end
  vim.o.showmode = false -- no "-- TERMINAL --" under a shell
  local tf = sc.add({ buf = buf, enter = true, title = 'terminal', footer = 'type hint for help · exit to leave',
    geom = function() return lay().term end, closed = leave })
  -- --norc keeps the system's bashrc and its banners out; the first prompt loads ours.
  local env = { VIMSY_CTL = ctl, VIMSY_BOX = box, VIMSY_NAME = (Sv.S.name or 'you'):lower():gsub('[^%w]', ''), VIMSY_FREE = ch.free and '1' or '',
    VIMSY_NVIM = vim.v.progpath, VIMSY_RC = U.root .. '/shell/rc.bash', PROMPT_COMMAND = '. "$VIMSY_RC"',
    BASH_SILENCE_DEPRECATION_WARNING = '1', TERM = 'xterm-256color', VIMSY_HOME = U.home, VIMSY_ROOT = U.root,
    VIMSY_MODULE = places.VIMSY_MODULE, HOME = home, VIMSY_OWN = ch.own and base or '',
    -- A first branch called main, with no word from git about the name. No commit signed with a name
    -- git made up from the computer's. No pager to get stuck in.
    GIT_CONFIG_COUNT = '2', GIT_CONFIG_KEY_0 = 'init.defaultBranch', GIT_CONFIG_VALUE_0 = 'main',
    GIT_CONFIG_KEY_1 = 'user.useConfigOnly', GIT_CONFIG_VALUE_1 = 'true', GIT_PAGER = 'cat',
    -- A folder of the game that lost its .git must not answer for a repository above ~/.vimsy.
    GIT_CEILING_DIRECTORIES = ch.at and U.home or nil }
  env = vim.tbl_extend('keep', env, places)
  job = term(buf, { 'bash', '--noprofile', '--norc', '-i' },
    { cwd = base, env = env, on_exit = function() vim.schedule(leave) end })
  vim.bo[buf].bufhidden = 'wipe'
  -- A shell is always typed into. TermLeave: opened in the breath that closed another terminal (a save
  -- before a mission), Neovim drops the startinsert below as that one ends.
  api.nvim_create_autocmd({ 'WinEnter', 'BufEnter', 'TermLeave' }, { buffer = buf, callback = function()
    vim.schedule(function()
      if not fin and api.nvim_get_current_buf() == buf then vim.cmd('startinsert') end
    end)
  end })
  vim.cmd('startinsert')

  local seen, logged, busy = 0, -1, false
  local function check()
    if fin or busy then return end
    expect()
    local log = {}
    for line in (U.read(ctl .. '/log') or ''):gmatch('[^\n]+') do
      local status, cwd, cmd = line:match('^(%d+)\t([^\t]*)\t(.*)$')
      if status then log[#log + 1] = { status = tonumber(status), cwd = cwd, cmd = vim.trim(cmd) } end
    end
    local answers = (U.read(ctl .. '/answers') or ''):lower()
    local changed = false
    -- A `sh` test costs a process: only when a command has ended since the last look.
    local ran = #log ~= logged
    logged = #log
    busy = true
    -- An error in here must not leave `busy` set: the mission could never end.
    pcall(function() for i, g in ipairs(goals) do
      if not met[i] then
        local ok, at = false, nil
        if g.ran then
          for n = seen + 1, #log do
            local s = log[n].status
            if not ok and (g.fail or s == 0 or (g.but and s ~= g.but)) and log[n].cmd:match(pat(g.ran)) then ok, at = true, n end
          end
        elseif g.file then
          local data = U.read(base .. '/' .. g.file)
          ok = data ~= nil and (not g.contains or data:find(g.contains, 1, true) ~= nil)
            and (not g.is or vim.trim(data) == vim.trim(g.is))
            and (not g.lines or #vim.split(vim.trim(data), '\n') == g.lines)
            and (not g.exec or fn.executable(base .. '/' .. g.file) == 1)
        elseif g.dir then
          ok = fn.isdirectory(base .. '/' .. g.dir) == 1
        elseif g.absent then
          ok = fn.getftype(base .. '/' .. g.absent) == ''
        elseif g.cwd then
          local want = vim.uv.fs_realpath(base .. '/' .. g.cwd)
          for n = seen + 1, #log do
            if not ok and want and vim.uv.fs_realpath(log[n].cwd) == want then ok, at = true, n end
          end
        elseif g.answer then
          local word = want(g)
          ok = word ~= nil and ('\n' .. answers):find('\n' .. word .. '\n', 1, true) ~= nil
        elseif g.sh then
          ok = ran and vim.system({ 'bash', '-c', g.sh }, { cwd = base, env = env }):wait().code == 0
        end
        if not ok then break end
        met[i], seen, changed = true, at or seen, true
      end
    end end)
    busy = false
    if fin then return end
    if changed then draw() end
    if met[#goals] then
      fin = true
      cur.hints = tonumber(vim.trim(U.read(ctl .. '/hintn') or '0')) or 0
      -- Long enough to read what the last command printed.
      U.after(3000, function()
        stop()
        sc.close()
        P.finish({ stars = by_hints(cur.hints) })
      end)
    end
  end
  timer = vim.uv.new_timer()
  timer:start(U.test and 30 or 300, U.test and 30 or 300, vim.schedule_wrap(check))
  P.screen = { buf = buf, win = tf.win, job = job, box = box, ctl = ctl, check = check }
end

return P
