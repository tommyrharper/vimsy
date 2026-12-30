-- The journal on disk: the same progress is the same bytes, a lost or broken file comes back,
-- and what git makes of the file is what the game goes on with. Started by tests/run.sh in a throwaway home.
local U, Sv, J = require('vimsy.util'), require('vimsy.save'), require('vimsy.journal')
local FILE = Sv.dir .. '/progress.json'

local function git(...)
  local r = vim.system({ 'git', '-C', Sv.dir, '-c', 'user.name=Robin', '-c', 'user.email=robin@example.com', ... }, { text = true }):wait()
  assert(r.code == 0, table.concat({ ... }, ' ') .. ': ' .. r.stderr)
end

local function run()
  assert(vim.env.VIMSY_TEST and vim.fn.isdirectory(Sv.dir) == 0, 'needs a home of its own')
  local S = Sv.load()
  S.name, S.xp, S.done['a.one'] = 'Robin', 10, { stars = 3 }
  Sv.save()
  local one = U.read(FILE)
  Sv.load()
  Sv.save()
  assert(U.read(FILE) == one, 'a second save changed the bytes')

  U.write(FILE, '{ "name": "Rob')
  assert(Sv.load().xp == 10, 'a broken file did not fall back on the copy')
  Sv.save()
  assert(U.read(FILE) == one, 'the broken file was not written again')

  git('init', '-q')
  git('add', '.')
  git('commit', '-qm', 'one')
  os.remove(FILE)
  os.remove(U.home .. '/progress.bak')
  S = Sv.load()
  assert(S.xp == 10, 'a lost file did not come back from the last commit')

  J.sync()
  S.flags.journal, S.done['a.two'] = true, { stars = 2 }
  Sv.save()
  assert(J.unsaved() == 1 and not J.saved(), 'one page should be uncommitted')
  git('add', '.')
  git('commit', '-qm', 'two')
  J.settle()
  assert(J.unsaved() == 0 and J.saved() and J.commits == 2, 'the commit was not seen')

  S.done['a.three'] = { stars = 1 }
  Sv.save()
  git('reset', '-q', '--hard')
  J.settle()
  assert(Sv.S == S and S.done['a.three'] == nil and S.done['a.two'], 'git reset --hard was not followed')

  -- With a remote, commits wait to be pushed.
  assert(J.unpushed == nil, 'no remote, nothing to push')
  local far = U.home .. '/far.git'
  assert(vim.system({ 'git', 'init', '-q', '--bare', far }):wait().code == 0)
  git('remote', 'add', 'origin', far)
  J.sync()
  assert(J.unpushed == 2 and J.due(), 'two commits the remote has not got')
  git('push', '-q', 'origin', 'HEAD')
  J.sync()
  assert(J.unpushed == 0 and not J.due(), 'the push was not seen')

  vim.fn.delete(Sv.dir .. '/.git', 'rf')
  J.sync()
  assert(J.unsaved() == 2 and J.commits == 0 and J.unpushed == nil, 'a lost repository leaves every page uncommitted')

  -- An island that opens is told once.
  local told, open = 0, 0
  for _, z in ipairs(require('vimsy.data').zones) do
    if z.addon then S.done[z.needs[1]], open = { stars = 1 }, open + 1 end
  end
  for _ = 1, 2 do
    for _, n in ipairs(Sv.give({})) do told = told + (n[1] == 'isles' and #n[2] or 0) end
  end
  assert(open > 0 and told == open, ('%d islands opened, %d told'):format(open, told))
end

local ok, err = pcall(run)
io.stdout:write(ok and 'SAVE OK\n' or 'SAVE FAIL: ' .. tostring(err) .. '\n')
vim.cmd(ok and 'qa!' or 'cquit 1')
