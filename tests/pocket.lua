-- Pocket Island's crate: made at the Dock once the Lighthouse is linked, cloned, and updated with `git pull`
-- when the game brings a newer island. Started by tests/run.sh in a throwaway home.
local U, Sv, D = require('vimsy.util'), require('vimsy.save'), require('vimsy.data')
local P, G = require('vimsy.play'), require('vimsy')

local function dock(cmd)
  G.dock()
  local job = P.screen.job
  vim.fn.chansend(job, cmd .. '\nexit\n')
  assert(vim.wait(20000, function() return vim.fn.jobwait({ job }, 0)[1] ~= -1 and not P.cur end, 50), 'the Dock did not close: ' .. cmd)
end

local function run()
  assert(vim.env.VIMSY_TEST, 'needs a home of its own')
  -- A game of its own to update: the real one's shell, and a copy of the island.
  local root, crate = U.home .. '/root', U.home .. '/boathouse/pocket.git'
  vim.fn.mkdir(root .. '/samples', 'p')
  vim.uv.fs_symlink(U.root .. '/shell', root .. '/shell')
  vim.fn.system({ 'cp', '-R', U.root .. '/samples/pocket', root .. '/samples/pocket' })
  U.root = root

  dock('true')
  assert(vim.fn.isdirectory(crate) == 0, 'no crate before the Lighthouse is linked')
  Sv.S.done['lighthouse.knock'] = { stars = 3 }
  dock('git clone ../boathouse/pocket.git')
  assert(D.zone.pocket and D.zone.pocket.addon == 'pocket', 'the island is on the map')
  local function commits() return vim.trim(vim.fn.system({ 'git', '-C', crate, 'rev-list', '--count', 'main' })) end
  dock('true')
  assert(commits() == '1', 'nothing new, no commit: ' .. commits())

  local file = root .. '/samples/pocket/zones/pocket.lua'
  U.write(file, (U.read(file):gsub("name = 'Pocket Island'", "name = 'Pocket Island 2'", 1)))
  dock('cd pocket && git pull')
  assert(commits() == '2' and D.zone.pocket.name == 'Pocket Island 2', 'a newer island arrives with git pull')
end

vim.defer_fn(function()
  local ok, err = xpcall(run, debug.traceback)
  io.stdout:write(ok and 'DOCK OK\n' or 'DOCK FAIL: ' .. tostring(err) .. '\n')
  vim.cmd(ok and 'qa!' or 'cquit 1')
end, 200)
