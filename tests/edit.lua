-- Leaving or restarting an edit while a macro records stops the recording and types nothing.
-- Started by tests/run.sh in a throwaway home, with VIMSY_ZONES=tests/zones and VIMSY_WARP=lab.a.
local W, P = require('vimsy.world'), require('vimsy.play')
local api, fn = vim.api, vim.fn
local function lines(buf) return table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), '|') end

local function send(keys)
  api.nvim_feedkeys(vim.keycode(keys), 't', false)
  coroutine.yield()
end

local function run()
  assert(vim.env.VIMSY_TEST and W.room and W.room.id == 'lab.a', 'needs a home of its own, warped to the lab')
  local map, r, c = lines(W.buf), W.r, W.c
  for _, mode in ipairs({ 'n', 'i' }) do
    for _, way in ipairs({ '<Space>r', '<Space>q', ':q<CR>', 'close' }) do
      local what = mode .. ' ' .. way
      P.run({ id = 'lab.macro', type = 'edit', name = 'Macro', start = { 'aa', 'bb' }, goal = { 'cc' }, solve = 'x', macro = true }, function() end)
      coroutine.yield()
      local buf = P.screen.buf
      send(mode == 'n' and 'qaj' or 'qajix')
      assert(fn.reg_recording() == 'a' and fn.mode() == mode, what .. ': not recording in the right mode')
      if way == 'close' then
        api.nvim_win_close(P.screen.win, true)
        coroutine.yield()
      else
        send((mode == 'i' and '<C-o>' or '') .. (way:match('^<Space>') or way))
        if way:match('^<Space>') then send(way:sub(-1)) end
      end
      assert(fn.reg_recording() == '', what .. ': still recording')
      assert(fn.mode() == 'n', what .. ': mode ' .. fn.mode())
      if way:match('r$') then
        assert(lines(buf) == 'aa|bb', what .. ': the text is ' .. lines(buf))
        send('<Space>')
        send('q')
      end
      assert(not P.cur and api.nvim_get_current_buf() == W.buf, what .. ': not back on the map')
      assert(lines(W.buf) == map and W.r == r and W.c == c, what .. ': something was typed into the map')
    end
  end
end

local co = coroutine.create(run)
local function step()
  local ok, err = coroutine.resume(co)
  if ok and coroutine.status(co) ~= 'dead' then return vim.defer_fn(step, 100) end
  io.stdout:write(ok and 'EDIT OK\n' or 'EDIT FAIL: ' .. tostring(err) .. '\n')
  vim.cmd(ok and 'qa!' or 'cquit 1')
end
vim.defer_fn(step, 300)
