-- The first lesson: Bit says "press `l`", and `l` both closes what Bit said and walks. A key held down
-- from before does not. Started by tests/run.sh in a throwaway home.
local api, ui, W, Sv = vim.api, require('vimsy.ui'), require('vimsy.world'), require('vimsy.save')

local function top()
  for i = #ui.owners, 1, -1 do
    if api.nvim_win_is_valid(ui.owners[i]) then return ui.all[ui.owners[i]] end
  end
end
local function kind() return top() and top().s.kind end

-- Typed keys are only read between callbacks, so the test is a coroutine that sleeps on a timer.
local co
local function sleep(ms)
  vim.defer_fn(function() coroutine.resume(co) end, ms)
  coroutine.yield()
end
local function send(keys, want, why)
  api.nvim_input(keys)
  for _ = 1, 100 do
    sleep(30)
    if want() then return end
  end
  error(why .. ': on top is ' .. tostring(kind()))
end

local function run()
  assert(vim.env.VIMSY_TEST, 'needs a home of its own')
  sleep(300)
  Sv.S.badges.owl = 1 -- else its card comes first between midnight and five
  send('<CR>', function() return kind() == 'ask' end, 'the title did not ask for a name')
  send('Robin<CR>', function() return kind() == 'say' end, 'Bit did not speak')
  local said, c = top(), W.c
  api.nvim_input('<CR><CR><CR>')
  sleep(200)
  assert(top() == said, 'Bit stopped before the last page')
  api.nvim_input('l')
  sleep(200)
  assert(top() == said and W.c == c, 'a key pressed at once closed the box')
  sleep(350)
  send('l', function() return W.c == c + 1 end, '`l` did not walk')
  assert(top() ~= said and kind() ~= 'card' and Sv.S.keys.l, 'something still waits for Enter')
  assert(ui.last_toast:find('new key `l`', 1, true), 'no note of the new key: ' .. tostring(ui.last_toast))
end

co = coroutine.create(function()
  local ok, err = pcall(run)
  io.stdout:write((ok and 'SAY OK' or 'SAY FAIL ' .. tostring(err)) .. '\n')
  vim.cmd(ok and 'qall!' or 'cquit')
end)
coroutine.resume(co)
