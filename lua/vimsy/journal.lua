-- The journal as a git repository: what is committed, what is not, and the mission that commits it.
-- The rule starts with the flag `journal`, which the mission that teaches it gives.
local fn = vim.fn
local U, Sv, ui = require('vimsy.util'), require('vimsy.save'), require('vimsy.ui')
-- CAP: new challenges wait once this many finished ones are not in the last commit.
local J = { CAP = tonumber(vim.env.VIMSY_CAP) or 5, head = {}, far = {}, commits = 0 }

local function git(...)
  -- Without a .git of its own, git would answer for a repository further up.
  if fn.isdirectory(Sv.dir .. '/.git') == 0 or fn.executable('git') == 0 then return end
  local r = vim.system({ 'git', '-C', Sv.dir, ... }, { text = true }):wait()
  return r.code == 0 and r.stdout or nil
end
J.git = git

-- progress.json as a commit holds it, and the challenges it has down as done.
local function page(rev)
  local ok, p = pcall(vim.json.decode, git('show', rev .. ':progress.json') or '', { luanil = { object = true, array = true } })
  return ok and type(p) == 'table' and p or {}
end

local function ids(p)
  local t = {}
  for id in pairs(type(p.done) == 'table' and p.done or {}) do t[id] = true end
  return t
end

-- Reads the last commit, and the newest one a remote holds. Kept in memory: conditions are asked on every redraw.
function J.sync()
  J.far, J.unpushed = {}, nil
  J.commits = tonumber(vim.trim(git('rev-list', '--count', 'HEAD') or '')) or 0
  if (git('remote') or '') ~= '' then
    -- The commits no branch over there holds yet.
    J.unpushed = tonumber(vim.trim(git('rev-list', '--count', 'HEAD', '--not', '--remotes') or '')) or 0
    local far = vim.trim(git('rev-list', '-1', '--remotes') or '')
    if far ~= '' then J.far = ids(page(far)) end
  end
  local p = page('HEAD')
  J.head = ids(p)
  -- A commit made since the journal became hers to keep.
  J.kept = type(p.flags) == 'table' and p.flags.journal == true
end

-- After a terminal mission: git, or her own hand, may have changed the journal.
function J.settle()
  Sv.reload()
  J.sync()
end

-- Pages: finished challenges the last commit does not hold.
function J.unsaved()
  local S, n = Sv.S, 0
  if not S.flags.journal then return 0 end
  for id in pairs(S.done) do
    if not J.head[id] then n = n + 1 end
  end
  return n
end

function J.pages(n) return n == 1 and '1 page' or n .. ' pages' end

function J.saved() return J.kept end

function J.full() return J.unsaved() >= J.CAP end

function J.commits_n(n) return n == 1 and '1 commit' or n .. ' commits' end

-- Something to save: pages to commit, or commits the remote has not got.
function J.due() return J.unsaved() > 0 or (J.unpushed or 0) > 0 end

local CLEAN = 'git rev-parse -q --verify HEAD >/dev/null && test -z "$(git status --porcelain)"'
local PUSHED = '[ -z "$(git remote)" ] || [ "$(git rev-list --count HEAD --not --remotes)" = 0 ]'

-- With a remote (the Boatyard adds one) a save is a commit and a push.
local function mission()
  local n, lost, far = J.unsaved(), fn.isdirectory(Sv.dir .. '/.git') == 0, J.unpushed ~= nil
  return { id = 'journal.save', type = 'shell', name = 'Save Your Journal', who = 'git', real = true, at = 'journal', plain = true,
    needs = { 'git' },
    brief = lost and 'This folder is your journal, but it is not a git repository any more. Start one again with `git init`, then `git add .` and `git commit -m "a fresh start"`.'
      or ('This folder is your journal%s. `git status` shows what changed, `git add .` stages it all, and `git commit -m "what you did"` keeps it.%s')
        :format(n > 0 and (', with *%s* not committed yet'):format(J.pages(n)) or '', far and ' Then `git push` sends your commits to the remote.' or ''),
    goals = { { sh = CLEAN, say = 'Commit every change in your journal' },
      far and { sh = PUSHED, say = 'Send your commits to the remote: `git push`' } or nil },
    hints = { 'See what changed since your last commit:  git status',
      'Stage every change:  git add .',
      'Then commit, with a message of your own:  git commit -m "what you did"',
      'No repository here? Start one:  git init',
      'Git asks who you are? Run the two lines it shows you, with your own name and email.',
      far and 'Committed? Then send it:  git push   If that fails, read what git says: it often names the fix.  git remote -v  shows where it is trying to go.'
        or 'In order:  git add .   then   git commit -m "what you did"',
      far and 'In order:  git add .   then   git commit -m "what you did"   then   git push' or nil },
    solve = { 'git init -q', 'git add .', 'git commit -qm "Bot saves"', far and 'git push -q' or nil } }
end

-- Opens a terminal in the journal to commit. done(true) when few enough pages are left to go on.
function J.save(done)
  done = done or function() end
  Sv.save()
  J.sync() -- she may have committed in a terminal of her own
  if J.commits > 0 and git('status', '--porcelain') == '' and (J.unpushed or 0) == 0 then
    ui.toast('Nothing to commit: your journal is up to date.', 'VimsyGood')
    return done(true)
  end
  local before, behind = J.commits, J.unpushed or 0
  require('vimsy.play').run(mission(), function()
    local n, up = J.unsaved(), J.unpushed or 0
    if n > 0 then
      ui.toast(('± %s still to commit.'):format(J.pages(n)), 'VimsyOrange')
    elseif up > 0 then
      ui.toast(('↑ %s not pushed yet.'):format(J.commits_n(up)), 'VimsyOrange')
    elseif J.commits > before then
      ui.toast((J.unpushed and 'Committed and pushed! That is commit %d.' or 'Committed! That is commit %d.'):format(J.commits), 'VimsyGood')
    elseif behind > 0 then
      ui.toast('Pushed! The remote has every commit now.', 'VimsyGood')
    end
    done(n < J.CAP)
  end)
end

-- Before a new challenge, with the journal full.
function J.ask(done)
  require('vimsy.world').say(('Not so fast, {{name}}! Your journal has *%s* not committed, and that is my limit. Let us save now.')
    :format(J.pages(J.unsaved())), { who = 'git', done = function() J.save(done) end })
end

return J
