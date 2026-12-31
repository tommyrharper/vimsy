-- Reads every zone and says what is wrong with it, without playing it: `vimsy check <folder>` for a module,
-- tests/run.sh for the game. CHECK_ZONE=id looks at one zone only, VIMSY_CHECK=folder at that module only.
local M = {}

function M.run()
  local api, fn = vim.api, vim.fn
  local U, D, P, W = require('vimsy.util'), require('vimsy.data'), require('vimsy.play'), require('vimsy.world')

  local bad, only = {}, vim.env.CHECK_ZONE
  local function err(where, what)
    local s = where .. ': ' .. what
    if not vim.tbl_contains(bad, s) then bad[#bad + 1] = s end
  end
  local function mine(z)
    if vim.env.VIMSY_CHECK then return z.addon ~= nil end
    return not only or z.id == only
  end
  -- The file by its path in the module, so the line can be followed to it.
  for _, b in ipairs(D.broken) do err(b.module .. (b.file:match('%.lua$') and '/zones/' or '/') .. b.file, b.err) end

  local LEGEND = '@#%^~;"_,.=!+*& '
  local TYPES = { quiz = true, trial = true, edit = true, code = true, shell = true }
  local CATS = { vim = true, terminal = true, python = true, cs = true, net = true, git = true }
  local MAXW, MAXH = 78, 18

  -- Flags something in the game can set.
  local flags = { ['cmd:w'] = true, ['cmd:q'] = true, lighthouse = true, island = true }
  local started, gemmed, taught, given_pets = {}, {}, {}, {}
  local function reward(r, zone)
    if type(r) ~= 'table' then return end
    if zone.addon and mine(zone) and (r.pet or r.badge or r.keys) then err(zone.id, 'a module cannot give pets, badges or keys') end
    if r.flag then flags[r.flag] = true end
    for _, g in ipairs(r.gems or {}) do gemmed[g] = true end
    for _, k in ipairs(r.keys or {}) do taught[k] = zone end
    if r.pet then given_pets[r.pet] = true end
  end
  local function act(a, zone)
    if type(a) ~= 'table' then return end
    if a.flag then flags[a.flag] = true end
    if a.idea then flags.idea = true end
    if a.start then started[a.start] = true end
    reward(a.give, zone)
  end
  local function collect(z)
    for _, r in ipairs(z.rooms) do
      flags['seen:' .. r.id] = true
      act(r.intro, z)
      for _, t in pairs(r.things or {}) do
        if t.spot then started[t.spot] = true end
        if t.rune then
          for _, k in ipairs(type(t.rune) == 'table' and t.rune or { t.rune }) do taught[k] = z end
        end
        reward(t.chest, z)
        act(t.trigger, z)
        local talk = t.talk or (t.npc and t) or {}
        if talk.say or talk.start or talk.give then talk = { talk } end
        for _, e in ipairs(talk) do act(e, z) end
      end
    end
    for _, c in ipairs(z.challenges) do
      reward(c.reward, z)
      for _, g in ipairs(c.gems or {}) do gemmed[g] = true end
      for _, k in ipairs(c.teach or {}) do taught[k] = z end
    end
  end
  -- A module's zone may hold anything: what cannot be read is reported, never fatal.
  local function each(f, pick)
    for _, z in ipairs(D.zones) do
      if not pick or pick(z) then
        local ok, e = pcall(f, z)
        if not ok and mine(z) then err(z.id, 'cannot be read: ' .. tostring(e):gsub('^.-:%d+: ', '')) end
      end
    end
  end
  each(collect)

  local function cond(where, c)
    if c == nil or type(c) == 'boolean' then return end
    if type(c) == 'string' then
      if not D.challenge[c] and not flags[c] then
        -- A door to a zone that is not written yet is the playthrough's business.
        if not c:match('^seen:') then err(where, 'condition on something that does not exist: ' .. c) end
      end
      return
    end
    for _, list in ipairs({ c.done or {}, c.pushed or {} }) do
      for _, id in ipairs(type(list) == 'table' and list or { list }) do
        if not D.challenge[id] then err(where, 'no such challenge: ' .. id) end
      end
    end
    for _, f in ipairs(type(c.flag) == 'table' and c.flag or { c.flag }) do
      if not flags[f] then err(where, 'nothing sets the flag ' .. f) end
    end
    for _, k in ipairs(type(c.key) == 'table' and c.key or { c.key }) do
      if not D.keys[k] then err(where, 'no such key: ' .. k) end
    end
    if c.no ~= nil then cond(where, c.no) end
  end

  local function who(where, id)
    if id and not D.cast[id] then err(where, 'nobody is called ' .. id) end
  end

  -- A paragraph that starts with two spaces is code: it is never wrapped, so it must fit its box.
  local function code_fits(where, brief, wide)
    for para in (brief .. '\n'):gmatch('(.-)\n') do
      if para:sub(1, 2) == '  ' and U.w(para) > wide then err(where, ('code line over %d wide: %s'):format(wide, para)) end
    end
  end

  -- `wide`: the speech box, for what somebody says.
  local function pages(where, say, wide)
    for _, p in ipairs(type(say) == 'table' and say or { say }) do
      if type(p) == 'table' then
        who(where, p.who)
        p = p.text
      end
      if type(p) ~= 'string' then err(where, 'a page that is not text') end
      if type(p) == 'string' and p:find('—') then err(where, 'an em dash') end
      if type(p) == 'string' and wide then code_fits(where, p, wide) end
      -- Outside code, a {name} with one brace is a slip: it would be shown as it is.
      if type(p) == 'string' then
        local prose = ('\n' .. p):gsub('\n  [^\n]*', ''):gsub('`[^`]*`', ''):gsub('{{%l+}}', '')
        if prose:find('{name}', 1, true) or prose:find('{idea}', 1, true) then err(where, 'write {{name}} and {{idea}} with two braces') end
      end
    end
  end

  local function check_map(where, map, things, limit)
    if type(map) ~= 'table' or #map == 0 then return err(where, 'no map') end
    local w = #U.chars(map[1])
    local seen = {}
    for r, line in ipairs(map) do
      local cs = U.chars(line)
      if #cs ~= w then err(where, ('row %d is %d wide, row 1 is %d'):format(r, #cs, w)) end
      for c, ch in ipairs(cs) do
        seen[ch] = true
        local is_text = function(x) return x and not (things and things[x]) and not LEGEND:find(x, 1, true) end
        if things and things[ch] and (is_text(cs[c - 1]) or is_text(cs[c + 1])) then
          err(where, ('row %d: the thing `%s` sits inside a word. Give the thing another letter and a glyph (g =).'):format(r, ch))
        end
      end
    end
    if limit and (w > MAXW or #map > MAXH) then err(where, ('map is %dx%d, the most that fits is %dx%d'):format(w, #map, MAXW, MAXH)) end
    for ch in pairs(things or {}) do
      if not seen[ch] then err(where, 'thing `' .. ch .. '` is not on the map') end
      if fn.strchars(ch) ~= 1 then err(where, 'thing `' .. ch .. '` must be one character') end
    end
    return seen
  end

  local function feed(keys) api.nvim_feedkeys(api.nvim_replace_termcodes(keys, true, false, true), 'tx', false) end

  local function check_edit(where, ch)
    for _, f in ipairs({ 'start', 'goal', 'solve', 'brief' }) do
      if not ch[f] then return err(where, 'edit without ' .. f) end
    end
    local buf = api.nvim_create_buf(false, true)
    api.nvim_set_current_buf(buf)
    api.nvim_buf_set_lines(buf, 0, -1, false, ch.start)
    if ch.ft then vim.bo[buf].filetype = ch.ft end
    pcall(api.nvim_win_set_cursor, 0, ch.cursor or { 1, 0 })
    local ok, e = pcall(feed, ch.solve)
    local got = api.nvim_buf_get_lines(buf, 0, -1, false)
    api.nvim_buf_delete(buf, { force = true })
    if not ok then return err(where, 'solve fails: ' .. tostring(e)) end
    local same = #got == #ch.goal
    for i = 1, #ch.goal do same = same and got[i] and got[i]:gsub('%s+$', '') == ch.goal[i]:gsub('%s+$', '') end
    if not same then err(where, 'solve gives ' .. vim.inspect(got) .. ' but the goal is ' .. vim.inspect(ch.goal)) end
    if ch.par and ch.par > P.keycount(ch.solve) then err(where, ('par %d is more than the %d keys of solve'):format(ch.par, P.keycount(ch.solve))) end
    for _, k in ipairs(ch.deny or {}) do
      if ch.solve:find(k, 1, true) then err(where, 'solve uses the denied key ' .. k) end
    end
    for _, k in ipairs(ch.must or {}) do
      if not ch.solve:find(k, 1, true) then err(where, 'solve never uses the must key ' .. k) end
    end
    if not ch.must and vim.deep_equal(ch.start, ch.goal) then err(where, 'start is the goal already') end
    -- What fits an 80x24 terminal.
    code_fits(where, ch.brief, 72)
    local rows, tall = #U.rich(ch.brief, 72, 'x'), math.max(#ch.start, #ch.goal)
    if rows > 8 then err(where, ('brief is %d rows, 8 fit'):format(rows)) end
    if rows + tall > 18 and not ch.long then err(where, 'brief and text are over 18 rows together. Shorten them, or say long = true for a text meant to scroll') end
    local wide = ch.nu and 32 or 36
    for _, l in ipairs(vim.list_extend(vim.list_extend({}, ch.start), ch.goal)) do
      if fn.strdisplaywidth(l) > wide then err(where, ('line over %d wide: %s'):format(wide, l)) end
    end
  end

  local tmp = fn.tempname()
  fn.mkdir(tmp, 'p')
  local function run_code(ch, lines)
    local file, spec = tmp .. '/code.py', tmp .. '/spec.json'
    U.write(file, table.concat(lines, '\n') .. '\n')
    U.json_write(spec, { file = file, checks = ch.check and (ch.check.kind and { ch.check } or ch.check) or {}, stdin = ch.stdin, limit = ch.limit or 4 })
    local res = vim.system({ P.python(), U.root .. '/runner.py', spec }, { text = true, timeout = 20000 }):wait()
    local ok, r = pcall(vim.json.decode, res.stdout or '')
    return ok and r or { error = { msg = 'runner broke: ' .. (res.stderr or '') } }
  end

  local KINDS = { stdout = true, has = true, lines = true, src = true, vars = true, expr = true, call = true, again = true, calls = true }
  local function check_code(where, ch)
    for _, f in ipairs({ 'brief', 'check', 'solution', 'hints' }) do
      if not ch[f] then return err(where, 'code without ' .. f) end
    end
    for _, c in ipairs(ch.check.kind and { ch.check } or ch.check) do
      if not KINDS[c.kind or ''] then err(where, 'a check needs kind = stdout, has, lines, src, vars, expr, call, again or calls') end
    end
    local r = run_code(ch, ch.solution)
    if not r.ok then err(where, 'the solution does not pass: ' .. vim.inspect(r.error or r.tests):gsub('%s+', ' ')) end
    if run_code(ch, ch.start or { '' }).ok then err(where, 'the starting code already passes') end
    if #(ch.start or {}) + 2 > 14 then err(where, 'starting code too long for the window') end
    code_fits(where, ch.brief, 28)
    if #U.rich(ch.brief, 28, 'x') > 20 then err(where, ('brief is %d rows in its 28 wide box, 20 fit'):format(#U.rich(ch.brief, 28, 'x'))) end
    for _, l in ipairs(vim.list_extend(vim.list_extend({}, ch.start or {}), ch.solution)) do
      if fn.strdisplaywidth(l) > 40 then err(where, 'code line over 40 wide: ' .. l) end
    end
  end

  local function check_shell(where, ch)
    if not ch.brief or not ch.solve or not ch.goals or #ch.goals == 0 then return err(where, 'shell needs brief, goals and solve') end
    for i, g in ipairs(ch.goals) do
      if not g.say then err(where, 'goal ' .. i .. ' has no say') end
      if not (g.ran or g.file or g.dir or g.absent or g.cwd or g.answer or g.sh) then err(where, 'goal ' .. i .. ' checks nothing') end
      if g.ran then
        local ok = pcall(string.match, '', g.ran)
        if not ok then err(where, 'goal ' .. i .. ' has a broken pattern') end
      end
      if type(g.answer) == 'table' and type(g.answer.file) ~= 'string' then err(where, 'goal ' .. i .. ": answer is a text or { file = 'path' }") end
    end
    code_fits(where, ch.brief, 72)
    if #ch.goals > 7 then err(where, 'more than 7 goals leaves no room for the terminal') end
    if #U.rich(ch.brief, 72, 'x') + #ch.goals > 12 then err(where, 'brief and goals are over 12 rows together') end
    for i, g in ipairs(ch.goals) do
      pages(where, g.say or '')
      if U.w(U.plain(g.say or '')) > 70 then err(where, 'goal ' .. i .. ' is over 70 wide') end
    end
  end

  local function check_quiz(where, ch)
    local qs = ch.qs or { ch }
    for i, q in ipairs(qs) do
      local w = where .. ' q' .. i
      if not q.ask or not q.options or not q.answer then
        err(w, 'needs ask, options and answer')
      else
        if not q.options[q.answer] then err(w, 'answer is not one of the options') end
        if #q.options > 5 then err(w, 'more than 5 options') end
        for _, o in ipairs(q.options) do
          if fn.strchars(U.plain(o)) > 50 then err(w, 'option over 50 letters: ' .. o) end
        end
        who(w, q.who)
        pages(w, q.ask)
        pages(w, q.options)
        if q.why then pages(w, q.why) end
        if #U.rich(q.ask, 56, 'x') + #q.options > 16 then err(w, 'question and options are over 16 rows') end
      end
    end
  end

  -- A wall or a character across the only way is a dead end: everything in a room must be within reach of its
  -- doors. Water counts as a way: whether a motion can cross it is for a play-through to say.
  local function reach(w, room)
    local things, rows, got = room.things or {}, {}, {}
    for r, line in ipairs(room.map) do rows[r] = U.chars(line) end
    local function open(ch)
      local t = things[ch]
      if not t then return not ('#%^'):find(ch, 1, true) end
      if t.when ~= nil or t.gate ~= nil then return true end
      return not (t.npc or t.sign or t.spot or t.chest or t.kind == 'wall')
    end
    local function near(r, c, f)
      for _, d in pairs(W.DIR) do
        local rr, cc = r + d[1], c + d[2]
        if rows[rr] and rows[rr][cc] then f(rr, cc) end
      end
    end
    local stack = {}
    for r, row in ipairs(rows) do
      for c, ch in ipairs(row) do
        if ch == '@' or (#stack == 0 and things[ch] and things[ch].exit) then stack[1] = { r, c } end
      end
    end
    if #stack == 0 then return end
    got[stack[1][1] * 1000 + stack[1][2]] = true
    while #stack > 0 do
      local p = table.remove(stack)
      near(p[1], p[2], function(r, c)
        if not got[r * 1000 + c] and open(rows[r][c]) then
          got[r * 1000 + c] = true
          stack[#stack + 1] = { r, c }
        end
      end)
    end
    for r, row in ipairs(rows) do
      for c, ch in ipairs(row) do
        local t, ok = things[ch], got[r * 1000 + c]
        local bumped = t and (t.npc or t.sign or t.spot or t.chest or t.gate ~= nil)
        if bumped then near(r, c, function(rr, cc) ok = ok or got[rr * 1000 + cc] end) end
        if not ok and (ch == '*' or ch == '&' or bumped or (t and (t.exit or t.rune or t.trigger or t.goal))) then
          err(w, ('row %d: nothing leads to `%s`'):format(r, ch))
        end
      end
    end
  end

  -- A gate shuts something: for a player who never meets what it asks for, part of what stands beside it stays
  -- out of reach, on foot, jumping over water, or in at another door of the zone.
  local function gates(z)
    local rooms, asked = {}, {}
    for _, r in ipairs(z.rooms) do rooms[r.id] = { things = r.things or {}, rows = vim.tbl_map(U.chars, r.map), act = r.intro } end
    local function each_cell(id, f)
      for r, row in ipairs(rooms[id].rows) do
        for c, ch in ipairs(row) do f(r, c, ch) end
      end
    end

    local function play(shut)
      local undone, got = {}, {}
      for _, c in ipairs(z.challenges) do undone[c.id] = true end
      local function holds(c)
        if vim.deep_equal(c, shut) then return false end
        if type(c) == 'string' then return not undone[c] end
        if type(c) ~= 'table' then return c ~= false end
        if c.no ~= nil and holds(c.no) then return false end
        return not vim.iter({ c.done or {} }):flatten():any(function(id) return undone[id] end)
      end
      local function kind(id, r, c)
        local ch = (rooms[id].rows[r] or {})[c]
        local t = ch and rooms[id].things[ch]
        if not t then return ch and not ('#%^'):find(ch, 1, true) and (('~;"'):find(ch, 1, true) and 'water' or 'floor') or 'wall' end
        while t.when ~= nil and not holds(t.when) do
          if not t.off then return 'floor' end
          t = t.off
        end
        if t.gate ~= nil then return holds(t.gate) and 'floor' or 'gate' end
        if t.npc or t.sign or t.spot or t.chest then return 'solid', t end
        return t.kind or (t.exit and 'exit') or 'floor', t
      end
      local function at(id, r, c) return id .. ':' .. r .. ':' .. c end
      local function met(t)
        local acts = { { start = t.spot }, t.trigger, unpack(t.talk or {}) }
        for i = 1, #(t.talk or {}) + 2 do
          local a = acts[i]
          if a and a.start and holds(a.when) then undone[a.start] = nil end
        end
      end

      local stack
      local function add(id, r, c)
        if got[at(id, r, c)] then return end
        got[at(id, r, c)] = true
        stack[#stack + 1] = { id, r, c }
      end
      local function enter(id, from)
        if not rooms[id] then return end
        if rooms[id].act then met({ talk = { rooms[id].act } }) end
        local door
        each_cell(id, function(r, c)
          local k, t = kind(id, r, c)
          if k == 'exit' and t.exit == from then
            door = true
            for _, d in pairs(W.DIR) do
              if kind(id, r + d[1], c + d[2]) == 'floor' then add(id, r + d[1], c + d[2]) end
            end
          end
        end)
        if not door then each_cell(id, function(r, c, ch) if ch == '@' then add(id, r, c) end end) end
      end
      -- Again from the start until nothing more gets done: what is done opens other gates.
      local left
      repeat
        left, got, stack = U.count(undone), {}, {}
        enter(z.start)
        while #stack > 0 do
          local id, r, c = unpack(table.remove(stack))
          for _, d in pairs(W.DIR) do
            local rr, cc = r + d[1], c + d[2]
            local k, t = kind(id, rr, cc)
            if t then met(t) end
            -- Nobody can jump yet in the first zone.
            if k == 'floor' or k == 'exit' or (k == 'water' and (z.addon or z.n > 1)) then add(id, rr, cc) end
            if k == 'exit' then enter(t.exit, id) end
          end
        end
      until U.count(undone) == left

      for id, room in pairs(rooms) do
        for ch, t in pairs(room.things) do
          if vim.deep_equal(t.gate, shut) then
            local shuts, near = false, false
            each_cell(id, function(r, c, x)
              if x ~= ch then return end
              for _, d in pairs(W.DIR) do
                local rr, cc = r + d[1], c + d[2]
                local k, ok = kind(id, rr, cc), got[at(id, rr, cc)]
                if k == 'solid' then
                  for _, e in pairs(W.DIR) do ok = ok or got[at(id, rr + e[1], cc + e[2])] end
                end
                if k ~= 'wall' and room.rows[rr][cc] ~= ch then shuts, near = shuts or not ok, near or ok end
              end
            end)
            if near and not shuts then err(id, ('the gate `%s` can be walked round'):format(ch)) end
          end
        end
      end
    end

    for _, r in ipairs(z.rooms) do
      for _, t in pairs(r.things or {}) do
        local key = t.gate and vim.inspect(t.gate)
        if key and not asked[key] then
          asked[key] = true
          play(t.gate)
        end
      end
    end
  end

  local function zone(z)
    local zw = z.id
    if not D.room[z.start] then err(zw, 'start room does not exist: ' .. tostring(z.start)) end
    if z.addon then
      -- An island is reached by boat: its only way out is the door back.
      local back
      for _, r in ipairs(z.rooms) do
        for _, t in pairs(r.things or {}) do
          back = back or (r.id == z.start and t.exit == 'back')
          local talk = t.talk or (t.npc and t) or {}
          local ways = { t.exit, t.trigger and t.trigger.go, talk.go }
          for _, e in ipairs(talk) do ways[#ways + 1] = e.go end
          for _, to in pairs(ways) do
            if to and to ~= 'back' and not (D.room[to] and D.room[to].zone == z.id) then
              err(r.id, 'a way out of a module leads to its own rooms or `back`, not to ' .. tostring(to))
            end
          end
        end
      end
      if not back then err(zw, "the start room needs a door with exit = 'back'") end
      if z.needs then
        cond(zw .. ' needs', z.needs[1])
        if fn.strchars(z.needs[2]) > 40 then err(zw .. ' needs', 'text over 40 letters') end
      end
      if #z.challenges == 0 then err(zw, 'no challenges') end
    end
    for id, c in pairs(z.cast or {}) do
      local cw = zw .. ' cast ' .. id
      if id:sub(1, #z.id + 1) ~= z.id .. '_' then err(cw, 'id must start with ' .. z.id .. '_') end
      if type(c.name) ~= 'string' then err(cw, 'no name') end
      if #(c.art or {}) > 4 then err(cw, 'art over 4 rows') end
      for _, row in ipairs(c.art or {}) do
        if fn.strdisplaywidth(row) > 9 then err(cw, 'art over 9 wide') end
      end
    end
    gates(z)
    for i, g in ipairs(z.goals or {}) do
      cond(zw .. ' goal ' .. i, g[1])
      if fn.strchars(U.plain(g[2] or '')) > 50 then err(zw .. ' goal ' .. i, 'text over 50 letters') end
    end
    for _, r in ipairs(z.rooms) do
      local w = r.id
      if r.id:sub(1, #z.id + 1) ~= z.id .. '.' then err(w, 'room id must start with ' .. z.id .. '.') end
      local seen = check_map(w, r.map, r.things, true) or {}
      if not seen['@'] and r.id == z.start then err(w, 'the start room needs a spawn @') end
      reach(w, r)
      who(w, r.who)
      pages(w, r.tip or '')
      if r.intro then pages(w, r.intro.say, 54) end
      for ch, t in pairs(r.things or {}) do
        local tw = w .. ' `' .. ch .. '`'
        while t do
          cond(tw, t.when)
          who(tw, t.npc)
          who(tw, t.who)
          if t.say then pages(tw, t.say, 54) end
          if t.sign then pages(tw, t.sign, 54) end
          if t.spot and not D.challenge[t.spot] then err(tw, 'no such challenge: ' .. t.spot) end
          if t.gate ~= nil then cond(tw, t.gate) end
          if t.rune then
            for _, k in ipairs(type(t.rune) == 'table' and t.rune or { t.rune }) do
              if not D.keys[k] then err(tw, 'no such key: ' .. k) end
            end
          end
          local talk = t.talk or (t.npc and t) or {}
          if talk.say or talk.start or talk.give then talk = { talk } end
          for i, e in ipairs(vim.list_extend({ t.trigger }, talk)) do
            local ew = tw .. (t.trigger and ' trigger' or ' talk ' .. i)
            cond(ew, e.when)
            if e.say then pages(ew, e.say, 54) end
            if e.start and not D.challenge[e.start] then err(tw, 'no such challenge: ' .. e.start) end
            if e.go and e.go ~= 'back' and not D.room[e.go] then err(tw, 'no such room: ' .. e.go) end
            who(tw, e.who)
          end
          if t.npc and #talk > 0 and talk[#talk].when ~= nil then err(tw, 'the last thing an npc says needs no `when`, or they may fall silent') end
          for _, rw in ipairs({ t.chest, t.trigger and t.trigger.give }) do
            for _, g in ipairs(type(rw) == 'table' and rw.gems or {}) do
              if not D.gem[g] then err(tw, 'no such gem: ' .. g) end
            end
            if type(rw) == 'table' and rw.pet and not D.pet[rw.pet] then err(tw, 'no such pet: ' .. rw.pet) end
            if type(rw) == 'table' and rw.badge and not D.badge[rw.badge] then err(tw, 'no such badge: ' .. rw.badge) end
          end
          t = t.off
        end
      end
    end
    for _, c in ipairs(z.challenges) do
      local w = c.id
      if c.id:sub(1, #z.id + 1) ~= z.id .. '.' then err(w, 'challenge id must start with ' .. z.id .. '.') end
      if not TYPES[c.type] then err(w, 'unknown type ' .. tostring(c.type)) end
      if not c.name then err(w, 'no name') end
      if not started[c.id] then err(w, 'no spot or npc starts it') end
      who(w, c.who)
      for _, g in ipairs(c.gems or {}) do
        if not D.gem[g] then err(w, 'no such gem: ' .. g) end
      end
      for _, k in ipairs(c.teach or {}) do
        if not D.keys[k] then err(w, 'no such key: ' .. k) end
      end
      for _, k in ipairs(c.keys or {}) do
        if not D.keys[k] then err(w, 'no such key: ' .. k) end
      end
      local rw = c.reward or {}
      if rw.pet and not D.pet[rw.pet] then err(w, 'no such pet: ' .. rw.pet) end
      if rw.badge and not D.badge[rw.badge] then err(w, 'no such badge: ' .. rw.badge) end
      if c.brief then pages(w, c.brief) end
      for _, h in ipairs(c.hints or {}) do pages(w, h, c.type ~= 'shell' and 54 or nil) end
      if c.type == 'quiz' then
        check_quiz(w, c)
      elseif c.type == 'trial' then
        local seen = check_map(w, c.map, c.things, true) or {}
        if not seen['@'] then err(w, 'no spawn @') end
        local goal = seen['&']
        for _, t in pairs(c.things or {}) do goal = goal or t.goal end
        if not goal then err(w, 'no goal & to reach') end
        if not c.keys then err(w, 'a trial lists the keys it allows') end
      elseif c.type == 'edit' then
        check_edit(w, c)
      elseif c.type == 'code' then
        check_code(w, c)
      elseif c.type == 'shell' then
        check_shell(w, c)
      end
    end
    for _, g in ipairs(z.gems or {}) do
      local w = g.id
      if g.id:sub(1, #z.id + 1) ~= z.id .. '.' then err(w, 'gem id must start with ' .. z.id .. '.') end
      if not (g.q and g.a and g.t) then err(w, 'gem needs t, q and a') end
      if not CATS[g.cat] then err(w, 'gem cat must be one of ' .. table.concat(vim.tbl_keys(CATS), ' ')) end
      if not gemmed[g.id] then err(w, 'no challenge or chest gives this gem') end
      pages(w, { g.q or '', g.a or '' })
    end
    -- The keys this zone is meant to teach, and no others.
    if not vim.env.VIMSY_ZONES or vim.env.CHECK_KEYS then
      if z.n == 1 then taught[':w'], taught[':q'] = z, z end -- the world gives these itself
      for _, k in ipairs(D.keylist) do
        if k[4] == z.n and taught[k[1]] ~= z then err(zw, 'never teaches its key ' .. k[1]) end
        if taught[k[1]] == z and k[4] ~= z.n then
          err(zw, z.addon and 'a module cannot teach keys: ' .. k[1] or ('teaches %s, which belongs to zone %d'):format(k[1], k[4]))
        end
      end
    end
  end
  each(zone, mine)

  -- Ids must be unique across zones: a second one silently replaces the first.
  for _, kind in ipairs({ 'rooms', 'challenges', 'gems' }) do
    local ids = {}
    for _, z in ipairs(D.zones) do
      for _, x in ipairs(z[kind] or {}) do
        if ids[x.id] then err(x.id, 'id used twice in ' .. kind) end
        ids[x.id] = true
      end
    end
  end
  if D.zone.workshop and not vim.env.VIMSY_ZONES and not vim.env.VIMSY_CHECK then
    for _, p in ipairs(D.pets) do
      if not p.test and not given_pets[p.id] and (not p.zone or D.zone[p.zone]) then err('pet ' .. p.id, 'nothing gives it') end
    end
  end
  return bad
end

-- From the command line: prints, and leaves with 1 when something is wrong.
function M.cli()
  local ok, bad = xpcall(M.run, debug.traceback)
  if not ok then bad = { 'the checker broke: ' .. tostring(bad) } end
  for _, b in ipairs(bad) do io.stdout:write(b .. '\n') end
  io.stdout:write(#bad == 0 and 'CHECK OK\n' or ('CHECK FAILED: %d problem%s\n'):format(#bad, #bad == 1 and '' or 's'))
  vim.cmd(#bad == 0 and 'qa!' or 'cquit 1')
end

return M
