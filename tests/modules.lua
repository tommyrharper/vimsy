-- Modules while the game runs: a broken one never takes the game down, and one that is installed,
-- changed or removed in a mission shows at once. Started by tests/run.sh in a throwaway home,
-- with VIMSY_ZONES=tests/zones, VIMSY_MODULES=tests/broken and VIMSY_WARP=lab.a.
local U, ui, Sv, D = require('vimsy.util'), require('vimsy.ui'), require('vimsy.save'), require('vimsy.data')
local W, P, G = require('vimsy.world'), require('vimsy.play'), require('vimsy')

local function isle(name)
  U.write(U.home .. '/modules/isle/zones/isle.lua', ([[return { id = 'isle', name = '%s', challenges = {
    { id = 'isle.q', type = 'quiz', name = 'Q', ask = 'One?', options = { 'yes', 'no' }, answer = 1 } } }]]):format(name))
  W.reload()
end

local function run()
  assert(vim.env.VIMSY_TEST and W.room and W.room.id == 'lab.a', 'needs a home of its own, warped to the lab')
  local broken = {}
  for _, b in ipairs(D.broken) do broken[b.file] = b.err end
  assert(broken['syntax.lua']:match('^line 2: '), 'a file that does not parse: ' .. tostring(broken['syntax.lua']))
  assert(broken['shape.lua']:match('^id must be'), 'a bad id')
  assert(broken['clash.lua']:match('already$'), 'a zone id that is taken')
  assert(broken['thing.lua']:match('thing X'), 'a thing that is not a table')
  assert(#D.broken == 4 and D.zone.wreck.addon == 'wreck' and D.zone.lab.name == 'The Lab', 'what loads and what does not')

  assert(W.enter('wreck.a') and Sv.S.back.room == 'lab.a', 'sailing to an island remembers the way home')
  assert(not W.enter('wreck.b') and W.room.id == 'wreck.a' and ui.last_toast:match('broken'), 'a room that cannot be drawn')
  for _, id in ipairs({ 'wreck.quiz', 'wreck.trial' }) do
    P.start(id)
    assert(not P.cur and not W.trial and W.room.id == 'wreck.a' and W.f and not W.f.gone, id .. ' did not fail softly')
    assert(ui.last_toast:match('^This challenge is broken'), id .. ': ' .. tostring(ui.last_toast))
    local top
    for _, w in ipairs(ui.owners) do
      if vim.api.nvim_win_is_valid(w) then top = ui.all[w] end
    end
    assert(top == W.f, id .. ' left a window open: ' .. tostring(top and top.s.kind))
  end
  assert(W.enter('back') and W.room.id == 'lab.a', 'the door back')

  vim.fn.mkdir(U.home .. '/modules/isle/zones', 'p')
  isle('Isle')
  local z = D.zone.isle
  assert(z and z.addon == 'isle' and z.start == 'isle.hall' and D.badge['zone:isle'], 'a module installed while playing')
  assert(W.enter(z.start) and W.room == D.room['isle.hall'])
  isle('Isle Two')
  assert(W.room == D.room['isle.hall'] and W.room.name == 'Isle Two', 'a changed module shows where the player stands')
  vim.fn.delete(U.home .. '/modules/isle', 'rf')
  W.reload()
  assert(not D.zone.isle and not D.badge['zone:isle'] and W.room.id == 'lab.a', 'a removed module puts the player back ashore')

  Sv.S.room = 'isle.hall'
  G.play()
  assert(W.room.id == 'lab.a', 'a save in a room that is gone starts ashore')
end

vim.defer_fn(function()
  local ok, err = xpcall(run, debug.traceback)
  io.stdout:write(ok and 'MODULES OK\n' or 'MODULES FAIL: ' .. tostring(err) .. '\n')
  vim.cmd(ok and 'qa!' or 'cquit 1')
end, 200)
