-- Badges. test(S, Sv) earns one by itself; the rest are challenge rewards.
-- Each zone also gets a badge of its own, added in data/init.lua. zone: counted only once that zone is open.
local U = require('vimsy.util')

local function typed(kind, n, nohint)
  return function(S)
    local D, c = require('vimsy.data'), 0
    for id, d in pairs(S.done) do
      local ch = D.challenge[id]
      if ch and ch.type == kind and (not nohint or (d.hints or 0) == 0) then c = c + 1 end
    end
    return c >= n
  end
end
local function three(n)
  return function(S)
    local c = 0
    for _, d in pairs(S.done) do
      if d.stars == 3 then c = c + 1 end
    end
    return c >= n
  end
end
-- Islands with everything on them done, or only landed on.
local function isles(n, landed)
  return function(S)
    local c = 0
    for _, z in ipairs(require('vimsy.data').zones) do
      local all = z.addon and (not landed or S.flags['seen:' .. z.start])
      for _, ch in ipairs(all and not landed and z.challenges or {}) do all = all and S.done[ch.id] end
      if all then c = c + 1 end
    end
    return c >= n
  end
end
local function commits(n)
  return function() return require('vimsy.journal').commits >= n end
end

return {
  { id = 'steps', name = 'First Steps', desc = 'Found all four walking keys.',
    test = function(S) return S.keys.h and S.keys.j and S.keys.k and S.keys.l end },
  { id = 'saver', name = 'Safe Keeping', desc = 'Saved with :w.', test = function(S) return S.flags['cmd:w'] end },
  { id = 'escape', name = 'Escape Artist', desc = 'Quit Vim with :q. Many never find the way out.',
    test = function(S) return S.flags['cmd:q'] end },
  { id = 'hello', name = 'Hello, World', desc = 'Ran your first program.', test = typed('code', 1) },
  { id = 'shelly', name = 'Shell Shocked', desc = 'Finished your first terminal mission.', test = typed('shell', 1) },
  { id = 'coder10', name = 'Ten Programs', desc = 'Solved 10 code puzzles.', test = typed('code', 10) },
  { id = 'coder40', name = 'Forty Programs', desc = 'Solved 40 code puzzles.', test = typed('code', 40) },
  { id = 'nohint', name = 'All By Myself', desc = 'Solved 10 code puzzles without a hint.', test = typed('code', 10, true) },
  { id = 'coder90', name = 'Ninety Programs', desc = 'Solved 90 code puzzles.', test = typed('code', 90) },
  { id = 'shell15', name = 'Command Line Local', desc = 'Finished 15 terminal missions.', test = typed('shell', 15) },
  { id = 'star10', name = 'Stargazer', desc = 'Earned 10 stars.', test = function(_, Sv) return Sv.stars() >= 10 end },
  { id = 'star50', name = 'Constellation', desc = 'Earned 50 stars.', test = function(_, Sv) return Sv.stars() >= 50 end },
  { id = 'star150', name = 'Galaxy', desc = 'Earned 150 stars.', test = function(_, Sv) return Sv.stars() >= 150 end },
  { id = 'star300', name = 'Universe', desc = 'Earned 300 stars.', test = function(_, Sv) return Sv.stars() >= 300 end },
  { id = 'perfect10', name = 'Sharp', desc = 'Three stars on 10 challenges.', test = three(10) },
  { id = 'perfect50', name = 'Flawless', desc = 'Three stars on 50 challenges.', test = three(50) },
  { id = 'shard40', name = 'Shiny Things', desc = 'Picked up 40 shards.', test = function(S) return (S.shards or 0) >= 40 end },
  { id = 'shard150', name = 'Magpie', desc = 'Picked up 150 shards.', test = function(S) return (S.shards or 0) >= 150 end },
  { id = 'gem20', name = 'Pocket Full', desc = '20 gems in the chest.', test = function(S) return U.count(S.gems) >= 20 end },
  { id = 'gem60', name = 'Treasure Hunter', desc = '60 gems in the chest.', test = function(S) return U.count(S.gems) >= 60 end },
  { id = 'gem150', name = 'Dragon Hoard', desc = '150 gems in the chest.', test = function(S) return U.count(S.gems) >= 150 end },
  { id = 'gem300', name = 'Crown Jewels', desc = '300 gems in the chest.', test = function(S) return U.count(S.gems) >= 300 end },
  { id = 'pets3', name = 'Animal Friend', desc = 'Three bytelings follow you.', test = function(S) return U.count(S.pets) >= 3 end },
  { id = 'pets10', name = 'Zookeeper', desc = 'Ten bytelings follow you.', test = function(S) return U.count(S.pets) >= 10 end },
  { id = 'isle3', name = 'Island Hopper', desc = 'Set foot on three islands.', test = isles(3, true) },
  { id = 'isle1', name = 'Castaway', desc = 'Finished everything on an island.', test = isles(1) },
  { id = 'isle5', name = 'Old Salt', desc = 'Finished everything on five islands.', test = isles(5) },
  { id = 'isle9', name = 'Ruler of the Waves', desc = 'Finished everything on nine islands.', test = isles(9) },
  { id = 'isle15', name = 'Seven Seas', desc = 'Finished everything on fifteen islands.', test = isles(15) },
  { id = 'pets20', name = 'Noah', desc = 'Twenty bytelings follow you.', test = function(S) return U.count(S.pets) >= 20 end },
  { id = 'streak3', name = 'Warming Up', desc = 'Played 3 days in a row.', test = function(S) return (S.streak.best or 0) >= 3 end },
  { id = 'streak7', name = 'On Fire', desc = 'Played 7 days in a row.', test = function(S) return (S.streak.best or 0) >= 7 end },
  { id = 'streak30', name = 'Unstoppable', desc = 'Played 30 days in a row.', test = function(S) return (S.streak.best or 0) >= 30 end },
  { id = 'lvl5', name = 'Level 5', desc = 'Reached level 5.', test = function(S, Sv) return Sv.level(S.xp) >= 5 end },
  { id = 'lvl10', name = 'Level 10', desc = 'Reached level 10.', test = function(S, Sv) return Sv.level(S.xp) >= 10 end },
  { id = 'lvl15', name = 'Vim Wizard', desc = 'Reached level 15.', test = function(S, Sv) return Sv.level(S.xp) >= 15 end },
  { id = 'bonk', name = 'Hard Head', desc = 'Walked into 50 walls.', test = function(S) return (S.stats.bonks or 0) >= 50 end },
  { id = 'drill5', name = 'Sharp Memory', desc = 'Did the daily drill 5 times.', test = function(S) return (S.stats.drills or 0) >= 5 end },
  { id = 'commit5', name = 'Good Habits', desc = 'Made 5 commits in your journal.', test = commits(5) },
  { id = 'commit25', name = 'Paper Trail', desc = 'Made 25 commits in your journal.', test = commits(25) },
  { id = 'commit60', name = 'Small Commits, Often', desc = 'Made 60 commits in your journal.', test = commits(60) },
  { id = 'owl', name = 'Night Owl', desc = 'Played after midnight.', test = function() return tonumber(os.date('%H')) < 5 end },
  { id = 'remote', zone = 'lighthouse', name = 'Remote Control', desc = 'Logged in to another computer with ssh.' },
  { id = 'liftoff', zone = 'lighthouse', name = 'We Have Liftoff', desc = 'Put your own page on the internet.' },
  { id = 'graduate', name = 'Graduate', desc = 'Opened LazyVim, ready for the real thing.' },
}
