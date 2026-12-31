-- Writes what the server's page and decks need of the game's content to server/content.json.
-- nvim --clean --headless --cmd 'let g:vimsy_nostart = 1' -u init.lua -c 'luafile tools/export.lua'
-- EXPORT_OUT=path writes it elsewhere (tests/test_content.py).
local D, Sv, U = require('vimsy.data'), require('vimsy.save'), require('vimsy.util')

local out = { version = require('vimsy.net').version(), titles = Sv.TITLES, zones = {}, gems = {}, pets = {}, badges = {} }
for _, z in ipairs(D.zones) do
  local cs = {}
  for _, c in ipairs(z.challenges) do cs[#cs + 1] = { id = c.id, name = c.name, type = c.type } end
  local keys = {}
  for _, k in ipairs(D.keylist) do
    if k[4] == z.n then keys[#keys + 1] = { key = k[1], what = k[2] } end
  end
  out.zones[#out.zones + 1] = { id = z.id, n = z.n, name = z.name, optional = z.optional, island = z.addon and true or nil,
    needs = z.needs and z.needs[2], keys = keys[1] and keys, challenges = cs }
  for _, g in ipairs(z.gems or {}) do
    out.gems[#out.gems + 1] = { id = g.id, zone = z.id, cat = g.cat, t = g.t, q = g.q, a = g.a }
  end
end
for _, p in ipairs(D.pets) do
  out.pets[#out.pets + 1] = { id = p.id, zone = p.zone, name = p.name, glyph = p.glyph, how = p.how, fact = p.fact, art = p.art }
end
for _, b in ipairs(D.badges) do out.badges[#out.badges + 1] = { id = b.id, zone = b.zone, name = b.name, desc = b.desc } end

U.write(vim.env.EXPORT_OUT or (U.root .. '/server/content.json'), vim.json.encode(out, { indent = ' ', sort_keys = true }) .. '\n')
vim.cmd('qall!')
