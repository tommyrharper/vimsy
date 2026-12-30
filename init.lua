-- Vimsy's own Neovim setup. Started by bin/vimsy with --clean, so it never
-- reads or changes the player's real Neovim config.
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h')
vim.g.vimsy_root = root
vim.opt.rtp:prepend(root)
vim.g.loaded_netrwPlugin = 1
vim.g.loaded_netrw = 1

local o = vim.o
o.mouse = ''
o.swapfile = false
o.laststatus = 0
o.showtabline = 0
o.ruler = false
o.showcmd = true
o.showmode = true
o.number = false
o.signcolumn = 'no'
o.wrap = false
o.scrolloff = 0
o.sidescrolloff = 0
o.belloff = 'all'
o.hidden = true
o.clipboard = ''
o.shortmess = o.shortmess .. 'IcsS'
o.fillchars = 'eob: '
o.timeoutlen = 800
o.expandtab = true
o.shiftwidth = 4
o.softtabstop = 4
o.autoindent = true
o.ignorecase = false
o.hlsearch = true
o.shell = 'sh'

-- After startup: Neovim puts the cursor back in its first window when it finishes loading.
vim.api.nvim_create_autocmd('VimEnter', { once = true, callback = function()
  if not vim.g.vimsy_nostart then require('vimsy').start() end
end })
