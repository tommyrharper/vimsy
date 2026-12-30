-- Windows, colours and the small widgets every screen is built from.
local api = vim.api
local U = require('vimsy.util')
local M = { ns = api.nvim_create_namespace('vimsy'), all = {}, owners = {} }

local P = {
  bg = { '#1a1b26', 234 }, panel = { '#24283b', 236 }, edge = { '#3b4261', 238 },
  text = { '#c0caf5', 189 }, dim = { '#7982a9', 103 }, faint = { '#414868', 239 },
  wall = { '#565f89', 60 }, water = { '#1f4e80', 24 }, pad = { '#3f7f52', 65 },
  pit = { '#3a1f4d', 53 }, step = { '#5d6590', 60 }, bog = { '#3d4a1e', 58 }, log = { '#7a5230', 94 },
  stone = { '#2c3040', 237 },
  cream = { '#f3f7e9', 230 }, tree = { '#5fb37a', 72 }, grass = { '#1d2a24', 235 },
  sand = { '#2c2a22', 235 }, gold = { '#ffc777', 222 }, red = { '#ff757f', 210 },
  green = { '#9ece6a', 149 }, cyan = { '#7dcfff', 117 }, blue = { '#7aa2f7', 111 },
  purple = { '#bb9af7', 141 }, pink = { '#ff9cd6', 218 }, orange = { '#ff9e64', 215 },
  black = { '#16161e', 233 }, white = { '#ffffff', 231 },
}

function M.colors()
  local function hl(name, fg, bg, extra)
    local v = extra or {}
    if fg then v.fg, v.ctermfg = P[fg][1], P[fg][2] end
    if bg then v.bg, v.ctermbg = P[bg][1], P[bg][2] end
    api.nvim_set_hl(0, name, v)
  end
  hl('Normal', 'text', 'bg')
  hl('NormalFloat', 'text', 'bg')
  hl('MsgArea', 'dim', 'bg')
  hl('ModeMsg', 'gold', 'bg', { bold = true })
  hl('VimsyBorder', 'edge', 'bg')
  hl('VimsyTitle', 'gold', 'bg', { bold = true })
  hl('VimsyFooter', 'dim', 'bg')
  hl('VimsyText', 'text')
  hl('VimsyDim', 'dim')
  hl('VimsyFaint', 'faint')
  hl('VimsyKey', 'gold', nil, { bold = true })
  hl('VimsyCap', 'black', 'gold', { bold = true })
  hl('VimsyEm', 'cyan', nil, { bold = true })
  hl('VimsyCode', 'green')
  hl('VimsyGood', 'green', nil, { bold = true })
  hl('VimsyBad', 'red', nil, { bold = true })
  hl('VimsyGold', 'gold', nil, { bold = true })
  hl('VimsyPink', 'pink', nil, { bold = true })
  hl('VimsyPurple', 'purple', nil, { bold = true })
  hl('VimsyBlue', 'blue', nil, { bold = true })
  hl('VimsyOrange', 'orange', nil, { bold = true })
  hl('VimsyCyan', 'cyan', nil, { bold = true })
  hl('VimsySel', 'white', 'edge', { bold = true })
  hl('VimsyHud', 'text', 'panel')
  hl('VimsyHudDim', 'dim', 'panel')
  hl('VimsyHudGold', 'gold', 'panel', { bold = true })
  hl('VimsyHudCyan', 'cyan', 'panel', { bold = true })
  hl('VimsyHudGreen', 'green', 'panel', { bold = true })
  hl('VimsyHudPink', 'pink', 'panel', { bold = true })
  hl('VimsyHudOrange', 'orange', 'panel', { bold = true })
  hl('VimsyWall', 'wall')
  hl('VimsyWater', 'blue', 'water')
  hl('VimsyPad', 'cream', 'pad', { bold = true })
  hl('VimsyPit', 'purple', 'pit')
  hl('VimsyStep', 'cream', 'step', { bold = true })
  hl('VimsyBog', 'green', 'bog')
  hl('VimsyLog', 'cream', 'log', { bold = true })
  hl('VimsyStone', 'dim', 'stone')
  hl('VimsyLabel', 'dim')
  hl('VimsyTree', 'tree')
  hl('VimsyRock', 'dim')
  hl('VimsyGrass', 'tree', 'grass')
  hl('VimsySand', 'gold', 'sand')
  hl('VimsyPlank', 'orange', 'water')
  hl('VimsyShard', 'cyan', nil, { bold = true })
  hl('VimsyExit', 'green', nil, { bold = true })
  hl('VimsyGate', 'orange', nil, { bold = true })
  hl('VimsyNpc', 'black', 'pink', { bold = true })
  hl('VimsySpot', 'black', 'cyan', { bold = true })
  hl('VimsySpotDone', 'black', 'green', { bold = true })
  hl('VimsySign', 'gold', nil, { bold = true })
  hl('VimsyChest', 'black', 'gold', { bold = true })
  hl('VimsyRune', 'black', 'gold', { bold = true })
  hl('VimsyGoal', 'gold', nil, { bold = true })
  hl('VimsyHero', 'black', 'gold', { bold = true })
  hl('VimsyPet', 'pink', nil, { bold = true })
  hl('Search', 'black', 'orange')
  hl('CurSearch', 'black', 'gold')
  hl('IncSearch', 'black', 'gold')
  hl('Visual', nil, 'edge')
  hl('LineNr', 'faint')
  hl('CursorLineNr', 'gold')
  hl('NonText', 'faint')
  hl('EndOfBuffer', 'faint')
  hl('ErrorMsg', 'red')
  hl('WarningMsg', 'orange')
  hl('TermCursor', 'black', 'gold')
  hl('Comment', 'dim')
  hl('String', 'green')
  hl('Constant', 'orange')
  hl('Number', 'orange')
  hl('Boolean', 'orange')
  hl('Statement', 'purple')
  hl('Operator', 'cyan')
  hl('Function', 'blue')
  hl('Identifier', 'text')
  hl('Special', 'cyan')
  hl('PreProc', 'pink')
  hl('Type', 'gold')
  hl('Error', 'red')
  hl('Todo', 'black', 'gold')
  hl('MatchParen', 'gold', 'edge', { bold = true })
  hl('Title', 'gold', nil, { bold = true })
  hl('Directory', 'blue')
  hl('Question', 'green')
  hl('MoreMsg', 'green')
  hl('Pmenu', 'text', 'panel')
  hl('PmenuSel', 'white', 'edge')
  local term = { 'black', 'red', 'green', 'gold', 'blue', 'purple', 'cyan', 'text', 'faint', 'red', 'green', 'gold', 'blue', 'purple', 'cyan', 'white' }
  for i, name in ipairs(term) do vim.g['terminal_color_' .. (i - 1)] = P[name][1] end
end

-- Everything is laid out inside the stage: the middle of the screen, below the HUD.
function M.stage()
  local cols, rows = vim.o.columns, vim.o.lines - 2
  local w, h = math.min(cols, 100), math.min(rows, 34)
  return { row = 1 + math.floor((rows - h) / 2), col = math.floor((cols - w) / 2), w = w, h = h }
end

-- A float of inner size w x h in the middle of the stage, moved down by dy rows.
function M.mid(w, h, dy)
  return function()
    local s = M.stage()
    return { row = s.row + math.max(0, math.floor((s.h - h - 2) / 2)) + (dy or 0),
      col = s.col + math.max(0, math.floor((s.w - w - 2) / 2)), width = w, height = h }
  end
end

-- Lines are strings or lists of {text, hl}.
function M.put(buf, lines)
  local text, marks = {}, {}
  for i, l in ipairs(lines) do
    if type(l) == 'string' then
      text[i] = l
    else
      local s, col = {}, 0
      for _, seg in ipairs(l) do
        s[#s + 1] = seg[1]
        if seg[2] then marks[#marks + 1] = { i - 1, col, col + #seg[1], seg[2] } end
        col = col + #seg[1]
      end
      text[i] = table.concat(s)
    end
  end
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, text)
  vim.bo[buf].modifiable = false
  api.nvim_buf_clear_namespace(buf, M.ns, 0, -1)
  for _, m in ipairs(marks) do
    api.nvim_buf_set_extmark(buf, M.ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
end

function M.center(segs, width)
  if type(segs) == 'string' then segs = { { segs } } end
  local w = 0
  for _, s in ipairs(segs) do w = w + U.w(s[1]) end
  local out = { { string.rep(' ', math.max(0, math.floor((width - w) / 2))) } }
  vim.list_extend(out, segs)
  return out
end

function M.refocus()
  for i = #M.owners, 1, -1 do
    local w = M.owners[i]
    if api.nvim_win_is_valid(w) then
      if api.nvim_get_current_win() ~= w then api.nvim_set_current_win(w) end
      return
    end
    table.remove(M.owners, i)
  end
end

local function forget(f)
  M.all[f.win] = nil
  for i = #M.owners, 1, -1 do
    if M.owners[i] == f.win then table.remove(M.owners, i) end
  end
end

-- s: geom() -> {row, col, width, height}; border, title, footer, enter, z, buf,
-- closed(result): runs once however the window went away, `:q` included.
function M.open(s)
  local buf = s.buf or api.nvim_create_buf(false, true)
  if not s.buf then vim.bo[buf].bufhidden = 'wipe' end
  local f = { buf = buf, s = s }
  local border = s.border == false and 'none' or (s.border or 'rounded')
  local function conf()
    local g = s.geom()
    local c = { relative = 'editor', row = g.row, col = g.col, width = math.max(1, g.width), height = math.max(1, g.height) }
    if border ~= 'none' then
      if f.title then c.title, c.title_pos = ' ' .. f.title .. ' ', s.title_pos or 'left' end
      if f.footer then c.footer, c.footer_pos = ' ' .. f.footer .. ' ', s.footer_pos or 'right' end
    end
    return c
  end
  f.title, f.footer = s.title, s.footer
  local c = conf()
  c.style, c.border, c.zindex, c.focusable = 'minimal', border, s.z or 50, s.enter and true or false
  f.win = api.nvim_open_win(buf, s.enter or false, c)
  vim.wo[f.win].winhighlight = s.winhl or 'Normal:Normal,FloatBorder:VimsyBorder,FloatTitle:VimsyTitle,FloatFooter:VimsyFooter'
  vim.wo[f.win].wrap = false
  vim.wo[f.win].winfixbuf = true
  vim.wo[f.win].scrolloff = 0
  vim.wo[f.win].sidescrolloff = 0
  function f.place()
    if api.nvim_win_is_valid(f.win) then api.nvim_win_set_config(f.win, conf()) end
  end
  function f.label(title, footer)
    f.title, f.footer = title or f.title, footer or f.footer
    f.place()
  end
  function f.close(result)
    if f.gone then return end
    f.gone = true
    forget(f)
    if api.nvim_win_is_valid(f.win) then pcall(api.nvim_win_close, f.win, true) end
    M.refocus()
    if s.closed then s.closed(result) end
  end
  M.all[f.win] = f
  if s.enter then M.owners[#M.owners + 1] = f.win end
  return f
end

local KEYS = {}
for c = 33, 126 do
  local ch = string.char(c)
  if ch ~= ':' and not ch:match('%d') then KEYS[#KEYS + 1] = ch end
end
vim.list_extend(KEYS, { '0', '<Space>', '<CR>', '<BS>', '<Tab>', '<Esc>', '<Up>', '<Down>', '<Left>', '<Right>',
  '<Del>', '<Home>', '<End>', '<PageUp>', '<PageDown>', '<F1>', '<Insert>' })
for c = 97, 122 do
  local ch = string.char(c)
  if not ('cilm'):find(ch, 1, true) then KEYS[#KEYS + 1] = '<C-' .. ch .. '>' end
end

-- Every normal-mode key in `buf` goes to handler(key). `:` stays Vim's own.
function M.grab(buf, handler, digits)
  local function map(k)
    local lhs = k == '<' and '<lt>' or k == '|' and '<Bar>' or k == '\\' and '<Bslash>' or k
    vim.keymap.set({ 'n', 'x' }, lhs, function() handler(k) end, { buffer = buf, nowait = true, silent = true })
  end
  for _, k in ipairs(KEYS) do map(k) end
  if digits then
    for d = 1, 9 do map(tostring(d)) end
  end
end

-- Keys that would drop a beginner somewhere with no way back.
function M.guard(buf, on_space)
  local function nop(modes, k, f)
    vim.keymap.set(modes, k, f or '<Nop>', { buffer = buf, nowait = true, silent = true })
  end
  for _, k in ipairs({ 'K', 'Q', 'gQ', '<C-z>', '<C-w>', 'ZZ', 'ZQ', '<F1>', 'gx', 'gf', '<C-]>', '<C-^>', '<C-o>', '<C-t>' }) do
    nop({ 'n', 'x' }, k)
  end
  for _, k in ipairs({ '<Up>', '<Down>', '<Left>', '<Right>' }) do
    nop({ 'n', 'x', 'i' }, k, function() M.toast('Arrow keys are asleep. Esc, then `h` `j` `k` `l`') end)
  end
  if on_space then nop('n', '<Space>', on_space) end
end

function M.modal(s)
  vim.cmd('stopinsert') -- opened with Ctrl-o from Insert mode, it would get no keys
  s.enter = true
  s.z = s.z or 80
  local f = M.open(s)
  M.put(f.buf, s.lines or {})
  M.grab(f.buf, function(k) if not f.gone then s.key(k, f) end end, true)
  vim.wo[f.win].virtualedit = 'all'
  -- The real cursor is always somewhere it means something. 'end': after the last line.
  function f.caret(at)
    if at == 'end' then
      local n = api.nvim_buf_line_count(f.buf)
      at = { n, #api.nvim_buf_get_lines(f.buf, n - 1, n, false)[1] }
    end
    if at and api.nvim_win_is_valid(f.win) then pcall(api.nvim_win_set_cursor, f.win, at) end
  end
  f.caret(s.cursor)
  return f
end

-- The strip along the top. Above every window (z) though none reaches it: a window with one above it is
-- redrawn, not scrolled by the terminal, which WezTerm gets wrong (tests/test_scroll.py).
function M.hud(left, right)
  if not (M.hudf and api.nvim_win_is_valid(M.hudf.win)) then
    M.hudf = M.open({ border = false, z = 250, winhl = 'Normal:VimsyHud',
      geom = function() return { row = 0, col = 0, width = vim.o.columns, height = 1 } end })
  end
  local lw, rw = 0, 0
  for _, s in ipairs(left) do lw = lw + U.w(s[1]) end
  for _, s in ipairs(right) do rw = rw + U.w(s[1]) end
  local line = vim.list_extend({}, left)
  line[#line + 1] = { string.rep(' ', math.max(1, vim.o.columns - lw - rw)) }
  vim.list_extend(line, right)
  M.put(M.hudf.buf, { line })
end

-- A short note in the top right corner that fades by itself.
function M.toast(text, hl)
  M.last_toast = text
  if M.toastf then M.toastf.close() end
  local rows, w = U.rich(text, math.max(20, M.stage().w - 6), hl or 'VimsyText'), 0
  for i, row in ipairs(rows) do
    local n = 0
    for _, c in ipairs(row) do n = n + U.w(c[1]) end
    w = math.max(w, n + 2)
    rows[i] = U.segs(row)
    table.insert(rows[i], 1, { ' ' })
  end
  local f = M.open({ z = 200, geom = function()
    local s = M.stage()
    return { row = s.row, col = math.max(0, s.col + s.w - w - 2), width = w, height = #rows }
  end })
  M.put(f.buf, rows)
  M.toastf = f
  -- Longer to read, longer on screen.
  U.after(2600 + 1400 * (#rows - 1), function()
    if M.toastf == f then M.toastf = nil end
    f.close()
  end)
end

local function cast(who)
  return require('vimsy.data').cast[who] or { name = who or '', art = {} }
end

-- pages: strings or {who=, text=}. o: who (default speaker), top, done().
function M.say(pages, o)
  o = o or {}
  if type(pages) == 'string' then pages = { pages } end
  local stage = M.stage()
  local iw, ih, art_w = math.min(66, stage.w - 6), 4, 9
  local queue = {}
  for _, p in ipairs(pages) do
    local who = type(p) == 'table' and p.who or o.who
    local text = type(p) == 'table' and p.text or p
    local lines = U.rich(text, iw - art_w - 3, 'VimsyText')
    for i = 1, #lines, ih do
      queue[#queue + 1] = { who = who, lines = vim.list_slice(lines, i, i + ih - 1) }
    end
  end
  local at, shown, timer, f = 0, 0, nil, nil
  local under, quiet = api.nvim_get_current_win(), 0
  local function total(page)
    local n = 0
    for _, l in ipairs(page.lines) do n = n + #l end
    return n
  end
  local function draw()
    local page, c, left, out, caret = queue[at], cast(queue[at].who), shown, {}, { 1, art_w + 2 }
    for i = 1, ih do
      local art = c.art[i] or ''
      local row = { { art .. string.rep(' ', art_w - U.w(art)), c.hl or 'VimsyPink' }, { '  ' } }
      local l = page.lines[i]
      if l and left > 0 then
        local segs = U.segs(l, left)
        vim.list_extend(row, segs)
        left = left - #l
        local bytes = 0
        for _, sg in ipairs(row) do bytes = bytes + #sg[1] end
        caret = { i, bytes }
      end
      out[i] = row
    end
    M.put(f.buf, out)
    f.label(c.name, shown >= total(page) and 'Enter ▼' or '···')
    f.caret(caret)
  end
  local function stop()
    quiet = vim.uv.now()
    if timer then
      timer:stop()
      timer:close()
      timer = nil
    end
  end
  local function next_page()
    at = at + 1
    if at > #queue then return f.close() end
    shown = U.test and total(queue[at]) or 0
    quiet = vim.uv.now()
    draw()
    if U.test then return end
    timer = vim.uv.new_timer()
    timer:start(0, 14, vim.schedule_wrap(function()
      if f.gone or not timer then return end
      shown = shown + 2
      if shown >= total(queue[at]) then stop() end
      draw()
    end))
  end
  f = M.modal({
    kind = 'say', title = ' ', footer = ' ', lines = {},
    geom = function()
      local s = M.stage()
      local w = math.min(66, s.w - 6)
      return { row = o.top and s.row + 1 or s.row + s.h - ih - 3, col = s.col + math.floor((s.w - w - 2) / 2), width = w, height = ih }
    end,
    key = function(k)
      if k ~= '<CR>' and k ~= '<Space>' and k ~= '<Esc>' then
        -- "Press `l`", the last page says: so that key closes it and does what it does underneath.
        -- Not a key still held down from walking here, which would shut the box unread.
        local fresh = vim.uv.now() - quiet >= 300
        quiet = vim.uv.now()
        if not fresh or at < #queue or shown < total(queue[at]) then return end
        local buf = api.nvim_win_is_valid(under) and api.nvim_win_get_buf(under)
        f.close()
        if api.nvim_get_current_win() == under and api.nvim_get_current_buf() == buf then
          api.nvim_feedkeys(api.nvim_replace_termcodes(k == '<' and '<lt>' or k, true, false, true), 'm', false)
        end
        return
      end
      if shown < total(queue[at]) then
        stop()
        shown = total(queue[at])
        return draw()
      end
      next_page()
    end,
    closed = function()
      stop()
      if o.done then o.done() end
    end,
  })
  next_page()
  return f
end

-- items: {key, label, fn}. Like the leader menu of a modern Neovim setup.
function M.menu(title, items, o)
  o = o or {}
  local per, colw = 3, 24
  local lines, row = {}, {}
  for i, it in ipairs(items) do
    row[#row + 1] = { ' ' .. it[1] .. ' ', 'VimsyCap' }
    row[#row + 1] = { ' ' .. it[2] .. string.rep(' ', colw - 4 - U.w(it[2])) }
    if i % per == 0 or i == #items then
      table.insert(row, 1, { ' ' })
      lines[#lines + 1] = row
      row = {}
    end
  end
  local picked
  M.modal({
    kind = 'menu', title = title, footer = 'Esc close', lines = lines, cursor = { 1, 0 },
    geom = function()
      local s = M.stage()
      local w = per * colw + 1
      return { row = s.row + s.h - #lines - 3, col = s.col + math.floor((s.w - w - 2) / 2), width = w, height = #lines }
    end,
    key = function(k, f)
      for _, it in ipairs(items) do
        if it[1] == k then
          picked = it[3]
          return f.close()
        end
      end
      f.close()
    end,
    closed = function()
      if picked then picked() elseif o.done then o.done() end
    end,
  })
end

-- A modal box of ready lines. o: title, footer, keys = {r = fn}, done().
function M.card(lines, o)
  o = o or {}
  local w = o.width or 46
  local picked
  local pad = math.floor((w - 1) / 2)
  lines = vim.list_extend({}, lines)
  lines[lines[#lines] == '' and #lines or #lines + 1] = { { string.rep(' ', pad) }, { '▼', 'VimsyGold' } }
  return M.modal({
    kind = 'card', title = o.title, title_pos = 'center', footer = o.footer or 'Enter', lines = lines,
    cursor = { #lines, pad }, geom = M.mid(w, #lines), z = 90,
    key = function(k, f)
      if o.keys and o.keys[k] then
        picked = o.keys[k]
        return f.close()
      end
      if k == '<CR>' or k == '<Space>' or k == '<Esc>' then f.close() end
    end,
    closed = function()
      if picked then picked() elseif o.done then o.done() end
    end,
  })
end

-- A page to read, scrolled with real motions. q, Esc or Enter closes it. o.at makes it a list: the rows to choose from.
-- f.fill(lines) puts other lines in it.
local SCROLL = {}
for k in ('j k gg G H M L { } <C-d> <C-u> <C-f> <C-b> <C-e> <C-y> <PageUp> <PageDown>'):gmatch('%S+') do SCROLL[k] = true end

function M.panel(title, lines, o)
  o = o or {}
  local f
  local function geom()
    local s = M.stage()
    return M.mid(math.min(o.width or 70, s.w - 4), math.min(#lines, s.h - 4))()
  end
  f = M.open({ kind = 'panel', enter = true, z = 85, title = title, title_pos = 'center', footer = o.footer or 'j k scroll · q close',
    geom = geom, closed = function() if o.done then o.done() end end })
  M.put(f.buf, lines)
  -- A page longer than its window says so, for as long as there is more below.
  local foot = f.footer
  local function more()
    if not f.gone then f.label(nil, (vim.fn.line('w$', f.win) < #lines and '▼ more · ' or '') .. foot) end
  end
  function f.fill(new)
    lines = new
    M.put(f.buf, lines)
    f.place()
    more()
  end
  api.nvim_create_autocmd('CursorMoved', { buffer = f.buf, callback = more })
  -- A page is only read: of Vim's own keys, only the ones that scroll get through.
  local pre = ''
  M.grab(f.buf, function(k)
    local keys = pre .. k
    pre = keys == 'g' and 'g' or ''
    if SCROLL[keys] then
      local was = api.nvim_win_get_cursor(f.win)[1]
      vim.cmd('normal! ' .. (vim.v.count > 0 and vim.v.count or '') .. api.nvim_replace_termcodes(keys, true, true, true))
      -- In a list the rows with nothing to choose are stepped over: on to the next one that way, or back to the last.
      local n = api.nvim_win_get_cursor(f.win)[1]
      if o.at and n ~= was then
        local d, to = n < was and -1 or 1, n
        while o.at[to] == nil and to >= 1 and to <= #lines do to = to + d end
        if o.at[to] == nil then
          to = n
          while o.at[to] == nil and to ~= was do to = to - d end
        end
        api.nvim_win_set_cursor(f.win, { to, 0 })
      end
      more()
    end
  end)
  M.guard(f.buf)
  for _, k in ipairs({ 'q', '<Esc>', '<CR>', '<Space>' }) do
    vim.keymap.set('n', k, function() f.close() end, { buffer = f.buf, nowait = true })
  end
  for k, fnc in pairs(o.keys or {}) do
    vim.keymap.set('n', k, function() fnc(f) end, { buffer = f.buf, nowait = true })
  end
  if o.at then
    f.at, vim.wo[f.win].cursorline = o.at, true
    for n = 1, #lines do
      if o.at[n] ~= nil then
        api.nvim_win_set_cursor(f.win, { n, 0 })
        break
      end
    end
  end
  more()
  return f
end

-- One line of typed text. Typing just works: no insert mode needed yet. o.done(text or nil)
function M.ask(title, o)
  local text = o.default or ''
  local function lines()
    return { '', { { '  ' }, { text, 'VimsyGold' }, { '_', 'VimsyDim' } }, '', { { '  ' .. (o.note or ''), 'VimsyDim' } } }
  end
  local sent
  M.modal({
    kind = 'ask', title = title, title_pos = 'center', footer = o.footer or 'Enter', lines = lines(), geom = M.mid(o.width or 44, 4), z = 90,
    cursor = { 2, 2 + #text },
    key = function(k, f)
      if k == '<CR>' then
        if vim.trim(text) == '' then return end
        sent = vim.trim(text)
        return f.close()
      elseif k == '<Esc>' then
        return f.close()
      elseif k == '<BS>' then
        text = text:sub(1, -2)
      elseif k == '<Space>' then
        text = text .. ' '
      elseif #k == 1 and #text < (o.max or 16) then
        text = text .. k
      end
      M.put(f.buf, lines())
      f.caret({ 2, 2 + #text })
    end,
    closed = function() o.done(sent) end,
  })
end

function M.setup()
  M.colors()
  M.back = api.nvim_get_current_win()
  local buf = api.nvim_get_current_buf()
  vim.bo[buf].buftype = 'nofile'
  vim.bo[buf].modifiable = false
  M.grab(buf, function() M.refocus() end, true)
  local g = api.nvim_create_augroup('vimsy_ui', {})
  api.nvim_create_autocmd('VimResized', { group = g, callback = function()
    for _, f in pairs(M.all) do f.place() end
    if M.resized then M.resized() end
  end })
  api.nvim_create_autocmd('WinClosed', { group = g, callback = function(ev)
    local f = M.all[tonumber(ev.match)]
    if not f or f.gone then return end
    f.gone = true
    forget(f)
    vim.schedule(function()
      M.refocus()
      if f.s.closed then f.s.closed() end
    end)
  end })
  api.nvim_create_autocmd('WinEnter', { group = g, callback = function()
    if api.nvim_get_current_win() == M.back then vim.schedule(M.refocus) end
  end })
  -- The Ex commands that edit text, save or quit. The rest of Vim (:help, :e, :!) leads off the island.
  local ex = {}
  for c in ('write update wq xit quit qall wall wqall xall substitute & delete yank put move t copy join normal global vglobal '
    .. 'undo redo nohlsearch > < k mark marks registers display sort retab left right center print number # list = z'):gmatch('%S+') do
    ex[c] = true
  end
  vim.keymap.set('c', '<CR>', function()
    if vim.fn.getcmdtype() == ':' then
      local ok, p = pcall(api.nvim_parse_cmd, vim.fn.getcmdline(), {})
      if ok and p.cmd ~= '' and not ex[p.cmd] then
        vim.schedule(function() M.toast(('`:%s` is real Vim, but it leads off the island. Later!'):format(p.cmd), 'VimsyDim') end)
        return '<C-c>'
      end
      -- A box of the game is no file: writing it would only be an error.
      if ok and vim.bo.buftype == 'nofile' and (p.cmd:match('^w') or p.cmd:match('^x') or p.cmd == 'update') then
        vim.schedule(function() M.toast('Nothing to save in here.', 'VimsyDim') end)
        return '<C-c>'
      end
    end
    return '<CR>'
  end, { expr = true })
  api.nvim_create_autocmd('CmdwinEnter', { group = g, callback = function() vim.schedule(function() pcall(vim.cmd, 'quit') end) end })
  -- :help, :split, :tabnew and friends would open real Vim windows with no way back.
  api.nvim_create_autocmd({ 'WinNew', 'TabNewEntered' }, { group = g, callback = function(ev)
    vim.schedule(function()
      if ev.event == 'TabNewEntered' then pcall(vim.cmd, 'tabclose') end
      local shut = false
      for _, w in ipairs(api.nvim_list_wins()) do
        if not M.all[w] and w ~= M.back then
          shut = pcall(api.nvim_win_close, w, true) or shut
        end
      end
      if shut or ev.event == 'TabNewEntered' then
        M.refocus()
        M.toast('That is real Vim, but it leads off the island. Later!', 'VimsyDim')
      end
    end)
  end })
end

return M
