-- On a ledge only a jump leads to, the game names the key that leads out from the second bump on.
-- And no room has such a spot without a way out. Started by tests/run.sh in a throwaway home.
local ui, Sv, D, W, G = require('vimsy.ui'), require('vimsy.save'), require('vimsy.data'), require('vimsy.world'), require('vimsy')

local function below() return vim.api.nvim_buf_get_lines(W.bar.buf, 0, 1, false)[1] end

local function ledge()
  local OUT = '*Stuck?* Try `0`: very start of the line'
  G.warp('caves.hall', true)
  Sv.S.done['caves.q1'] = { stars = 3 }
  W.enter('caves.hall', nil, { 2, 40 })
  W.key('k')
  W.key('k')
  assert(not W.out() and not ui.last_toast:find('Stuck'), 'help where one can walk on')
  W.key('$')
  W.key('h')
  assert(not ui.last_toast:find('Stuck') and not below():find('Stuck'), 'the first bump already gives it away')
  W.key('h')
  assert(ui.last_toast == OUT, 'the second bump says: ' .. ui.last_toast)
  assert(below():find('Stuck? Try 0', 1, true), 'the line under the map: ' .. below())
  W.key('l')
  assert(ui.last_toast == OUT, 'a wall says: ' .. ui.last_toast)
  ui.last_toast = nil
  W.key('<CR>')
  assert(ui.last_toast == OUT, 'Enter says: ' .. tostring(ui.last_toast))
  W.key('0')
  assert(not W.out() and not below():find('Stuck'), 'still stuck after `0`')
end

-- The keys lying about in a room, or given by who lives there.
local function runes(room)
  local got = {}
  for _, t in pairs(room.things or {}) do
    vim.list_extend(got, vim.iter({ t.rune }):flatten():totable())
    for _, e in ipairs({ t, unpack(t.talk or t) }) do
      if type(e) == 'table' and e.give then vim.list_extend(got, e.give.keys or {}) end
    end
  end
  return got
end

-- Everywhere one can get to from each door of a room.
local function spots(room)
  local doors = {}
  for _, t in pairs(room.things or {}) do doors[#doors + 1] = t.exit end
  for i = 0, #doors do
    W.enter(room.id, doors[i])
    if i > 0 or W.spawn then
      local seen = {}
      W.solve({ to = function(r, c) seen[#seen + 1] = { r, c } end })
      for _, p in ipairs(seen) do
        W.r, W.c = p[1], p[2]
        assert(not (W.out() or ''):find('World map'), ('%s: no way out of row %d, column %d'):format(room.id, p[1], p[2]))
      end
    end
  end
end

local function rooms()
  for _, z in ipairs(D.zones) do
    local have = {}
    for _, k in ipairs(D.keylist) do have[k[1]] = k[4] < z.n or nil end
    for _, room in ipairs(z.rooms) do
      Sv.S.done, Sv.S.flags, Sv.S.keys = {}, {}, {}
      G.warp(room.id)
      Sv.S.flags['seen:' .. room.id] = true
      Sv.S.keys = have
      spots(room)
      for _, k in ipairs(runes(room)) do have[k] = true end
      spots(room)
      for _, c in ipairs(z.challenges) do Sv.S.done[c.id] = { stars = 3 } end
      spots(room)
    end
  end
end

local ok, err = xpcall(function()
  assert(vim.env.VIMSY_TEST, 'needs a home of its own')
  vim.o.columns, vim.o.lines = 100, 40
  Sv.load()
  ui.setup()
  ledge()
  rooms()
end, debug.traceback)
io.stdout:write((ok and 'STUCK OK' or 'STUCK FAIL ' .. tostring(err)) .. '\n')
vim.cmd(ok and 'qall!' or 'cquit')
