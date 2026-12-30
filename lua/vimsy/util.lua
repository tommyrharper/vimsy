local fn = vim.fn
local M = {}

M.root = vim.g.vimsy_root
M.home = vim.env.VIMSY_HOME or (vim.env.HOME .. '/.vimsy')
M.test = vim.env.VIMSY_TEST == '1'

function M.chars(s) return fn.split(s, '\\zs') end

function M.w(s) return fn.strdisplaywidth(s) end

function M.read(path)
  local f = io.open(path, 'rb')
  if not f then return nil end
  local d = f:read('*a')
  f:close()
  return d
end

-- Written beside the file then renamed, so a crash never leaves half a save. `secret`: only this user may read it.
function M.write(path, data, secret)
  fn.mkdir(fn.fnamemodify(path, ':h'), 'p')
  local tmp = path .. '.tmp'
  local f = assert(io.open(tmp, 'wb'))
  if secret then fn.setfperm(tmp, 'rw-------') end
  f:write(data)
  f:close()
  assert(os.rename(tmp, path))
end

function M.json_read(path)
  local d = M.read(path)
  if not d then return nil end
  local ok, v = pcall(vim.json.decode, d, { luanil = { object = true, array = true } })
  return ok and type(v) == 'table' and v or nil
end

function M.json_write(path, v) M.write(path, vim.json.encode(v)) end

function M.after(ms, f)
  if M.test then ms = 0 end
  return vim.defer_fn(f, ms)
end

function M.today(t) return os.date('%Y-%m-%d', t) end

-- {{name}}, {{idea}} and the Lighthouse's {{user}}, {{box}} and {{fingerprint}}, in any text the player reads.
-- Two braces, so that a Python f-string in a lesson keeps its {name}.
function M.fill(text)
  local S = require('vimsy.save').S or {}
  local box = S.box or {}
  return (text:gsub('{{(%l+)}}', { name = S.name or 'friend', idea = S.idea or 'your app',
    user = box.user, box = box.url, fingerprint = box.fingerprint }))
end

-- `code` and *emphasis* spans; a space inside `code` never breaks a line.
local function styled(para, base)
  local out, hl = {}, base
  for _, ch in ipairs(M.chars(para)) do
    if ch == '`' then
      hl = hl == 'VimsyKey' and base or 'VimsyKey'
    elseif ch == '*' and hl ~= 'VimsyKey' then
      hl = hl == 'VimsyEm' and base or 'VimsyEm'
    else
      out[#out + 1] = { ch, hl, glue = ch == ' ' and hl == 'VimsyKey' }
    end
  end
  return out
end

-- Wraps marked-up text to `width`: a list of lines, each a list of {char, hl}.
-- A paragraph that starts with two spaces is code and is kept as it is.
function M.rich(text, width, base)
  local lines = {}
  for para in (M.fill(text) .. '\n'):gmatch('(.-)\n') do
    if para:sub(1, 2) == '  ' then
      local line = {}
      for _, ch in ipairs(M.chars(para)) do line[#line + 1] = { ch, 'VimsyCode' } end
      lines[#lines + 1] = line
    else
      local line, lw, word, ww = {}, 0, {}, 0
      local function flush()
        if ww == 0 then return end
        if lw > 0 and lw + 1 + ww > width then
          lines[#lines + 1] = line
          line, lw = {}, 0
        end
        if lw > 0 then
          line[#line + 1] = { ' ', base }
          lw = lw + 1
        end
        for _, c in ipairs(word) do line[#line + 1] = c end
        lw, word, ww = lw + ww, {}, 0
      end
      for _, c in ipairs(styled(para, base)) do
        if c[1] == ' ' and not c.glue then
          flush()
        else
          word[#word + 1] = c
          ww = ww + M.w(c[1])
        end
      end
      flush()
      lines[#lines + 1] = line
    end
  end
  return lines
end

-- {char, hl} lists to the {text, hl} segments ui.put draws.
function M.segs(line, upto)
  local out, cur = {}, nil
  for i, c in ipairs(line) do
    if upto and i > upto then break end
    if cur and cur[2] == c[2] then
      cur[1] = cur[1] .. c[1]
    else
      cur = { c[1], c[2] }
      out[#out + 1] = cur
    end
  end
  return out
end

function M.plain(text)
  local out = {}
  for _, c in ipairs(styled(M.fill(text), '')) do out[#out + 1] = c[1] end
  return table.concat(out)
end

function M.has(list, v)
  for _, x in ipairs(list or {}) do
    if x == v then return true end
  end
  return false
end

function M.count(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

return M
