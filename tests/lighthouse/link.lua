-- The installed game meets its server, as its first minute of play does: a sync names the player there, the
-- server offers the Lighthouse, and the gate's fingerprint links it. Ends with LINK OK.
local Sv, N = require('vimsy.save'), require('vimsy.net')
Sv.load()
Sv.S.name = Sv.S.name or 'Robin'
local tries = 0
local function go()
  if Sv.S.flags.lighthouse and Sv.S.box then
    io.stdout:write('LINK OK\n')
    return vim.cmd('qall!')
  end
  tries = tries + 1
  if tries > 60 then
    io.stdout:write('LINK FAIL: the server never offered the Lighthouse\n')
    return vim.cmd('cquit')
  end
  N.sync()
  vim.defer_fn(go, 500)
end
go()
