-- Zone 11: remotes (push, clone, pull), and islands: installing, updating, removing and making a module.

-- The boathouse: a folder of bare repositories beside the journal, standing in for a server.
-- The Tidepools' repository is made from samples/tidepools, without the lines between its update markers.
local RACK = [[
B="$VIMSY_HOME/boathouse"
S="$VIMSY_ROOT/samples/tidepools/zones/tidepools.lua"
heron() { git -c user.name=Origin -c user.email=origin@vimsy.example -c commit.gpgsign=false -c init.defaultBranch=main "$@"; }
mkdir -p "$B" "$VIMSY_HOME/modules"
if [ ! -d "$B/tidepools.git" ]; then
  w=$(mktemp -d "$B/new.XXXXXX") || exit 0
  mkdir -p "$w/t/zones"
  sed -e '1,2d' -e '/-- >>> update/,/-- <<< update/d' "$S" > "$w/t/zones/tidepools.lua"
  (cd "$w/t" && heron init -q && git symbolic-ref HEAD refs/heads/main && heron add . && heron commit -q -m "Three pools") &&
    heron init -q --bare "$w/b.git" && git -C "$w/b.git" symbolic-ref HEAD refs/heads/main &&
    (cd "$w/t" && heron push -q "$w/b.git" main) && mv "$w/b.git" "$B/tidepools.git"
  [ -n "$w" ] && rm -rf "$w"
fi
]]

-- The author pushes a fourth pool, once: what `git pull` is there to fetch.
local NEWS = RACK .. [[
cd "$VIMSY_HOME/modules" || exit 0
[ -d tidepools/.git ] || heron clone -q "$B/tidepools.git" tidepools
if [ "$(git -C "$B/tidepools.git" rev-list --count main 2>/dev/null)" = 1 ]; then
  w=$(mktemp -d "$B/new.XXXXXX") || exit 0
  heron clone -q "$B/tidepools.git" "$w/t" && sed -e '1,2d' -e '/-- [<>][<>][<>] update/d' "$S" > "$w/t/zones/tidepools.lua" &&
    (cd "$w/t" && heron add . && heron commit -q -m "Add a fourth pool" && heron push -q origin main)
  [ -n "$w" ] && rm -rf "$w"
fi
]]

local PLANKS = 'A stack of planks, seasoning in the sea air. One day they will be a boat. There is no hurrying a plank.'
local HULL = 'A half-built hull on the slip. Whoever is building it is in no hurry at all.'

return {
  id = 'yard', n = 11, name = 'The Boatyard', start = 'yard.slip', badge = 'Shipwright',
  cast = {
    yard_origin = { name = 'Origin the heron', glyph = 'O', hl = 'VimsyCyan', art = {
      [[<=(o,    ]],
      [[   \\__  ]],
      [[    \__)~]],
      [[     |   ]] } },
  },
  goals = {
    { 'yard.q1', 'Meet the heron by the boathouse: the O' },
    { 'yard.remote', 'Open the hatch in the boathouse wall: the ?' },
    { { pushed = 'yard.remote' }, 'Save, all three moves: Space, then j, then s' },
    { 'seen:yard.house', 'In through the boathouse door →' },
    { 'yard.clone', 'An island in a crate? The ? by the rack' },
    { 'island', 'Sail to it: Space, m, then The Tidepools' },
    { 'yard.q2', 'Back in the boathouse, walk into Origin: the O' },
    { 'yard.pull', 'Up the ladder: there is news at the first ?' },
    { 'yard.wreck', 'Something washed in: the next ?' },
    { 'seen:yard.end', 'Up the stairs ↑ to the Drawing Loft' },
    { 'yard.paint', 'Origin is drawing an island: the ? by the plans' },
    { 'yard.make', 'Something is stuck to the plans: the ä' },
    { 'seen:peaks.base', 'Up the cliff path ↑ to the Peaks' },
  },
  rooms = {
    {
      id = 'yard.slip', name = 'The Slipway',
      map = {
        '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^',
        '^^,,,*,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,##############',
        '^,,,,,,,,,,,TT,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,#  boathouse #',
        '^,,,,,,,,,,,TT,,,,,,,,,,,,,,,,,,,,,,,,,,O,,,1#############',
        '^,,,,,S,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,|}_>##########',
        '^,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,##############',
        '^^^^,^^^^,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,##############',
        '^^^^,^^^^..........PHHHQ....................##############',
        '^^^^,^^^^~~~~~!~~~~~~~~~~~~~~~~~~!~~~~~~~~~~~~~~~~~~~~~~~~',
        '^^^^@^^^^~~~~~$~~~~~~~~~~~~~~~~~~*~~~~~~~~~~~~~~~~~~~~~~~~',
        '^^^^V^^^^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
      },
      tip = 'Origin the heron, the `O`, keeps the boathouse on the east side.',
      intro = {
        say = {
          'The *Boatyard*, {{name}}: halfway up the cliff, where every boat in the harbour was built. Mind the wood shavings.',
          'See the heron on one leg, by the boathouse? That is *Origin*. Herons are patient, and this one has been waiting for somebody with a journal. Walk into the `O`.',
        },
      },
      things = {
        V = { exit = 'harbor.end', g = '↓' },
        S = { sign = 'A board nailed to a post: "BOATYARD. Boats built, mended and *kept*. Enquire at the heron."' },
        T = { g = '≡', kind = 'wall', hl = 'VimsyOrange', who = 'bit', say = PLANKS },
        P = { g = '▜', kind = 'wall', hl = 'VimsyOrange', who = 'bit', say = HULL },
        H = { g = '█', kind = 'wall', hl = 'VimsyOrange', who = 'bit', say = HULL },
        Q = { g = '▛', kind = 'wall', hl = 'VimsyOrange', who = 'bit', say = HULL },
        O = { npc = 'yard_origin', talk = {
          { when = { no = 'yard.q1' }, start = 'yard.q1', say = {
            'Hm. A visitor. And carrying a *journal*, by the look of it. Good. I have waited some time for one of those.',
            'Your journal lives in one folder, on one computer. Every commit you ever made is in there. So is every risk: one dropped laptop, one cup of tea, and all of it goes at once.',
            'The cure is a *remote*: a second copy of the repository, kept somewhere else. Sending your commits to it is called a *push*.',
            'By tradition a repository\'s first remote is called `origin`. I like to think it is after me. Three questions, then we shall see about yours.',
          } },
          { when = { no = 'yard.remote' }, say = 'The hatch is open: the `?` in the boathouse wall, just there. Inside is a rack with a space on it, the size of one journal.' },
          { when = { no = { pushed = 'yard.remote' } }, say = {
            'Your commits are in my boathouse now. Hm. Most of them. The page you earned at the hatch came *after* the push, so it has not travelled.',
            'From now on a save has three moves: `git add .`, then `git commit -m "..."`, then `git push`. Space, then j, then s. The door will know.',
          } },
          { say = 'See the `↑` up at the top? It counts commits that have not been pushed. Keep it at nothing, and the sea can have the laptop.' },
        } },
        ['1'] = { spot = 'yard.remote', who = 'yard_origin', when = 'yard.q1',
          off = { g = '▒', kind = 'wall', hl = 'VimsyGate', who = 'bit', say = 'A hatch in the boathouse wall, shut tight. I think the heron, the `O`, is in charge of it.' },
          say = {
            'An honest word first. My boathouse is only another folder on this computer, standing in for another computer. Real remotes live on servers, far away. The commands are exactly the same.',
            '`git remote add` tells your journal where the boathouse is. Then `git push` carries your commits over.',
          } },
        ['|'] = { gate = 'yard.remote', who = 'bit', say = 'The boathouse door, bolted from the inside. A note: "Journals in by the hatch, please. Visitors afterwards."' },
        ['}'] = { gate = { done = 'yard.remote', pushed = 'yard.remote' }, who = 'yard_origin', say = {
          'Not yet. That push carried your old commits. The page you earned just now has not been committed at all: see the `±` up at the top?',
          'A save has three moves now. `git add .`, then `git commit -m "..."`, then `git push`. Press Space, then j, then s.',
        } },
        ['>'] = { exit = 'yard.house' },
        ['$'] = { chest = { xp = 10 }, say = 'At the end of the jetty: a tin of toffees, only slightly varnished. Finders keepers.' },
      },
    },
    {
      id = 'yard.house', name = 'The Boathouse',
      map = {
        '##############################################',
        '#__$_____news_4_______flotsam_5____*_#########',
        '#____________________________________|______>#',
        '###########[##################################',
        '#_O_____________tidepools_CCCC_3_____________#',
        '<@___journal_JJJJ___________________________*#',
        '##############################################',
      },
      tip = 'Crates on the rack are repositories. Bump one to read its label.',
      intro = {
        say = {
          'Inside the *boathouse*. It smells of tar and old rope. Along the wall runs a rack, and on the rack sit crates: each one a *repository*, pushed here by somebody.',
          'The gold one is yours, {{name}}. Origin is by the door, and looks as if nothing ever happened in a hurry.',
        },
      },
      things = {
        ['<'] = { exit = 'yard.slip', g = '←' },
        O = { npc = 'yard_origin', talk = {
          { when = { no = 'yard.clone' }, say = {
            'This is the rack. Every crate on it is a *repository*. That gold one is your journal: it arrived a moment ago, and it looks well there.',
            'The crate beside it is not yours. It is an island: *The Tidepools*. Somebody made it, and pushed it here for anyone to take. Try the `?` beside it.',
          } },
          { when = { no = 'island' }, say = {
            'It is on your map now. Go and see it: Space, then `m`, and look under *Islands*. Press Enter on *The Tidepools*, and Enter again on *Travel here*.',
            'I shall wait. Herons are good at waiting.',
          } },
          { when = { no = 'yard.q2' }, start = 'yard.q2', say = 'Back, and smelling of seaweed. Good. Before you install anything else, three questions. One of them matters more than the rest. I shall not say which.' },
          { when = { no = 'yard.pull' }, say = 'The ladder along the wall is clear now. Up you go: there is *news* pinned at the first `?`.' },
          { when = { no = 'yard.wreck' }, say = 'A friend sends me islands. The last one arrived *broken*. I have put it in with yours, upstairs at the second `?`. Hm. You are welcome.' },
          { when = 'lighthouse.knock', say = {
            'The Lighthouse knows you now, I hear. Then there is a crate for you: `pocket.git`. An island about making an *app for your own phone*.',
            'It waits at *The Dock*: Space, then `m`, the last line. You know how to unpack a crate. Hm. I may have packed it twice, from excitement.',
          } },
          { say = 'The fourth pool is out there now, if you fancy a paddle: Space, then `m`. The stairs to the loft are at the far end, upstairs. I draw there.' },
        } },
        J = { g = '▄', kind = 'wall', hl = 'VimsyGold', who = 'bit', say = 'On the rack, new and still smelling of varnish: `journal.git`. Your journal\'s second copy. Every push lands here.' },
        C = { g = '▄', kind = 'wall', hl = 'VimsyCyan', who = 'bit', say = 'A crate on the rack, stencilled `tidepools.git`. Inside: an island, packed flat. Islands travel well: they are only text.' },
        ['3'] = { spot = 'yard.clone', who = 'yard_origin', say = {
          'To take a copy of a repository, you *clone* it. `git clone` makes the folder, copies every file and the whole history, and sets `origin` to where it all came from. I do like that part.',
          'Vimsy keeps its islands in a folder called `modules`. Clone the crate into that, and the island is installed. That is all installing is.',
        } },
        ['['] = { gate = 'yard.q2', who = 'yard_origin', say = 'Upstairs is for people who have seen an island. Clone the crate, sail out, and come and tell me about it.' },
        ['$'] = { chest = { xp = 10, gems = { 'yard.ahead' } }, say = 'A ship\'s log, left open: "`git status` said my branch was *ahead of origin/main by 2 commits*. It only meant two commits were not pushed yet. One `git push`, and all was level."' },
        ['4'] = { spot = 'yard.pull', who = 'yard_origin', say = {
          'While you were out, the author of the Tidepools pushed something new to the boathouse. It was me. I am the author. A heron needs a hobby.',
          'Your copy does not have it yet. A clone never changes until you ask. The asking is called `git pull`.',
        } },
        ['5'] = { spot = 'yard.wreck', who = 'bit', when = 'yard.pull', off = { g = '·', hl = 'VimsyFaint' }, say = {
          'Something washed in on the tide and somebody dragged it up here: a crate, dripping, with `flotsam` chalked on the side. It does not look well.',
          'Islands are only text, and text can be *broken*. Vimsy has a checker for exactly that. Let us see what it says, and then send this one back to the sea.',
        } },
        ['|'] = { gate = 'yard.wreck', who = 'bit', say = 'Stairs to the loft, with a wet crate wedged across them. That flotsam will have to go first.' },
        ['>'] = { exit = 'yard.end', g = '↑' },
      },
    },
    {
      id = 'yard.end', name = 'The Drawing Loft',
      map = {
        '#######################################U##########',
        '#######################################x##########',
        '#######################################|##########',
        '#____________plans_6_____________7___________$___#',
        '#__O_____________________________________________#',
        '<@______________________________________________*#',
        '##################################################',
      },
      tip = 'An island is one text file. The `?` by the *plans* shows the top of one.',
      intro = {
        say = 'The *Drawing Loft*: sloping roof, one skylight, and plans on every surface. This is where islands are drawn before anybody sails to them.',
      },
      things = {
        ['<'] = { exit = 'yard.house', g = '↓' },
        O = { npc = 'yard_origin', talk = {
          { when = { no = 'yard.paint' }, say = {
            'The loft. I draw islands up here. You have seen that an island is a folder of *plain text*: no magic, only words in the right places.',
            'I am drawing one for a friend. Rename it for me: the `?` by the *plans*. My wings are poor with quotes.',
          } },
          { when = { no = 'yard.make' }, say = {
            'Neat. Now, the other plans. I began an island for *you*, and then a starfish sat on it. It says it is the original. So does the one in the harbour.',
            'Finish the island yourself: the `ä`. Write a question only your friends could answer. Then `vimsy check .` reads it for mistakes: slowly, and missing nothing.',
            'And give it a history. An island with no history is only a sandbank.',
          } },
          { say = {
            'Your island is on the map, under *Islands*. One day you can push it to a server, and a friend can `git clone` it from anywhere on earth.',
            'There is a new line on the map as well: *The Dock*. Install, update, remove: all of it, whenever you like. No heron required. Hm. I shall miss the company.',
          } },
        } },
        ['6'] = { spot = 'yard.paint', who = 'yard_origin' },
        ['7'] = { spot = 'yard.make', g = 'ä', who = 'clone', when = 'yard.paint',
          off = { g = 'ä', kind = 'wall', hl = 'VimsyPink', who = 'clone', say = '(A starfish, stuck fast to a sheet of plans. It does not move. It may be asleep. It may be ignoring you.)' },
          say = {
            '(A starfish is stuck fast to a sheet of plans. On the sheet, in a heron\'s neat handwriting: "For {{name}}. Finish it.")',
            '(The starfish waves one arm, slowly. It may be a greeting. It may be a claim.)',
          } },
        ['$'] = { chest = { xp = 10, gems = { 'yard.github' } }, say = 'A postcard, pinned to the wall: "Greetings from *GitHub*, the biggest boathouse in the world: millions of repositories, on servers that never sleep. Wish you were here. Bring commits."' },
        ['|'] = { gate = 'yard.make', who = 'bit', say = 'The back door of the loft, onto the cliff path. Chalked on it: "PEAKS THIS WAY. Finish your island first. O."' },
        x = { trigger = { say = {
          'Look at you, {{name}}: you *push*, you *clone*, you *pull*, and you have built an island with its own history. Most people meet those words in their first week as a programmer.',
          'And your journal has a second home now. From here on, a save is three moves, and the `↑` at the top keeps count of what has not been pushed.',
          'Onward and upward: the cliff path climbs to the *Algorithm Peaks*. I hear the puzzles up there are steep. Good thing you are bringing a starfish.',
        } } },
        U = { exit = 'peaks.base', g = '↑' },
      },
    },
  },
  challenges = {
    {
      id = 'yard.q1', type = 'quiz', name = 'One Copy', who = 'yard_origin', gems = { 'yard.remote', 'yard.origin', 'yard.push' },
      qs = {
        {
          ask = 'A laptop falls into the sea. On it: a repository with forty commits, and no remote. What is left?',
          options = { 'All forty commits: git keeps them safe', 'Nothing. The only copy just sank', 'The last commit, by email' }, answer = 2,
          why = 'Commits guard against *mistakes*: every one of them lived in that one folder. Only a second copy somewhere else guards against the sea.',
        },
        {
          ask = 'What is a remote?',
          options = { 'A copy of the repository kept somewhere else', 'A gadget for changing channels', 'A branch nobody visits' }, answer = 1,
          why = 'A remote is the same repository, kept in another place: usually another computer. Your folder knows it by a short name and an address.',
        },
        {
          ask = 'Which command sends your new commits to the remote?',
          options = { '`git send`', '`git push`', '`git commit --far`' }, answer = 2,
          why = '`git push` sends commits, and only commits: anything you have not committed stays behind.',
        },
      },
    },
    {
      -- Her real journal gets its remote here: from now on a save is a commit and a push (journal.lua).
      id = 'yard.remote', type = 'shell', name = 'A Second Home', who = 'yard_origin', real = true, at = 'journal', needs = { 'git' },
      gems = { 'yard.addremote', 'yard.upstream', 'yard.remotev' },
      brief = 'Your journal has one copy: this folder. Give it a second one in the boathouse next door, and send your commits over.',
      setup = [[
mkdir -p "$VIMSY_HOME/boathouse"
[ -d "$VIMSY_HOME/boathouse/journal.git" ] || git -c init.defaultBranch=main init -q --bare "$VIMSY_HOME/boathouse/journal.git"
]],
      goals = {
        { say = 'The boathouse is the folder next door. Look: `ls ..`', ran = '^ls%s+%.%.' },
        { say = 'Name it: `git remote add origin ../boathouse/journal.git`', sh = 'git ls-remote origin >/dev/null 2>&1' },
        { say = 'Read the address back: `git remote -v`', ran = 'git%s+remote%s+%-v' },
        { say = 'Send your commits there: `git push -u origin main`',
          sh = 'git rev-parse -q --verify "@{u}" >/dev/null 2>&1 && [ "$(git rev-list --count "@{u}..HEAD")" = 0 ]' },
        { say = 'Where do things stand now? `git status`', ran = 'git%s+status' },
      },
      hints = {
        'A remote is a name and an address.  git remote add origin ../boathouse/journal.git  names the boathouse\'s copy "origin". Tab finishes the folder names for you.',
        'No tick after git remote add? Read the address back:  git remote -v   Wrong? Take it off with  git remote remove origin  and add it again. If git says the remote already exists, it is set already.',
        'The -u in  git push -u origin main  makes origin the usual place for this branch: after it, a bare  git push  knows where to go. If git says there is no main,  git branch  shows your branch\'s real name: push that.',
        'Red files in git status after the push? Those are pages you have not committed yet. Only commits travel. They are for your next save.',
        'In order:  ls ..  then  git remote add origin ../boathouse/journal.git  then  git remote -v  then  git push -u origin main  then  git status',
      },
      solve = { 'ls ..', 'git remote add origin ../boathouse/journal.git', 'git remote -v', 'git push -u origin main', 'git status' },
    },
    {
      -- `own`: a copy that went wrong can be removed and cloned again.
      id = 'yard.clone', type = 'shell', name = 'Island in a Crate', who = 'yard_origin', real = true, at = 'modules', own = true, needs = { 'git' },
      gems = { 'yard.clone' },
      brief = 'This is your `modules` folder. Every folder in here is an island on your map. `git clone` copies a repository into a new folder: clone the Tidepools into this one.',
      setup = RACK,
      goals = {
        { say = 'One folder per island lives here. None yet? Look: `ls`', ran = '^ls' },
        { say = 'Clone one in: `git clone ../boathouse/tidepools.git`', sh = 'test -d tidepools/.git && test -d tidepools/zones' },
        { say = 'A new folder! Step in: `cd tidepools`', cwd = 'tidepools' },
        { say = 'It came with its whole history: `git log --oneline`', ran = 'git%s+log' },
        { say = 'And it knows where it came from: `git remote -v`', ran = 'git%s+remote%s+%-v' },
      },
      hints = {
        'git clone takes one address: here,  ../boathouse/tidepools.git   The two dots are the folder above this one, and the boathouse stands there.',
        'git says the folder already exists? Then the island is installed already: step in with  cd tidepools  and look around. To start afresh,  rm -rf tidepools  deletes that folder and everything in it (careful: there is no undo). Then clone again.',
        'In order:  ls  then  git clone ../boathouse/tidepools.git  then  cd tidepools  then  git log --oneline  then  git remote -v',
      },
      solve = { 'ls', 'git clone ../boathouse/tidepools.git', 'cd tidepools', 'git log --oneline', 'git remote -v' },
    },
    {
      id = 'yard.q2', type = 'quiz', name = 'Whose Island?', who = 'yard_origin', gems = { 'yard.trust', 'yard.opensource' },
      qs = {
        {
          ask = 'What did `git clone` copy to your computer?',
          options = { 'Only the newest version of each file', 'Every file, and the whole history', 'A shortcut to the boathouse' }, answer = 2,
          why = 'A clone is a whole repository: every file and every commit ever made. That is why `git log` could show you the island\'s past.',
        },
        {
          ask = 'A stranger offers you an island to install. What is the first question to ask?',
          options = { 'Do I trust whoever made it?', 'Is it a big one?', 'Does it have a nice name?' }, answer = 1,
          why = 'An island is a program: it can run anything *you* could type. So take them from people you trust, or read the code first. You can read code now.',
        },
        {
          ask = 'The author of the Tidepools adds a pool tomorrow. How does your copy get it?',
          options = { 'It updates itself overnight', 'Delete it and wait', '`git pull`, from inside its folder' }, answer = 3,
          why = 'A clone stays as it was until you ask. `git pull` fetches the author\'s new commits and brings your copy up to date.',
        },
      },
    },
    {
      id = 'yard.pull', type = 'shell', name = 'News from the Author', who = 'yard_origin', real = true, at = 'modules/tidepools', needs = { 'git' },
      gems = { 'yard.pull' },
      brief = 'This folder is your clone of the Tidepools. The author has pushed a new commit to the boathouse since you cloned. `git pull` fetches what is new and merges it into your copy.',
      setup = NEWS,
      goals = {
        { say = 'What do you have so far? `git log --oneline`', ran = 'git%s+log' },
        { say = 'Fetch what is new, and merge it in: `git pull`', ran = '^git%s+pull' },
        { say = 'Look again: `git log --oneline`', ran = 'git%s+log' },
        { say = 'And the remote? Level with it: `git status`', ran = 'git%s+status' },
      },
      hints = {
        'git pull does two things: it fetches the new commits from origin, and it merges them into your copy.',
        'git refuses, because of local changes? Then the island\'s file has been edited here.  git status  shows it, and  git restore .  puts the author\'s version back. Then pull.',
        'In order:  git log --oneline  then  git pull  then  git log --oneline  then  git status',
      },
      solve = { 'git log --oneline', 'git pull', 'git log --oneline', 'git status' },
    },
    {
      id = 'yard.wreck', type = 'shell', name = 'Flotsam', real = true, at = 'modules', own = true, gems = { 'yard.rmrf', 'yard.errors' },
      brief = 'A crate washed in, and now it sits in your `modules` folder. `vimsy check` reads an island and says what is wrong with it. `rm -rf` removes a folder: `r` takes everything inside it too, and `f` means *do not ask*.',
      setup = [[
m="$VIMSY_HOME/modules"
mkdir -p "$m"
[ -e "$m/flotsam" ] || cp -R "$VIMSY_ROOT/samples/flotsam" "$m/flotsam"
]],
      goals = {
        { say = 'Something new is in here. Look: `ls`', ran = '^ls' },
        { say = 'Ask what is wrong with it: `vimsy check flotsam`', ran = 'vimsy%s+check%s+flotsam', fail = true },
        { say = 'It names line 6. Read the top: `head -n 6 flotsam/zones/flotsam.lua`', ran = 'flotsam%.lua' },
        { say = 'Line 5 lacks its comma. Throw the island out: `rm -rf flotsam`', absent = 'flotsam' },
        { say = 'Gone? `ls`', ran = '^ls' },
      },
      hints = {
        'The error names a file and a line. The mistake is on that line, or on the one just above it.',
        'rm -rf asks no questions, and there is no undo. Read the line twice before you press Enter:  rm -rf flotsam',
        'Removed the wrong island? The Tidepools can be cloned again at the rack downstairs.',
        'In order:  ls  then  vimsy check flotsam  then  head -n 6 flotsam/zones/flotsam.lua  then  rm -rf flotsam  then  ls',
      },
      solve = { 'ls', 'vimsy check flotsam', 'head -n 6 flotsam/zones/flotsam.lua', 'rm -rf flotsam', 'ls' },
    },
    {
      id = 'yard.paint', type = 'edit', name = 'Puffin Rock', ft = 'lua', who = 'yard_origin', gems = { 'yard.text' },
      brief = 'Origin is drawing an island for a friend. An island is one *plain text* file, and this is the top of one.\nIts name should be *Puffin Rock*, and its sign: *Mind the puffins.*\n`ci"` changes what is inside the quotes.',
      start = { 'return {', '  id = "rock",', '  name = "Unnamed Rock",', '  about = "No sign yet.",', '}' },
      goal = { 'return {', '  id = "rock",', '  name = "Puffin Rock",', '  about = "Mind the puffins.",', '}' },
      solve = 'jjci"Puffin Rock<Esc>jci"Mind the puffins.<Esc>',
      hints = {
        'Line 3 first: `jj` goes down to it. `ci"` empties the quotes and lets you type: `Puffin Rock`, then `Esc`.',
        'Line 4: `j`, then `ci"` again, `Mind the puffins.` and `Esc`. Mind the full stop.',
        'All of it: `jj` `ci"` Puffin Rock `Esc`, `j` `ci"` Mind the puffins. `Esc`.',
      },
    },
    {
      id = 'yard.make', type = 'shell', name = 'An Island of Your Own', who = 'clone', real = true, at = 'modules', needs = { 'git' }, xp = 35,
      reward = { pet = 'clone', flag = 'dock' },
      brief = 'An island of your own is waiting in `myisle`: one small text file. Make it yours, have it checked, and give it a history.',
      setup = [[
m="$VIMSY_HOME/modules"
mkdir -p "$m"
[ -e "$m/myisle" ] || cp -R "$VIMSY_ROOT/samples/myisle" "$m/myisle"
]],
      goals = {
        { say = 'Step in: `cd myisle`', cwd = 'myisle' },
        { say = 'An island is one file. Find it: `ls zones`', ran = '^ls' },
        { say = 'Make it yours: `vim zones/myisle.lua`, change the words, `:wq`',
          sh = 'test -f myisle/zones/myisle.lua && ! cmp -s myisle/zones/myisle.lua "$VIMSY_ROOT/samples/myisle/zones/myisle.lua"' },
        { say = 'Have it checked: `vimsy check .`', ran = 'vimsy%s+check' },
        { say = 'Make it a repository: `git init`', sh = 'test -d myisle/.git' },
        { say = 'Keep it: `git add .` then `git commit -m "My first island"`',
          sh = 'cd myisle && git rev-parse -q --verify HEAD >/dev/null && test -z "$(git status --porcelain)"' },
      },
      hints = {
        'Your island is the file  zones/myisle.lua   Open it with  vim zones/myisle.lua  and change the words inside the quotes: ci" does that in one go. Leave the two ids as they are.',
        'vimsy check names a line: the mistake is on that line or the one above. The usual suspects: a missing comma at the end of a line, or a missing quote.',
        'No tick for the commit?  git status  shows what is still red:  git add .  and commit again.',
        'In order:  cd myisle  then  ls zones  then  vim zones/myisle.lua  (change some words, then :wq)  then  vimsy check .  then  git init  then  git add .  then  git commit -m "My first island"',
      },
      solve = { 'cd myisle', 'ls zones', { 'vim zones/myisle.lua', keys = '/My Island\rcwBot\27:wq\r', wait = 1500 }, 'vimsy check .', 'git init',
        'git add .', 'git commit -m "My first island"' },
    },
  },
  gems = {
    { id = 'yard.remote', cat = 'git', t = 'A remote', q = 'In git, what is a remote?',
      a = 'A copy of a repository kept somewhere else, usually on another computer. Your own copy knows it by a short name and an address.' },
    { id = 'yard.origin', cat = 'git', t = 'origin', q = 'What is `origin` in git?',
      a = 'The usual name of a repository\'s first remote: the place its commits are pushed to and pulled from. It is only a name, given by tradition.' },
    { id = 'yard.push', cat = 'git', t = 'git push', q = 'What does `git push` do?',
      a = 'It sends your new commits to the remote. Only commits travel: changes you have not committed stay behind.' },
    { id = 'yard.addremote', cat = 'git', t = 'git remote add', q = 'How do you tell a repository about a remote called `origin`?',
      a = '`git remote add origin <address>`. The address can be a folder, or a URL on a server.' },
    { id = 'yard.upstream', cat = 'git', t = 'git push -u', q = 'What does the `-u` do in `git push -u origin main`?',
      a = 'It remembers `origin` as the usual place for this branch. After that, a bare `git push` or `git pull` knows where to go.' },
    { id = 'yard.remotev', cat = 'git', t = 'git remote -v', q = 'Which command lists a repository\'s remotes with their addresses?',
      a = '`git remote -v`. It shows each remote\'s name and the address used to fetch and to push.' },
    { id = 'yard.clone', cat = 'git', t = 'git clone', q = 'What does `git clone <address>` do?',
      a = 'It makes a new folder with a full copy of the repository at that address: every file and the whole history. It also sets `origin` to where the copy came from.' },
    { id = 'yard.trust', cat = 'cs', t = 'Installing is trusting', q = 'Why think twice before installing a stranger\'s add-on?',
      a = 'An add-on is a program: it can do anything on your computer that you could. Install from people you trust, or read the code first.' },
    { id = 'yard.opensource', cat = 'cs', t = 'Open source', q = 'What does it mean for a program to be open source?',
      a = 'The code of the program is published for anyone to read, copy and improve. Git, Neovim and Linux are all open source.' },
    { id = 'yard.pull', cat = 'git', t = 'git pull', q = 'What does `git pull` do?',
      a = 'It fetches the new commits from the remote and brings your copy up to date with them. A clone never updates by itself.' },
    { id = 'yard.ahead', cat = 'git', t = 'Ahead of origin', q = '`git status` says "Your branch is ahead of \'origin/main\' by 2 commits". What does that mean?',
      a = 'You have made two commits that the remote does not have yet. `git push` sends them.' },
    { id = 'yard.rmrf', cat = 'terminal', t = 'rm -r', q = 'How do you delete a folder and everything in it, in a shell?',
      a = '`rm -r folder`. Add `f`, as in `rm -rf`, and it never stops to ask. There is no bin to fish things out of: read the line twice before you press Enter.' },
    { id = 'yard.errors', cat = 'cs', t = 'Reading an error message', q = 'An error message usually names a file and a line. Where do you look first?',
      a = 'At that line, and the one just above it: the mistake is often a little before the place where the computer noticed.' },
    { id = 'yard.text', cat = 'cs', t = 'Plain text', q = 'Why do programmers keep nearly everything in plain text files?',
      a = 'Any editor can open them, a person can read them, and git can show exactly which lines changed. Code, settings, and Vimsy\'s own islands are all plain text.' },
    { id = 'yard.github', cat = 'git', t = 'GitHub', q = 'What is GitHub?',
      a = 'A website that keeps git repositories on its servers: a remote that anyone on the internet can reach, if you let them. Most open code in the world is shared there.' },
  },
}
