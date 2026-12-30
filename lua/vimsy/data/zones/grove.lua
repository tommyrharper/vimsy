-- Zone 6: git on the practice island, and the q key (macros).

-- Every git mission gets its own .gitconfig: branches start as main, and no pager
-- (one would trap a beginner in the small pane).
local function gitconfig(...)
  local c = { '[init]', '\tdefaultBranch = main', '[core]', '\tpager = cat' }
  for _, l in ipairs({ ... }) do c[#c + 1] = l end
  return c
end
local YOU = gitconfig('[user]', '\tname = You', '\temail = you@vimsy.example')

-- First lines of a setup: only the sandbox's own git config, and the player's name on their commits.
local ME = [[
export XDG_CONFIG_HOME="$PWD/.config"
IFS= read -r me <<'VIMSY'
{{name}}
VIMSY
git config --global user.name "$me"
]]

local SLIP = 'A slip while the tape runs? `q` stops it. Then `Space` and *Start over*, and record afresh: `qa` wipes the old tape.'

return {
  id = 'grove', n = 6, name = 'Git Grove', start = 'grove.path', badge = 'Branch Manager',
  goals = {
    { { key = 'q' }, 'Pick up the golden q on the path' },
    { 'grove.tape', 'Try the q on the tree stump: the first ?' },
    { 'grove.first', 'Cross the brook to Twig, the T, and his ?' },
    { 'seen:grove.hollow', 'Past the gate → and into the hollow oak' },
    { 'grove.who', 'Twig has a mystery: the ? on the bottom shelf' },
    { 'grove.q1', 'Walk into Twig, the T, for three questions' },
    { 'grove.diff', 'Up the hatch: who scribbled on the nut map?' },
    { 'grove.undo', 'Top shelf: the last ? in the hollow' },
    { 'seen:grove.canopy', 'Climb the ladder ↑ to the canopy' },
    { 'grove.swing', 'Swing on the vines: the first ?' },
    { 'grove.branch', 'Through the trunk: grow a branch at the next ?' },
    { 'grove.hoard', 'Leap the vines and tidy the hoard: the last ?' },
    { 'seen:grove.end', 'Over the rope bridge → to the Great Tree' },
    { 'grove.changed', 'A penguin? Linus has set a puzzle: the ?' },
    { 'grove.q2', 'Walk into Linus, the L, by the pond' },
    { 'grove.merge', 'Bring Branch home: the å out on the limb' },
    { 'grove.journal', 'Start a journal of your own: the ? by Twig' },
    { { saved = true }, 'Save a page yourself: Space, then j, then s' },
    { 'seen:lagoon.shore', 'Take the trail → down to Loop Lagoon' },
  },
  rooms = {
    {
      id = 'grove.path', name = 'The Mossy Path',
      map = {
        '%%%%%%%%%%%%%%%%%%%%%%%%~~%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
        '%%%%%%%%,,,%,,,%%%%%%%%%%~~%%%%%%%%%%%%%%%%%,,,*,,%%%%%%%%%%%%%%%%',
        '%%%%%,,,,,*%,,,,,%%%%%,,,,~~,,,,%%%%%%%%,,,,,,,,,,,,%%%%%%%%%%%%%%',
        '%%%,,,,,,,,%,,,,,,,%%,,,,,,~~,,,,,,,,,,,,,T,,,,,,,,,,,%%%%%%%%%%%%',
        '<@,,,,,,,,,q,,,,,1,,,,,,,nut~~nut,,,,,,,,,,2,,,,,,C,,,,,|,,,,,,,,>',
        '%%%,,,,,,,,%,,,,,,,%%,,,,,,,,~~,,,,,,,,,,,,,,,,,,,,,,,%%%%%%%%%%%%',
        '%%%%%,,,,,,%,,,,,%%%%%,,,*,,,,~~,,,,%%%%,,,,,,,,,,,,%%%%%%%%%%%%%%',
        '%%%%%%%%,,,%,,,%%%%%%%%%%%%%%%%~~%%%%%%%%%%%,,,*,,%%%%%%%%%%%%%%%%',
        '%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%~~%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
      },
      tip = 'No bridge here. Stand on the left *nut* and press `w` to leap the brook.',
      intro = {
        say = {
          'Git Grove, {{name}}. Breathe in: moss, bark, and a faint smell of hazelnuts. Nothing is ever lost in this wood. A squirrel called *Twig* sees to that.',
          'First, though: a golden `q` is lying on the path ahead. Pick it up. It is the laziest key in all of Vim, and I mean that as high praise.',
        },
      },
      things = {
        ['<'] = { exit = 'town.end', g = '←' },
        q = { rune = 'q', say = {
          'A golden `q`: Vim\'s tape recorder. `qa` starts recording every key you press, onto a tape called `a`. Press `q` again and it stops.',
          'Then `@a` plays the tape: Vim presses all those keys again, for you. To remember them: `q` *cues* the tape, and `@a` plays what is *at a*.',
          'A recording like that is called a *macro*. There is a job for one on the tree stump just ahead: the `?`.',
        } },
        ['1'] = { spot = 'grove.tape' },
        T = { npc = 'git', talk = {
          { when = { no = 'grove.first' }, say = {
            'Oh! A visitor. I am Twig. Mind where you step: there is a nut under nearly everything.',
            'Each time something goes *right*, I bury a nut to mark the spot. If it all goes wrong later, I dig the nut up, and I am back where things still worked.',
            'Programmers call my trick *git*. Come, bury a nut of your own: the `?` at my feet.',
          } },
          { say = 'One nut down! The rest of my hoard is in my hollow, through the gate to the east.' },
        } },
        ['2'] = { spot = 'grove.first', who = 'git', say = {
          '`git` is a program. It watches a folder and takes a snapshot of it whenever you ask. A snapshot is called a *commit*: a save point you can always go back to.',
          'A folder that git watches is a *repository*. Saving in one takes two steps: `git add` puts a file in the basket, then `git commit` snaps whatever is in the basket, with a note.',
          'Two steps, so that *you* choose what goes into each save. Every command is listed at the top. Off you go!',
        } },
        C = { npc = 'shell', talk = {
          { when = { no = 'grove.first' }, say = 'Ahoy! Aye, they let me into the woods: somebody has to mind the prompt. `git` is a program like `ls` or `cat`, only chattier. You type `git`, then what you want of it: `git status`, `git add`, and so on.' },
          { say = 'Lost in a repository? `git status` is your compass: it is always safe to ask. And `hint` still works, sailor.' },
        } },
        ['|'] = { gate = { done = { 'grove.tape', 'grove.first' } }, say = 'Twig keeps this gate shut until both `?` on the path are done.' },
        ['>'] = { exit = 'grove.hollow' },
      },
    },
    {
      id = 'grove.hollow', name = 'Twig\'s Hollow', who = 'git',
      map = {
        '######################################',
        '#__$____odd_nuts_3__________##########',
        '#___________________________|_______>#',
        '#########]############################',
        '#___maps_________2__________________*#',
        '#____________________________________#',
        '###########################[##########',
        '#_nuts_T________1____more_nuts_______#',
        '<@__________________________________*#',
        '######################################',
      },
      tip = 'Three shelves. Finish a shelf and the hatch `▒` above it opens.',
      intro = {
        say = {
          'Welcome to my hollow! Three shelves of nuts, and a hatch between each.',
          'Start down here, at the `?`. Somebody has been signing my saves with a very odd name, and I would like to know who.',
        },
      },
      things = {
        ['<'] = { exit = 'grove.path', g = '←' },
        T = { npc = 'git', talk = {
          { when = { no = 'grove.who' }, say = 'First the `?` on this shelf. Then come back to me: I have three questions for you.' },
          { when = { no = 'grove.q1' }, start = 'grove.q1', say = 'So the mysterious stranger was *you*! Good, that is settled. Now, three quick questions while the nuts are fresh.' },
          { say = 'Up you go! The hatches open as you work, and the ladder at the very top climbs to the canopy.' },
        } },
        ['1'] = { spot = 'grove.who', who = 'git', say = {
          'Git signs every save: a name and an email, written into the commit. Look in my log and you will see who signed your first nut: *A Mysterious Stranger*.',
          'That was you! Nobody had told git your name. Tell it now. Any email will do in here: it is only a label, and nothing is sent anywhere.',
          'This is the practice island\'s own git, mind. You will set the same two for real soon: the day you start a journal of your own.',
        } },
        ['['] = { gate = 'grove.q1', say = 'The hatch is stuck. Twig has three questions first: walk into the `T`.' },
        ['2'] = { spot = 'grove.diff', who = 'git', say = {
          'Disaster! A magpie has been at my nut map. Something on it has changed, and I cannot tell what. Git can: `git diff` compares the folder with the last save.',
          'Skip its first few lines of fuss. Then look for a red line that starts with `-`: that is the line as it was *saved*. A green one with `+` is the line as it is *now*.',
        } },
        [']'] = { gate = 'grove.diff', say = 'This hatch opens once the nut map is safe again: the `?` on this shelf.' },
        ['3'] = { spot = 'grove.undo', who = 'git', say = {
          'Red, green, red, green. I ask `git status` forty times a day, and the colour always tells me what comes next.',
          'Teach that to a little program, and I can stop counting on my toes.',
        } },
        ['$'] = { chest = { xp = 10, gems = { 'grove.pager' } },
          say = 'A note, wrapped round a walnut: "Out in the wide world, a `git log` longer than the screen shows one screenful and waits. Space shows more. `q` gets you out." Sound advice.' },
        ['|'] = { gate = 'grove.undo', say = 'The ladder to the canopy is past this hatch. One `?` left up here.' },
        ['>'] = { exit = 'grove.canopy', g = '↑' },
      },
    },
    {
      id = 'grove.canopy', name = 'The Canopy',
      map = {
        '%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
        ';;%%%%%%%%%%%;;;;;###;;;;;%%%%%%%%%%%%%;;;;;;$;;;;;;;%%%%%%%%%%%%%;;;;',
        ';;%    1    %;;;;;###;;;;;%  S  2 leap;;;;;stash;;;;;%     3     %;;;;',
        ';;%         %;;;;;###;;;;;%           %;;;;;;*;;;;;;;%           %;;;;',
        ';;<@         ======[======             vine;;;;;;vine            |===>',
        ';;%         %;;;;;###;;;;;%           %;;;;;;;;;;;;;;%           %;;;;',
        ';;%%%%%%%%%%%;;;;;###;;;;;%%%%%%%%%%%%%;;;;;;;;;;;;;;%%%%%%%%%%%%%;;;;',
        '%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
      },
      tip = 'Where the planks stop, leap: `w` hops from one *vine* to the next.',
      intro = {
        say = {
          'The canopy! Planks, rope, and a long way down. Do not look down.',
          'Up here Twig grows *branches*: a way to try a daring idea without touching what already works. And the quick way about is by vine.',
        },
      },
      things = {
        ['<'] = { exit = 'grove.hollow', g = '↓' },
        ['1'] = { spot = 'grove.swing' },
        ['['] = { gate = 'grove.swing', say = 'The door in the trunk is roped shut until you have had a go on the vines: the `?` behind you.' },
        S = { sign = 'Scratched into the bark: "No bridge to my stash. I stand on *leap* and press `w`. And `b` leaps me home."' },
        ['2'] = { spot = 'grove.branch', who = 'git', say = {
          'A plan that works is precious. So when I want to try something daring, I grow a *branch*: a line of saves of its own, off to one side. The trunk never feels a thing.',
          'The trunk is the branch git gives you first, called `main`. `git branch` grows a new one, and `git switch` hops between them. Watch what the file does when you hop back.',
        } },
        ['3'] = { spot = 'grove.hoard', who = 'git', say = 'My hoard list is a mess. I want it as a little program that prints itself, and every line needs the same three fiddly changes. A job for your `q`, I think.' },
        ['$'] = { chest = { xp = 15 }, say = 'Twig\'s secret stash: the best hazelnuts in the grove. And home again: `b` leaps back the way you came.' },
        ['|'] = { gate = { done = { 'grove.branch', 'grove.hoard' } }, say = 'The rope bridge is tied shut until both `?` over here are done.' },
        ['>'] = { exit = 'grove.end' },
      },
    },
    {
      id = 'grove.end', name = 'The Great Tree',
      map = {
        '%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
        '%,,,*,,,,,,,,,,,,,,,,%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%,,,,*,,%%%%%%%',
        '%,,,,,,,,,,,,,,,,,%%%%%%%%%%%%%%%%%%%%+==========M;;;%,,,,,,,%%%%%%%',
        '%,,,,,,,,,,,,,,,%%%%%%%%%%%%%%%%%%%%%%!;;;;;;;;;;;;;;%,,,,,,,%%%%%%%',
        '%,,,,,,,,,,,,,,,,%%%%%%%%%##%%%%%%%%%%[%%%%%%%%%%%%%%%,,%%%%%%%%%%%%',
        '%,,,,,,,,,,,,,,,,,,,%%%%%%##%%%%%%,,,,!,,,,,,,,,,,,,,,,,%%,TJ,%%%%%%',
        '<@,,,,,,,,,,,,,,,,,,,,,,,,##,,,,,,,,,,,,,,,,,,,,,,,,,,,,,|x,,,,]},,>',
        '%,,,~~~~~~,,,,,,,,,,,,,,,,##,,,,,,,,,,,,,,,,,,,,,,,,,,,,%%%%%%%%%%%%',
        '%,,~~~~~~~~,L,,,1,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,%%%%%%%',
        '%,,,~~~~~~,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,*,,,,,,,,,,,,,,,,%%%%%%%',
        '%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
      },
      tip = 'The limb of the Great Tree is reached by the ladder `║` on its far side.',
      intro = {
        say = {
          'The Great Tree: the oldest in the grove. And is that a *penguin* by the pond?',
          'That is Linus. He made git. He looks grumpy, but then he always does. Go and say hello.',
        },
      },
      things = {
        ['<'] = { exit = 'grove.canopy', g = '←' },
        L = { npc = 'linus', talk = {
          { when = { no = 'grove.changed' }, say = {
            'A visitor. Fine. I am Linus. I made git in 2005, in about ten days, because nothing else was good enough for my other project.',
            'Twig runs it now, and half the world uses it. Before you go near the Great Tree, show me that you can think: the `?` beside me.',
          } },
          { when = { no = 'grove.q2' }, start = 'grove.q2', say = 'Not bad. Three questions, and then the tree is all yours.' },
          { when = { no = 'grove.merge' }, say = 'See the limb on the far side of the tree? Somebody grew that branch weeks ago and never joined it back. A monkey has been living out there ever since. The ladder is past the trunk.' },
          { say = 'Merged, and nobody cried. Twig is waiting on the trail east, with one last job for you. Take the monkey along: it knows its way round a tree.' },
        } },
        ['1'] = { spot = 'grove.changed', who = 'linus', say = 'You have used `git diff`. At its heart it is one question, asked of every line. Write the question. No, I am not going to help. Well. There are hints.' },
        ['['] = { gate = 'grove.q2', say = 'Linus is watching the ladder. Walk into the `L` by the pond first.' },
        M = { spot = 'grove.merge', g = 'å', who = 'branch', say = {
          'Ook! Ook? (Branch the monkey has built a whole life out on this limb: a hammock, a banana store, a view.)',
          '(But the limb was never joined to the trunk, and so nothing Branch has made counts as part of the tree. In git, joining a branch back is called *merging*.)',
        } },
        ['|'] = { gate = 'grove.merge', say = 'The trail east opens once Branch is home: the `å` out on the limb.' },
        x = { trigger = { say = {
          'Branch is home, and the Great Tree has one more ring. You can save, go back, branch off and join up again. That is most of what git is for.',
          'And all of it was practice, {{name}}, on Twig\'s own nuts. He is waiting just ahead, looking like a squirrel with a plan.',
        } } },
        T = { npc = 'git', talk = {
          { when = { no = 'grove.journal' }, say = {
            'Home at last, that monkey! And every command was typed by you, {{name}}. I only covered my eyes once.',
            'One more thing before you go: *your own journal*. Every nut so far was mine, in my nest. The next save is yours, and it starts at the `?` right beside me.',
          } },
          { when = { no = { saved = true } }, say = {
            'See the `± 1` at the top of the screen? Finishing my lesson was a page of its own, and that page is not in your journal yet.',
            'Press `Space` for the menu, then `j` for your journal, then `s` to save. The same two moves: `git add .`, then `git commit -m "..."`.',
          } },
          { say = 'Saved, signed and safe. The journal is yours to keep now, {{name}}. I shall look in on it now and then. Squirrels are nosy.' },
        } },
        J = { spot = 'grove.journal', who = 'git', say = {
          'Everything you have done on this island is written down in a folder on your computer: your *journal*. Until today the island has minded it for you.',
          'From now on you keep it yourself, the way programmers keep their work: with git. No practice nest this time. This is your real computer, so sign with your real name.',
        } },
        [']'] = { gate = 'grove.journal', who = 'git', say = 'Not so fast, {{name}}! Nobody leaves my grove without a journal of their own. Yours starts at the `?` right beside me.' },
        ['}'] = { gate = { done = 'grove.journal', saved = true }, who = 'git', say = {
          'One nut short! Finishing my lesson was a new page, and that page is not in your journal yet. See the `± 1` at the top of the screen?',
          'Press `Space` for the menu, then `j` for your journal, then `s` to save. It is the two moves you know: `git add .`, then `git commit -m "..."`. Then this rope comes down.',
        } },
        ['>'] = { exit = 'lagoon.shore' },
      },
    },
  },
  challenges = {
    {
      id = 'grove.tape', type = 'edit', name = 'The Tape Recorder', macro = true, must = { '@' }, gems = { 'grove.macro', 'grove.play' },
      brief = 'Twig\'s nut labels each need a `"` at both ends: two changes a line, so `.` cannot do it alone. Record line 1, then let Vim do the rest.\nPress `qa`: the foot of the screen says *recording*. Then `I"` `Esc` `A"` `Esc` `j`, and `q` to stop the tape.\nNow `3@a` plays it three times.',
      start = { 'acorn', 'hazelnut', 'chestnut', 'walnut' },
      goal = { '"acorn"', '"hazelnut"', '"chestnut"', '"walnut"' },
      solve = 'qaI"<Esc>A"<Esc>jq3@a',
      hints = {
        'The order: `qa` first, then the two changes, then `j`, then `q`. That `j` is the clever part: it leaves you ready on the next line, so the tape can run again and again.',
        SLIP,
        'The whole run: `qa` `I"` `Esc` `A"` `Esc` `j` `q`, then `3@a`.',
      },
    },
    {
      id = 'grove.first', type = 'shell', name = 'The First Nut', who = 'git', needs = { 'git' },
      gems = { 'grove.repo', 'grove.commit', 'grove.init', 'grove.status' },
      brief = 'Make Twig\'s `nest` folder a repository, and save the list of nuts in it.',
      files = {
        ['.gitconfig'] = gitconfig('[user]', '\tname = A Mysterious Stranger', '\temail = stranger@grove.example'),
        ['nest/nuts.txt'] = { 'acorn', 'hazelnut', 'chestnut' },
      },
      goals = {
        { say = 'Step into the nest: `cd nest`', cwd = 'nest' },
        { say = 'Ask git to watch this folder: `git init`', dir = 'nest/.git' },
        { say = 'Where do things stand? `git status`', ran = 'git%s+status' },
        { say = 'Put the list in the basket: `git add nuts.txt`', ran = 'git%s+add' },
        { say = 'Look again: `git status`. Green means in the basket', ran = 'git%s+status' },
        { say = 'Take the snapshot: `git commit -m "Bury the first nuts"`', ran = 'git%s+commit' },
      },
      hints = {
        'git status is always safe to ask. Red: a file git can see but has not saved. Green: it is in the basket.',
        'A prompt that shows only > means a quote is still open. Press Ctrl-C and type the line again.',
        'If Vim opens, git is asking for the note. Leave with :q! and give the note after -m, in quotes.',
        'In order: cd nest, git init, git status, git add nuts.txt, git status, git commit -m "Bury the first nuts".',
      },
      solve = { 'cd nest', 'git init', 'git status', 'git add nuts.txt', 'git status', 'git commit -m "Bury the first nuts"' },
    },
    {
      id = 'grove.who', type = 'shell', name = 'Who Goes There?', who = 'git', needs = { 'git' }, gems = { 'grove.log', 'grove.config' },
      brief = 'Find out who signed the first save. Then sign the next one yourself.',
      files = { ['.gitconfig'] = gitconfig('[user]', '\tuseConfigOnly = true') },
      setup = [[
export XDG_CONFIG_HOME="$PWD/.config"
git init -q nest && cd nest
printf 'acorn\nhazelnut\nchestnut\n' > nuts.txt
git add nuts.txt
git -c user.name='A Mysterious Stranger' -c user.email=stranger@grove.example commit -q -m "Bury the first nuts"
]],
      goals = {
        { say = 'Read the list of saves: `cd nest` then `git log`', ran = 'git%s+log' },
        { say = 'Tell git your name: `git config --global user.name "Your Name"`', ran = 'git%s+config.*user%.name%s+%S' },
        { say = 'And an email: `git config --global user.email "you@example.com"`', ran = 'git%s+config.*user%.email%s+%S' },
        { say = 'Add a walnut: `echo walnut >> nuts.txt`. Then add and commit it', ran = 'git%s+commit' },
        { say = 'Who signed this one? `git log`', ran = 'git%s+log' },
        { say = 'How many saves are signed with your name now? `answer 1` or `answer 2`', answer = '1' },
      },
      hints = {
        'The name goes in quotes because of the space in it: git config --global user.name "Ada Lovelace"',
        'Saving is the same two steps as before: git add nuts.txt, then git commit -m "Add a walnut"',
        'A save never changes once it is made: the first one keeps the Stranger for good. Only the new one is yours.',
        'In order: cd nest, git log, the two git config lines, echo walnut >> nuts.txt, git add nuts.txt, git commit -m "Add a walnut", git log, answer 1.',
      },
      solve = { 'cd nest', 'git log', 'git config --global user.name "Bot"', 'git config --global user.email "bot@example.com"',
        'echo walnut >> nuts.txt', 'git add nuts.txt', 'git commit -m "Add a walnut"', 'git log', 'answer 1' },
    },
    {
      id = 'grove.q1', type = 'quiz', name = 'Twig\'s Three Questions', who = 'git', gems = { 'grove.add', 'grove.message' },
      qs = {
        { ask = 'You changed two files, but only one of them belongs in the next commit. What do you do?',
          options = { 'Commit, then quickly delete the other one', '`git add` only the file you want', 'Ask the squirrel nicely' }, answer = 2,
          why = '`git add` chooses. Only what is in the basket goes into the snapshot, and the rest waits for a later one. The basket\'s proper name is the *staging area*.' },
        { ask = 'What does `git log` show?',
          options = { 'The saves so far: who, when, and their notes', 'A list of fallen trees', 'Every file in the folder' }, answer = 1,
          why = 'Every commit, newest first, with its author, its date and its note. The long jumble of letters on top is the commit\'s *id*: git\'s own name for that exact save.' },
        { ask = 'A commit note says only `"stuff"`. Why does Twig wince?',
          options = { 'Notes must be in capital letters', 'Git only allows notes about nuts', 'In a month, nobody will know what it meant' }, answer = 3,
          why = 'The note is a message to the future. `"Fix the walnut count"` says what the save is for. `"stuff"` says nothing at all. Short and exact wins.' },
      },
    },
    {
      id = 'grove.diff', type = 'shell', name = 'The Magpie\'s Scribble', who = 'git', needs = { 'git' }, gems = { 'grove.diff', 'grove.restore' },
      brief = 'A magpie has scribbled on `map.txt`. Find the change, then undo it.',
      files = { ['.gitconfig'] = YOU },
      setup = ME .. [[
git init -q nest && cd nest
printf 'oak: 12 acorns\nelm: 7 hazelnuts\nash: 3 walnuts\n' > map.txt
git add map.txt && git commit -q -m "Draw the nut map"
printf 'oak: 12 acorns\nelm: 99 shiny buttons\nash: 3 walnuts\n' > map.txt
]],
      goals = {
        { say = 'Step in and ask where things stand: `cd nest` then `git status`', ran = 'git%s+status' },
        { say = 'What changed, exactly? `git diff`', ran = 'git%s+diff' },
        { say = 'Bring back the saved version: `git restore map.txt`', ran = 'git%s+restore%s+map' },
        { say = 'Is the map itself again? `cat map.txt`', ran = 'cat%s+map' },
        { say = 'How many hazelnuts does the elm hold now? `answer` the number', answer = '7' },
      },
      hints = {
        'In a diff, the line with a minus is how it was saved, and the line with a plus is how it is now. The rest only shows where you are.',
        'git restore map.txt puts the file back as it was in the last commit. Git says nothing when that works.',
        'In order: cd nest, git status, git diff, git restore map.txt, cat map.txt, answer 7.',
      },
      solve = { 'cd nest', 'git status', 'git diff', 'git restore map.txt', 'cat map.txt', 'answer 7' },
    },
    {
      id = 'grove.undo', type = 'code', name = 'What Next?', who = 'git', gems = { 'grove.colours' }, stdin = 'red\n',
      brief = '`git status` answers in colour. *Red*: a file that is not in the basket yet. *Green*: in the basket, ready to snap.\n\nWrite the program that reads a colour and says what to do next:\n\n  red    git add\n  green  git commit\n  other  nothing to commit\n\nTwig will type *red* for you.',
      start = { 'colour = input()', '# red means: not in the basket yet', '# green means: ready to snap', '# any other word: all is saved', '' },
      check = {
        { kind = 'stdout', want = 'git add\n', say = 'red: git add' },
        { kind = 'src', has = { 'elif' }, say = 'a second question for green: elif' },
        { kind = 'src', has = { 'git commit' }, say = 'green: git commit' },
        { kind = 'src', has = { 'else:' }, say = 'and an else for every other word' },
        { kind = 'src', has = { 'nothing to commit' }, say = 'anything else: nothing to commit' },
      },
      solution = { 'colour = input()', '# red means: not in the basket yet', '# green means: ready to snap', '# any other word: all is saved',
        'if colour == "red":', '    print("git add")', 'elif colour == "green":', '    print("git commit")', 'else:', '    print("nothing to commit")' },
      hints = {
        'Three answers, so three branches: `if` for red, `elif` for green, `else` for all the rest. `elif` is short for *else, if*: it is only asked when the `if` above said no.',
        'The first branch:\n  if colour == "red":\n      print("git add")\nThe `elif` for `"green"` is built the same way.',
        { 'The top half:\n  if colour == "red":\n      print("git add")\n  elif colour == "green":', 'And the rest:\n      print("git commit")\n  else:\n      print("nothing to commit")' },
      },
    },
    {
      id = 'grove.swing', type = 'trial', name = 'Vine Swing', keys = { 'h', 'j', 'k', 'l', 'f', 't', ';', 'gg', 'G', '$' }, need = 'all', solve = 'fv;;Gtrlgg$',
      brief = {
        '*Vine Swing*! Nothing to walk on up here: it is all air. `fv` swings you to the next *v* on your line, and `;` swings again.',
        'Where a rope `║` hangs, `G` slides down to the bottom line and `gg` climbs back to the top. Down below, `tr` stops just short of the next *r*: right on the `◆`.',
        'And `$` leaps to the end of the line, where the `★` is. Eleven keys will do it.',
      },
      hints = {
        'Three swings to begin: `fv` `;` `;`. That vine has a rope under it, so `G` slides down.',
        'On the bottom line, `tr` lands just *before* the next r: on the `◆`. One step right, and `gg` climbs the second rope.',
        'All eleven: `fv` `;` `;` `G` `tr` `l` `gg` `$`.',
      },
      map = {
        ';@;vine;;;;vine;;;;vine;;;;;;;;;vine;;;&',
        ';;;;;;;;;;;;;;;;;;;!;;;;;;;;;;;;!;;;;;;;',
        ';;;;;;;;;;;;;;;;;;;!;;;;;;;;;;;;!;;;;;;;',
        ';;;;;;;;;;;;;;;;;;;!;;;;;;;;;;;;!;;;;;;;',
        ';;;;;;;;;;;;;;;;;;;!;;;;;;;;;;;;!;;;;;;;',
        ';;;;;;;;;;;;;;;;;;;!;;;;;;;;;;;;!;;;;;;;',
        ';;;;;;;;;;;;;;;;;;;root;;;;;;;;*root;;;;',
      },
    },
    {
      id = 'grove.branch', type = 'shell', name = 'A Branch of Your Own', who = 'git', needs = { 'git' }, gems = { 'grove.branch', 'grove.switch' },
      brief = 'Try a daring idea on a branch of its own, and keep `main` safe.',
      files = { ['.gitconfig'] = YOU },
      setup = ME .. [[
git init -q nest && cd nest && git symbolic-ref HEAD refs/heads/main
printf 'ladder\nlookout\n' > plan.txt
git add plan.txt && git commit -q -m "Plan the nest"
]],
      goals = {
        { say = 'Step in and grow a branch: `cd nest` then `git branch treehouse`', ran = 'git%s+branch%s+treehouse' },
        { say = 'List the branches. The `*` marks where you are: `git branch`', ran = 'git%s+branch$' },
        { say = 'Hop onto the new one: `git switch treehouse`', ran = 'git%s+switch%s+treehouse' },
        { say = 'Now the daring idea: `echo rope swing >> plan.txt`', file = 'nest/plan.txt', contains = 'rope swing' },
        { say = 'Save it out here: `git add plan.txt`, `git commit -m "Rope swing"`', ran = 'git%s+commit' },
        { say = 'Back to the trunk: `git switch main`', ran = 'git%s+switch%s+main' },
        { say = 'Is the rope swing on main? `cat plan.txt`, then `answer yes` or `answer no`', answer = 'no' },
      },
      hints = {
        'git branch with a name grows a branch. git branch alone lists them, with a star on the one you are on.',
        'Growing a branch does not move you onto it: git switch treehouse does. And each branch keeps its own saves.',
        'The start: cd nest, git branch treehouse, git branch, git switch treehouse, echo rope swing >> plan.txt',
        'The end: git add plan.txt, git commit -m "Rope swing", git switch main, cat plan.txt, answer no',
      },
      solve = { 'cd nest', 'git branch treehouse', 'git branch', 'git switch treehouse', 'echo rope swing >> plan.txt', 'git add plan.txt',
        'git commit -m "Rope swing"', 'git switch main', 'cat plan.txt', 'answer no' },
    },
    {
      id = 'grove.hoard', type = 'edit', name = 'Tidy the Hoard', who = 'git', macro = true, must = { '@' },
      brief = 'Twig wants his hoard list as a program that prints itself: every line like `print("acorn: 12")`. Four lines, three changes each. Record line 1, and `3@a` does the rest.\nA plan for the tape: `I` writes `print("` in front. `e` rides to the end of the name, and `a` adds the `:` there. `A` adds `")` at the end of the line. Then `j`, ready for the next line, and `q` stops the tape.',
      start = { 'acorn 12', 'hazelnut 7', 'walnut 30', 'beechnut 4' },
      goal = { 'print("acorn: 12")', 'print("hazelnut: 7")', 'print("walnut: 30")', 'print("beechnut: 4")' },
      solve = 'qaIprint("<Esc>ea:<Esc>A")<Esc>jq3@a',
      hints = {
        'A tape only works if every key means the same thing on every line. `e`, `I` and `A` do. Walking five letters with `l` would not: *hazelnut* is longer than *acorn*.',
        SLIP,
        'The whole run, from line 1: `qa` `Iprint("` `Esc` `e` `a:` `Esc` `A")` `Esc` `j` `q`. Then `3@a` for the three lines left.',
      },
    },
    {
      id = 'grove.changed', type = 'code', name = 'A Diff of Your Own', who = 'linus', gems = { 'grove.changed' },
      stdin = 'elm: 7 hazelnuts\nelm: 99 shiny buttons\n',
      brief = '`git diff` asks one question of every line: is it still the same as in the last save?\n\nWrite that for one line. The program reads the `old` line and the `new` one.\n\n  same     print(old)\n  changed  "- " + old\n           "+ " + new\n\nLinus will type the elm line, before and after the magpie.',
      start = { 'old = input()', 'new = input()', '# the same? print the line as it is', '# changed? print it twice: - then +', '' },
      check = {
        { kind = 'stdout', want = '- elm: 7 hazelnuts\n+ elm: 99 shiny buttons\n', say = 'the magpie\'s line: - old, then + new' },
        { kind = 'src', has = { 'if ' }, say = 'asks whether the two lines are the same' },
      },
      solution = { 'old = input()', 'new = input()', '# the same? print the line as it is', '# changed? print it twice: - then +',
        'if old == new:', '    print(old)', 'else:', '    print("- " + old)', '    print("+ " + new)' },
      hints = {
        'The question is one line: `if old == new:`. When that is true, nothing happened: print the line and be done.',
        'Otherwise, `else:`, with *two* prints under it. Strings join with `+`, so `"- " + old` puts a minus in front. Mind the space inside the quotes.',
        { 'Under the two `input()` lines:\n  if old == new:\n      print(old)\n  else:', 'And under the `else:`\n      print("- " + old)\n      print("+ " + new)' },
      },
    },
    {
      id = 'grove.q2', type = 'quiz', name = 'Linus Asks', who = 'linus', gems = { 'grove.linus', 'grove.editor' },
      qs = {
        { ask = 'Linus made git in 2005. What did he need it for?',
          options = { 'Linux, which thousands of people write together', 'Counting squirrels', 'Sending email' }, answer = 1,
          why = '*Linux* was my other project: the system that runs most of the internet and every Android phone. Thousands of people were sending me changes. Git keeps track of who changed what, and when.' },
        { ask = 'You type `git commit` and forget the `-m`. Vim opens. Now what?',
          options = { 'Close the terminal and move to the seaside', 'Type the note, then `:wq`', 'Press every key until something happens' }, answer = 2,
          why = 'Git needs a note, so it opens an editor and waits. Write the note on the first line, `:wq`, and the commit is made. Half the world gets stuck right there. You will not.' },
        { ask = 'What is a branch good for?',
          options = { 'Trying an idea without touching what works', 'Making the folder smaller', 'Hiding files from git' }, answer = 1,
          why = 'On a branch you may break things in peace: `main` stays exactly as it was. If the idea works, you *merge* it in. If it does not, you walk away and nothing is harmed.' },
      },
    },
    {
      id = 'grove.merge', type = 'shell', name = 'Bring Branch Home', who = 'branch', needs = { 'git' }, xp = 35,
      reward = { pet = 'branch' }, gems = { 'grove.merge' },
      brief = 'The limb is a branch called `canopy`. Join it to the trunk: `main`.',
      files = { ['.gitconfig'] = YOU },
      setup = ME .. [[
twig='-c user.name=Twig -c user.email=twig@grove.example'
git init -q tree && cd tree && git symbolic-ref HEAD refs/heads/main
echo 'roots' > tree.txt
git add tree.txt && git $twig commit -q -m "Plant the Great Tree"
git branch canopy
echo 'deeper roots' >> tree.txt
git add tree.txt && git $twig commit -q -m "Grow deeper roots"
git switch -q canopy
echo 'Branch was here. Bananas: 3' > monkey.txt
git add monkey.txt && git -c user.name=Branch -c user.email=branch@grove.example commit -q -m "Move in on the limb"
git switch -q main
]],
      goals = {
        { say = 'Step in and list the branches: `cd tree` then `git branch`', ran = 'git%s+branch$' },
        { say = 'Climb out and look: `git switch canopy` then `cat monkey.txt`', ran = 'cat%s+monkey' },
        { say = 'Back to the trunk: `git switch main`', ran = 'git%s+switch%s+main' },
        -- main's own log, so that a merge finished with `git commit` counts too
        { say = 'Join them: `git merge canopy`. Vim opens with a note: `:wq`', file = 'tree/.git/logs/refs/heads/main', contains = 'merge' },
        { say = 'See the two lines of saves meet: `git log --oneline --graph`', ran = 'git%s+log.*%-%-graph' },
        { say = 'Is `monkey.txt` on main now? `ls`, then `answer yes` or `answer no`', answer = 'yes' },
      },
      hints = {
        'git branch lists the branches, with a star where you are. monkey.txt only exists out on canopy: switch there to cat it.',
        'Merge from the trunk: git switch main, then git merge canopy. When Vim opens, the note is already written: type :wq and Enter.',
        'Git says the merge is not concluded? Finish it: git commit, then :wq in Vim.',
        'cd tree, git branch, git switch canopy, cat monkey.txt, git switch main, git merge canopy (then :wq), git log --oneline --graph, ls, answer yes.',
      },
      -- GIT_EDITOR may be set where the tests run: without it git opens Vim, as it does for a player.
      solve = { 'unset GIT_EDITOR', 'cd tree', 'git branch', 'git switch canopy', 'cat monkey.txt', 'git switch main',
        { 'git merge canopy', keys = ':wq\r', wait = 1500 }, 'git log --oneline --graph', 'ls', 'answer yes' },
    },
    {
      -- Her real journal and her real git identity: from here on the game makes her commit (journal.lua).
      id = 'grove.journal', type = 'shell', name = 'A Journal of Your Own', who = 'git', real = true, at = 'journal', needs = { 'git' },
      reward = { flag = 'journal' }, gems = { 'grove.addall', 'grove.global', 'grove.often' },
      brief = 'This folder is your journal: all your progress, on your real computer. Make it a repository, and commit what is in it.',
      goals = {
        { say = 'See what is in here: `ls`', ran = '^ls' },
        { say = 'Ask git to watch this folder: `git init`', sh = 'test -d .git' },
        { say = 'Sign it for real: `git config --global user.name "Your Name"`', sh = 'git config user.name' },
        { say = 'And an email: `git config --global user.email "you@example.com"`', sh = 'git config user.email' },
        { say = 'Everything into the basket at once: `git add .`', ran = 'git%s+add' },
        { say = 'Take the snapshot: `git commit -m "Start my journal"`',
          sh = 'git rev-parse -q --verify HEAD >/dev/null && test -z "$(git status --porcelain)"' },
        { say = 'Read your first save, signed by you: `git log`', ran = 'git%s+log' },
      },
      hints = {
        'ls shows two files. progress.json is what the game reads. logbook.md is a diary for you: cat logbook.md',
        'Two lines ticked themselves? Then git knows you on this computer already.',
        'The dot in git add . means this folder: everything in it goes into the basket.',
        'Committed, and no tick? git status shows what is still red. git add . and commit again.',
        'If Vim opens, git wants the note: write it on the first line, then :wq',
        'In order: ls, git init, the two git config lines, git add ., git commit -m "Start my journal", git log.',
      },
      solve = { 'ls', 'git init', 'git config --global user.name "Bot"', 'git config --global user.email "bot@example.com"', 'git add .',
        'git commit -m "Start my journal"', 'git log' },
    },
  },
  gems = {
    { id = 'grove.macro', cat = 'vim', t = 'Recording a macro', q = 'In Vim, how do you record a macro?',
      a = '`qa` starts recording your keys into register `a`. `q` stops.' },
    { id = 'grove.play', cat = 'vim', t = 'Playing a macro', q = 'In Vim, how do you play the macro you recorded with `qa`?',
      a = '`@a` plays it once. `3@a` plays it three times.' },
    { id = 'grove.repo', cat = 'git', t = 'A repository', q = 'What is a git repository?',
      a = 'A folder that git watches, together with the whole history of saves made in it.' },
    { id = 'grove.commit', cat = 'git', t = 'A commit', q = 'In git, what is a commit?',
      a = 'A snapshot of your files at one moment, with a note: a save point you can always go back to.' },
    { id = 'grove.init', cat = 'git', t = 'git init', q = 'Which command turns the folder you are in into a git repository?',
      a = '`git init`. It adds a hidden `.git` folder, where the history lives.' },
    { id = 'grove.status', cat = 'git', t = 'git status', q = 'What does `git status` tell you?',
      a = 'Where things stand: which files have changed, which are ready to commit, and which git is not tracking yet.' },
    { id = 'grove.add', cat = 'git', t = 'git add', q = 'What does `git add notes.txt` do?',
      a = 'It puts the file, as it is now, into the *staging area*: the basket of changes that the next commit will save.' },
    { id = 'grove.message', cat = 'git', t = 'git commit -m', q = 'How do you save a snapshot in git, with a note?',
      a = '`git commit -m "what changed"`. It saves everything you put in with `git add`.' },
    { id = 'grove.log', cat = 'git', t = 'git log', q = 'What does `git log` show?',
      a = 'The history: every commit, newest first, with its id, author, date and note. `git log --oneline` gives one line each.' },
    { id = 'grove.config', cat = 'git', t = 'Who you are', q = 'How do you tell git who you are, on a new computer?',
      a = '`git config --global user.name "Your Name"`, and the same with `user.email`. Git writes both into every commit you make.' },
    { id = 'grove.diff', cat = 'git', t = 'git diff', q = 'What does `git diff` show?',
      a = 'What has changed since the last commit: lines taken away start with `-`, lines added start with `+`.' },
    { id = 'grove.restore', cat = 'git', t = 'git restore', q = 'In git, how do you throw away your changes to a file and get the last committed version back?',
      a = '`git restore file.txt`. Careful: the changes you had not committed are gone for good.' },
    { id = 'grove.colours', cat = 'git', t = 'Red and green', q = 'In `git status`, what do red and green file names mean?',
      a = 'Red: changed, but not staged yet, so `git add` it. Green: staged, so the next `git commit` will save it.' },
    { id = 'grove.changed', cat = 'git', t = 'A changed line', q = 'In a diff, how does a line that was changed show up?',
      a = 'Twice: once with `-`, as it was, and once with `+`, as it is now. To git, a change is one line out and one line in.' },
    { id = 'grove.branch', cat = 'git', t = 'A branch', q = 'In git, what is a branch?',
      a = 'A line of commits of its own. You can try things on a branch while `main` stays as it was.' },
    { id = 'grove.switch', cat = 'git', t = 'Making and switching branches', q = 'In git, how do you make a branch called `idea`, and how do you move onto it?',
      a = '`git branch idea` makes it. `git switch idea` moves you there.' },
    { id = 'grove.merge', cat = 'git', t = 'git merge', q = 'What does `git merge idea` do?',
      a = 'It joins the commits of the branch `idea` into the branch you are on.' },
    { id = 'grove.linus', cat = 'cs', t = 'Who made git', q = 'Who made git, and what for?',
      a = 'Linus Torvalds, in 2005, to manage the code of Linux, which thousands of people work on at once.' },
    { id = 'grove.editor', cat = 'git', t = 'git commit without -m', q = 'You typed `git commit` without `-m`, and an editor opened. What now?',
      a = 'Write the note on the first line, then save and quit (`:wq` in Vim). Git makes the commit when the editor closes.' },
    { id = 'grove.addall', cat = 'git', t = 'git add .', q = 'What does the dot mean in `git add .`?',
      a = 'This folder. Everything in it that is new or changed goes into the staging area at once.' },
    { id = 'grove.global', cat = 'git', t = '--global', q = 'What does `--global` do in `git config --global user.name "..."`?',
      a = 'It sets the name for every repository on this computer. Without it, only for the one you are in.' },
    { id = 'grove.often', cat = 'git', t = 'When to commit', q = 'How often should you commit?',
      a = 'Whenever something works. Small commits, often, each with a note that says what changed: then no mistake can cost you much.' },
    { id = 'grove.pager', cat = 'git', t = 'A long git log', q = 'A long `git log` fills the screen and waits. How do you get your prompt back?',
      a = 'Press `q`. Space shows the next screenful first.' },
  },
}
