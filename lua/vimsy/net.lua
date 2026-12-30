-- Everything that leaves the game: sync, scoreboard, updates, the Lighthouse, Anki, the mentor note.
-- Nothing about the player does before ~/.vimsy/config.json holds a key (`token`): the installer's, or the one the
-- server gives who joins the scoreboard (then `joined` too).
local fn = vim.fn
local U, Sv = require('vimsy.util'), require('vimsy.save')
local M = { info = {} }
-- AnkiConnect. The tests never talk to a real Anki.
local ANKI = vim.env.VIMSY_ANKI or (U.test and 'http://127.0.0.1:9' or 'http://127.0.0.1:8765')

local PUBLIC = 'https://vimsy.lifeos.casa'
local OFFLINE = 'I could not reach the server. Are you online?'
local dead -- a key the server does not know (any more): left out until the next start

function M.conf()
  local c = U.json_read(U.home .. '/config.json') or {}
  if not c.server and not U.test then c.server = PUBLIC end
  if c.token and c.token == dead then c.token, c.lost = nil, not c.joined end
  return c
end

local function keep(c) U.write(U.home .. '/config.json', vim.json.encode(c), true) end

-- An installed game carries the server's build id, which is what the server compares.
function M.version() return vim.trim(U.read(U.root .. '/BUILD') or U.read(U.root .. '/VERSION') or '0') end

local function decode(s)
  local ok, v = pcall(vim.json.decode, s or '', { luanil = { object = true, array = true } })
  return ok and type(v) == 'table' and v or nil
end

-- cb(answer or nil, status). curl reads the key and the body from its standard input: anyone on this computer can
-- read a command line.
local function http(method, url, body, token, cb)
  local cmd = { 'curl', '-sS', '-m', '10', '-w', '\n%{http_code}', '-X', method, url, '-H', 'Content-Type: application/json', '-K', '-' }
  local function line(k, v) return ('%s = "%s"\n'):format(k, (v:gsub('%c', ''):gsub('[\\"]', '\\%0'))) end
  local conf = (token and line('header', 'Authorization: Bearer ' .. token) or '') .. (body and line('data-binary', vim.json.encode(body)) or '')
  local ok = pcall(vim.system, cmd, { text = true, stdin = conf },
    vim.schedule_wrap(function(res)
      local text, status = (res.stdout or ''):match('^(.*)\n(%d+)$')
      cb(res.code == 0 and decode(text) or nil, tonumber(status))
    end))
  if not ok then cb(nil) end
end

function M.api(method, path, body, cb)
  local c = M.conf()
  if not c.server then return cb(nil) end
  http(method, c.server .. path, body, c.token, function(r, status)
    if status ~= 401 or not c.token then return cb(r, status) end
    dead = c.token
    M.api(method, path, body, cb)
  end)
end

function M.state()
  local S = Sv.S
  local done = vim.empty_dict()
  for id, d in pairs(S.done) do done[id] = d.stars end
  return { v = M.version(), name = S.name, xp = S.xp, level = Sv.level(S.xp), stars = Sv.stars(), done = done,
    gems = vim.tbl_keys(S.gems), pets = vim.tbl_keys(S.pets), badges = vim.tbl_keys(S.badges), pet = S.pet,
    streak = S.streak.n, best = S.streak.best, shards = S.shards, keys = S.stats.keys, secs = S.stats.secs, room = S.room }
end

-- A newer game is fetched beside this one; the launcher swaps it in next time. cb(fetched) for whoever waits.
local waiting = {}
local function update(latest, cb)
  local new = U.home .. '/game.new'
  if not latest or latest == M.version() or U.root ~= U.home .. '/game' then return end
  waiting[#waiting + 1] = cb
  if M.updating then return end
  local function told(ok)
    local w = waiting
    M.updating, waiting = false, {}
    for _, f in ipairs(w) do f(ok) end
  end
  if vim.trim(U.read(new .. '/BUILD') or '') == latest then return told(true) end
  M.updating = true
  vim.system({ 'sh', '-c', 'rm -rf "$1.tmp" && mkdir -p "$1.tmp" && curl -fsSL -m 120 "$2" | tar -xzf - -C "$1.tmp" && test -f "$1.tmp/init.lua" && rm -rf "$1" && mv "$1.tmp" "$1"',
    'sh', new, M.conf().server .. '/dl/vimsy.tar.gz' }, {}, vim.schedule_wrap(function(res) told(res.code == 0) end))
end

-- The menu's Update. cb: 'same', 'ready', 'folder' (run from a checkout), or nil and what went wrong.
function M.update(cb)
  if U.root ~= U.home .. '/game' then return cb('folder') end
  M.api('GET', '/api/v1/version', nil, function(r)
    if not (r and r.latest) then return cb(nil, OFFLINE) end
    if r.latest == M.version() then return cb('same') end
    update(r.latest, function(ok)
      if ok then return cb('ready') end
      cb(nil, 'The download did not finish. Try again in a minute.')
    end)
  end)
end

-- The Lighthouse (a server to ssh into) is linked once its gate shows the box's fingerprint,
-- and gone again when the game's server no longer offers one. What a server says of it ends up in commands and on
-- the screen, so nothing odd is taken.
local function lighthouse(ssh)
  local function sound(v, pattern) return type(v) == 'string' and v:match(pattern) end
  if not ssh then
    if Sv.S.box then
      Sv.S.box, Sv.S.flags.lighthouse, M.linked = nil, nil, false
      Sv.save()
    end
    return
  end
  if M.linked or type(ssh) ~= 'table' then return end
  if not (sound(ssh.user, '^[a-z][a-z0-9]*$') and sound(ssh.url, '^https?://[A-Za-z0-9._:/-]+$')) then return end
  http('GET', ssh.url .. '/info', nil, nil, function(r)
    if not (r and sound(r.fingerprint, '^SHA256:[A-Za-z0-9+/]+$')) then return end
    M.linked = true
    Sv.S.box = { user = ssh.user, url = ssh.url, fingerprint = r.fingerprint }
    Sv.S.flags.lighthouse = true
    Sv.save()
  end)
end

-- One at a time for a key, so an older state never lands after a newer one. heed(answer or nil, status)
local sending = {}
local function send(c, heed)
  if sending[c.token] then return table.insert(sending[c.token], heed) end
  sending[c.token] = {}
  http('POST', c.server .. '/api/v1/sync', M.state(), c.token, function(r, status)
    local wait = sending[c.token]
    sending[c.token] = nil
    heed(r and r.approved and r or nil, status) -- a refusal is a table too
    if #wait > 0 then send(c, function(...) for _, f in ipairs(wait) do f(...) end end) end
  end)
end

local asked
function M.sync(cb)
  if not Sv.S or not Sv.S.name then return end
  M.anki_auto()
  local c, own = M.conf(), U.json_read(U.home .. '/lighthouse.json') -- `vimsy lighthouse`: the player's own
  if own then send(own, function(r) if r then lighthouse(r.ssh) end end) end
  if c.token then
    return send(c, function(r, status)
      if r then
        M.info = r
        update(r.latest)
        if not own then lighthouse(r.ssh) end
      elseif status == 401 then
        dead = c.token
      end
      if cb then cb() end
    end)
  end
  if not own and not c.lost then lighthouse() end
  if not asked and U.root == U.home .. '/game' then
    asked = true
    M.api('GET', '/api/v1/version', nil, function(r) update(r and r.latest) end)
  end
  if cb then cb() end
end

---------------------------------------------------------------- the scoreboard

function M.board(cb)
  M.api('GET', '/api/v1/board', nil, function(r) cb(r and r.rows) end)
end

-- Puts the player on the board for the whole world to see, or takes them off it: cb(what went wrong).
-- Without a key the server makes a player of this game first, and forgets it again when it leaves.
function M.show(on, cb)
  local c = M.conf()
  local function told(r)
    if not (r and (r.ok or r.token)) then return cb(r and r.error or OFFLINE) end
    if r.token then keep({ server = c.server, token = r.token, joined = true }) end
    if r.gone then keep({ server = c.server }) end
    M.sync(cb)
  end
  if c.token then return M.api('POST', '/api/v1/public', { on = on }, told) end
  M.api('POST', '/api/v1/join', { public = true }, told)
end

-- The player's own page, which their key opens.
function M.page()
  local c = M.conf()
  return c.server .. '/me#key=' .. c.token
end

---------------------------------------------------------------- mentor

local function copy(text)
  if U.test then return false end
  for _, c in ipairs({ { 'pbcopy' }, { 'wl-copy' }, { 'xclip', '-selection', 'clipboard' }, { 'clip.exe' } }) do
    if fn.executable(c[1]) == 1 then
      local ok, job = pcall(vim.system, c, { stdin = text })
      if ok and job:wait(2000).code == 0 then return true end
    end
  end
  return false
end

function M.mentor_text(ch, lines, last)
  local t = {
    'You are my patient programming mentor. I am an absolute beginner, learning Python in a game called Vimsy.',
    '',
    'Rules for you:',
    '- Never write the solution or the corrected code for me, even if I ask.',
    '- Give one small hint or ask one guiding question, then wait for my reply.',
    '- Explain any new idea in plain words, with a tiny example that is different from my puzzle.',
    '- When I get it right, tell me why it works.',
    '',
    'The puzzle:',
    U.plain(ch.brief or ch.name or ''),
    '',
    'My code so far:',
    '```python',
  }
  vim.list_extend(t, lines)
  t[#t + 1] = '```'
  if last then
    t[#t + 1] = ''
    t[#t + 1] = 'What happened when I ran it:'
    if last.out and last.out ~= '' then t[#t + 1] = 'It printed: ' .. last.out end
    if last.error then t[#t + 1] = ('%s on line %s: %s'):format(last.error.kind, last.error.line or '?', last.error.msg or '') end
    for _, x in ipairs(last.tests or {}) do
      if not x.ok then t[#t + 1] = ('Failed check: %s (wanted %s, got %s)'):format(x.say, x.want or '?', x.got or '?') end
    end
  end
  return table.concat(t, '\n') .. '\n'
end

function M.mentor(ch, lines, last)
  local text = M.mentor_text(ch, lines, last)
  U.write(U.home .. '/mentor.txt', text)
  local ui = require('vimsy.ui')
  if copy(text) then
    ui.say({ 'I put a note for an AI mentor on your clipboard. Paste it into ChatGPT or Claude.',
      'It knows your puzzle and your code, and it has promised to guide you *without* giving the answer away. The thinking stays yours!' }, { who = 'bit' })
  else
    ui.say('I wrote a note for an AI mentor to `~/.vimsy/mentor.txt`. Paste what is in it into ChatGPT or Claude: it will guide you *without* giving the answer away.', { who = 'bit' })
  end
end

-- The capstone: a mentor for the player's own app, who guides and never writes it.
function M.app_mentor(done)
  local text = table.concat({
    'You are my patient programming mentor. I am a beginner who has just finished a game called Vimsy.',
    'I know basic Python (variables, if, loops, lists, dictionaries, functions), the terminal (cd, ls, cat, pipes, grep),',
    'editing files with Vim, and the basics of git. I work in a terminal and run my code with python3.',
    '',
    'I want to build my own small app: ' .. (Sv.S.idea or 'I have not decided yet, so help me choose'),
    '',
    'Rules for you:',
    '- Never write the app or a whole function for me, even if I ask. I type every line myself.',
    '- First help me shrink the idea to the smallest version that could work today: a Python program in the terminal, or a single HTML page if the idea is a page.',
    '- Then guide me one small step at a time. After each step, wait until I have run it and told you what happened.',
    '- When I am stuck, give one hint or ask one guiding question. Any example you show must be tiny and about something else.',
    '- When a step works, ask me to explain why in my own words, and remind me to save it with git commit.',
  }, '\n') .. '\n'
  U.write(U.home .. '/mentor.txt', text)
  require('vimsy.ui').say(copy(text) and { 'I put a note for an AI mentor on your clipboard. Paste it into ChatGPT or Claude.',
    'It knows your idea, and it has promised to guide you *without* building it for you. Every line will be yours!' }
    or 'I wrote a note for an AI mentor to `~/.vimsy/mentor.txt`. Paste what is in it into ChatGPT or Claude: it will guide you *without* building it for you.',
    { who = 'bit', done = done })
end

---------------------------------------------------------------- Anki

-- Every gem earned so far as a deck file in `dir`: cb(file, cards). The server's page hands out the
-- same deck (apkg.py), and importing one again only adds the new cards.
function M.deck(dir, cb)
  local gems = {}
  for _, z in ipairs(require('vimsy.data').zones) do
    for _, g in ipairs(z.gems or {}) do
      if Sv.S.gems[g.id] then gems[#gems + 1] = { id = g.id, zone = z.id, zone_name = z.name, q = g.q, a = g.a } end
    end
  end
  local py = require('vimsy.play').python()
  if #gems == 0 or not py then return cb(nil, #gems) end
  local file = dir .. '/vimsy.apkg'
  vim.system({ py, U.root .. '/apkg.py', file }, { stdin = vim.json.encode({ name = Sv.S.name, gems = gems }) },
    vim.schedule_wrap(function(res) cb(res.code == 0 and file or nil, #gems) end))
end

-- For the player to open themselves.
function M.anki_file(cb)
  local dir = fn.isdirectory(vim.env.HOME .. '/Downloads') == 1 and vim.env.HOME .. '/Downloads' or vim.env.HOME
  M.deck(dir, function(file, n)
    if n == 0 then return cb('No gems yet! Finish a challenge first, then come back.') end
    if not file then return cb('I could not build the deck: that needs `python3` on this computer.') end
    cb({ ('Saved %d cards to `%s`.'):format(n, fn.fnamemodify(file, ':~')),
      'Open that file and Anki takes the cards in. Doing it again later only adds the new ones.' })
  end)
end

-- Straight into an open Anki, through its AnkiConnect add-on: cb(message, ok).
function M.anki_push(cb)
  M.deck(U.home, function(file, n)
    if n == 0 then return cb('No gems yet! Finish a challenge first, then come back.', false) end
    if not file then return cb('I could not build the deck: that needs `python3` on this computer.', false) end
    http('POST', ANKI, { action = 'importPackage', version = 6, params = { path = file } }, nil, function(r)
      if not r or r.error or not r.result then
        return cb({ 'I could not reach Anki. Is it open on this computer, with the *AnkiConnect* add-on?',
          'In Anki: *Tools*, *Add-ons*, *Get Add-ons*, and type the code `2055492159`. Then restart Anki and try again.',
          'Or use `f` to save a file that any Anki can open.' }, false)
      end
      for id in pairs(Sv.S.gems) do Sv.S.sent[id] = true end
      Sv.save()
      cb(('Your *Vimsy* deck in Anki now holds all %d of your gems.'):format(n), true)
    end)
  end)
end

-- Once a push has worked, new gems follow by themselves.
function M.anki_auto()
  local S = Sv.S
  if U.test or not S.flags['anki:auto'] or U.count(S.sent) >= U.count(S.gems) then return end
  M.anki_push(function() end)
end

return M
