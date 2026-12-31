# Writing zones

A zone is one Lua file in `lua/vimsy/data/zones/` that returns a table. `cove.lua` is the model for tone and pacing; `tests/zones/lab.lua` shows one of everything the engine can do. Zones outside the course (more puzzles, a new subject) are modules: [modules.md](modules.md).

```lua
return {
  id = 'river', n = 2, name = 'Word River', start = 'river.bank',
  badge = 'River Rat',          -- name of the badge for finishing every challenge (default: the zone name)
  after = 'All done here.',     -- goal line once every goal is met (optional)
  goals = { { cond, 'What to do next' }, ... },
  rooms = { { id, name, map, things, intro, tip, who }, ... },
  challenges = { { id, type, name, ... }, ... },
  gems = { { id, cat, t, q, a }, ... },
  cast = { river_ferry = { name = 'The Ferryman', glyph = 'F', hl = 'VimsyCyan', art = { ... } } },   -- optional
}
```

Ids of rooms, challenges and gems start with `<zone id>.` and are unique. Everyone who speaks (`npc`, `who`) is in `data/cast.lua`, and every byteling speaks under its pet id. A character only one zone needs goes in that zone's `cast`, id `<zone id>_<name>`: `name`, `glyph` on the map, `hl` (`VimsyGold Orange Bad Good Blue Purple Cyan Pink`) and `art`, a portrait of at most 4 rows by 9 columns. `goals` are met in order; the first unmet one is the line at the bottom of the screen, so write each as the next thing to do, at most 50 letters.

## The course

| n | id | name | start room | Vim keys (exactly these) | Ideas | Bytelings | Cast |
|---|----|------|-----------|--------------------------|-------|-----------|------|
| 1 | cove | Pebble Cove | cove.beach | `h j k l 5 :w :q` | terminal, bit, Normal mode | tab | bit |
| 2 | river | Word River | river.bank | `w b e i Esc x` | `print`, strings, numbers, `+ - * /`, comments | queue | bit, ada |
| 3 | caves | Echo Caves | caves.mouth | `0 ^ $ f F t T ; , a A I r` | variables, `+` on strings, `str()`, `len()`, f-strings, `input()`, `int()` | echo | bit, ada, grace |
| 4 | mountain | Stack Mountain | mountain.trail | `gg G { } o O dd u Ctrl-r yy p P :5` | booleans, comparisons, `if/elif/else`, indentation, `and or not`, `%` | stack | turing, ada |
| 5 | town | Terminal Town | town.gate | `dw D cw cc C . :wq :q!` | the shell: `pwd ls cd mkdir touch cat cp mv rm`, paths, `man`, `echo`, `>`, `python3 file.py` | root | shell, page, sudo |
| 6 | grove | Git Grove | grove.path | `q` | git: `init status add commit log diff branch switch merge`; the journal | branch | git, linus |
| 7 | lagoon | Loop Lagoon | lagoon.shore | `/ ? n N * # J >> << v V` | `for`, `range`, lists, `while`, running totals; pipes, `grep wc sort head tail` | pipe, loop | grep, ada |
| 8 | forest | Function Forest | forest.edge | `W B E ge g_ % ciw ci" ~ yw :s :%s` | functions, `return`, dicts, string methods; `chmod +x`, shebang, scripts, `PATH` | cache | linus, ada, grace |
| 9 | bog | Bit Bog | bog.gate | `H M L Ctrl-v Ctrl-d Ctrl-u zz` | binary, bytes, `ord chr`; processes, `&`, `jobs ps kill`, env vars, exit status | byte, daemon | kernel, turing, cron |
| 10 | harbor | Network Harbour | harbor.dock | `:e :help` | IP, DNS, ports, HTTP, `curl`, what ssh is | ping | keeper, shell |
| 11 | yard | The Boatyard | yard.slip | none | git remotes: `remote add`, `push`, `clone`, `pull`; installing, checking and writing a module | clone | yard_origin, bit |
| 12 | peaks | Algorithm Peaks | peaks.base | none | LeetCode-easy puzzles | sort | turing, grace, ada |
| 13 | workshop | The Workshop | workshop.door | none | her own project, LazyVim | (lazy comes by itself) | everyone |
| 14 | lighthouse | The Lighthouse | lighthouse.shore | none | ssh for real: keys, `ssh`, `scp`, a page on the web, a first deploy | port | keeper |

Nothing is used before it is taught: a challenge may use keys, commands and Python from earlier zones and from earlier in its own zone, never from later. The checker fails a zone that teaches a key of another zone or misses one of its own (`lua/vimsy/check.lua`, the fourth field of `data/keys.lua`).

The way through: the room with the door to the next zone has id `<zone>.end` (the cove's is `cove.pier`). Each start room has a spawn `@` and a door `<` with `g = '←'` back to the end room of the zone before. A zone's last goal is `seen:<next start room>`.

Git comes early on purpose. The Grove ends with the player making the journal (`~/.vimsy/journal`, where the game writes its progress) a repository of their own, and from then on they commit it themselves. The Boatyard gives it a remote, so a save becomes add, commit, push, and has the player clone, update, remove and write a module: see *The journal* below and [modules.md](modules.md).

The Lighthouse is `optional = true`: hidden from the map and left out of every count until the player is let in at one (the flag `lighthouse`). Its door is on the harbour's point.

The story is light: the island of Vimsy lives inside the terminal, Bit shows the player round, and the *bytelings* (small creatures named after computing words) are lost or in trouble all over it. Each zone has a little story of its own, a local character, a byteling to rescue as a late reward and a last "boss" challenge. The Workshop at the end is where the player builds something of their own.

## Teaching

The player has never programmed and may never have opened a terminal. They are an adult: warm and playful, never childish.

- One new idea per challenge. Show it, then ask for it. Say in one line why it matters.
- Every term is explained the first time it is used, in plain words.
- A key gets a rune with a `say` that gives a way to remember it, then at once a trial or edit that needs it, and it comes back later.
- Briefs are short. Hints go from a nudge to nearly the answer; the last hint of a code challenge gives the lines.
- A code brief shows the new syntax with other values than the answer. Starting code carries comments that lead the way.
- A quiz has 2 to 4 questions, wrong options that are plausible or funny, and a `why` that teaches.
- Short sentences, British spelling in prose, `{{name}}` now and then. Never assume the player's gender or job. No em dash.
- Variety: never three challenges of one type in a row. Chests off the path, shards along the clever route.

## Text

`say`, `brief`, `why`, hints and gem texts are marked up: `` `code` `` (a key or code; spaces inside never wrap), `*emphasis*`, and `{{name}}` and `{{idea}}` (the player's name and project; two braces, so a Python `{name}` in a lesson stays as it is). In the Lighthouse `{{user}}`, `{{box}}` and `{{fingerprint}}` are the player's login, the server's address and its key's fingerprint, also in `solve` and in a `ran` pattern. Put anything with a `*` in it inside backticks. In a brief, `\n` starts a new paragraph, and a paragraph that begins with two spaces is code, shown as it is and never wrapped: at most 28 wide in a code brief, 72 elsewhere. A `say` may be a list of pages; a page shows four rows of about 50 letters.

## Maps

A map is a list of rows of equal width, at most 78 by 18. One character is one cell.

| char | drawn | |
|------|-------|-|
| space `_` `,` `.` | blank, stone, grass, sand | floor |
| `#` `%` `^` | `█` `♣` `▲` | wall, tree, rock: solid |
| `~` `;` `"` | water, pit, bog | cannot be walked, can be jumped |
| `=` `!` `+` | `═` `║` `╬` | planks: floor |
| `*` | `◆` | shard: +2 xp, walkable |
| `&` | `★` | goal of a trial |
| `@` | | where the hero appears |
| a key of `things` | | that thing |
| anything else | itself | text: walkable, and what the word keys jump between |

Text beside water, a pit or a bog is drawn as lily pads, stepping stones or logs. `.` is sand, so a word on the map cannot contain a dot. A thing must not touch a text character: give it a free letter and a glyph `g`.

`h j k l` walk one cell onto floor, text, shards, runes, doors and goals. Every other move is the real Vim motion run on the map as it is drawn, where floor, water, pits, bogs, sand, grass and stone are all spaces. So `w b e` hop between words, where a run of letters is a word and so is a run of symbols (walls, trees, planks, shards, a `?`); `f` finds a drawn character; `0` and `$` go to the first and last column of the row, `^` to its first drawn character. A jump works only when it lands on a walkable cell in the same region. A region is what can be reached without crossing a wall or a solid thing; water, pits and bogs join it. A refused jump shows a toast and costs nothing.

- Signs, chests, spots, npcs and locked gates are solid. In a corridor one cell high they block the way: leave a second row to walk round them.
- `0` and `$` need the first and last cell of the row to be walkable: end such a row in floor, a shard or a door, not a wall.
- Rows are never empty, so `{` and `}` only reach the first and last row. Teach them in edit challenges.
- `gg G H M L` keep the column. `Ctrl-d Ctrl-u zz :5 Ctrl-v` are not moves on the map: teach them in edit challenges.
- The word, find and search keys never land on a blank cell (`t` and `T` do, beside their target). `0 $ gg G H M L` land wherever the column is, blank or not.
- A search (`/word`, `?word`, `*`, `#`, `n`, `N`) jumps like any other move, wherever the word is drawn in the region.
- A spot only a jump leads to, such as a lily pad or a ledge, needs a jump that leads out with the keys found by then (`tests/stuck.lua`). A player who bumps about on it is told that jump.

On the island the player may use every key found so far. A room lists `keys = {...}` to allow only those (trials always do).

Room fields: `id`, `name`, `map`, `things`, `intro = { say, give, ... }` (run the first time the room is entered, spoken by `who`, default `bit`), `tip` (toast on Enter).

## Things

`things = { ['c'] = {...} }` puts a thing on every cell of the map that holds the character `c`.

| thing | fields | |
|-------|--------|-|
| `npc = 'castid'` | `talk` | solid. `talk` is a list of acts; the first whose `when` holds is played, the last has no `when` |
| `sign = 'text'` or pages | | solid, drawn `¶` |
| `exit = 'room.id'` | `g` (default `→`) | door. The hero arrives beside the door that leads back |
| `gate = cond` | `say`, `who` | solid `▒` until `cond` holds, then floor. The checker refuses one that can be walked round or jumped past. `say` is what a bump says, spoken by `who` (default the sign) |
| `spot = 'challenge.id'` | `g`, `say`, `who` | solid. Starts the challenge. Drawn `g` (default `?`) until it is done, then `✓`. `say` is spoken before each play until it is done |
| `rune = 'w'` or a list | `say`, `g` | walkable. Gives the keys, once |
| `chest = reward` | `say` | solid. Opens once |
| `trigger = act` | `who` | invisible floor. Runs the act once when stepped on |
| `goal = true` | `g` | the goal of a trial, drawn as `g` |
| none of these | `g`, `kind`, `hl` | decoration: `kind = 'wall'` makes it solid |

Every thing takes `when = cond` (not there until it holds), `off = {thing}` (what stands there until then) and `g`. A decoration with `say` speaks when bumped.

A **condition** is a challenge id (true once done), a flag name, or `{ done =, flag =, key =, stars =, saved = true, pushed =, no = cond }` where `done`, `flag`, `key` and `pushed` take one name or a list. `saved` holds once the player has committed the journal since it became theirs to keep, and stays true. `pushed` names challenges whose pages the journal's remote holds. Flags: `seen:<room id>`, `cmd:w` (saved with `:w` on the map), `cmd:q`, `idea` (the player has named their project), `lighthouse` (the player is let in at one), `journal` (the player keeps the journal with git), and any name set by `flag =`.

An **act** (npc talk entry, trigger, room intro) runs in this order: `flag = 'name'`, `say`, `idea = true` (asks what they want to build), `mentor = true` (hands over the mentor note), `give = reward`, `start = 'challenge.id'`, `go = 'room.id'`. `who` names another speaker.

A **reward** (`give`, `chest`, a challenge's `reward`): `{ xp, gems = {ids}, keys = {...}, pet = 'id', badge = 'id', flag = 'name' }`.

## Challenges

Shared fields: `id`, `type`, `name`, `gems = {ids}` (flashcards given on the first clear), `reward`, `teach = {keys}` (keys given on the first clear), `xp`, `who` (speaker), `hints = {...}`. First clear pays 15 xp for a quiz, 20 trial, 20 edit, 30 code, 25 shell, plus 5 a star; a replay pays 5 for each new star. Every challenge is started by a spot, or by `start` in an npc's talk, a trigger or an intro. Finished ones can be replayed from the world map.

### quiz

`ask`, `options` (at most 5, 50 letters each), `answer` (index), `why`; or `qs = { {ask, options, answer, why, who}, ... }`. Three stars with no wrong pick.

### trial

A little map of its own: `map`, `things` (usually only a `goal`), `keys` (the only keys allowed; list earlier ones too if wanted), `brief` (pages, spoken the first time). Reach `★`. `need = 'all'`: every shard first; `need = 'order'`: every shard, in reading order. `counts = true`: par assumes counts are used, say so in the brief.

Stars are for few keys: 3 at par, 2 up to `par * 1.5 + 1`. Par is the fewest keys the solver finds with the allowed keys. Give `solve = 'keys'` when the best way needs `n N ; ,` (the solver never tries them) or when par should be easier than the true best: par is then the key count of `solve`, and the bot plays it. A count costs its digits; a search costs the key, the word and Enter. Hints are free in a trial.

### edit

Turn `start` into `goal` (lists of lines, at most 36 wide, 32 with `nu`). Fields: `brief` (at most 8 rows), `solve` (the keys of the intended way, written like `ihello<Esc>`, `<C-r>`, `:s/a/b/<CR>`), `cursor = { row, col0 }`, `ft = 'python'`, `nu = true`, `deny = {keys}` (switched off), `must = {keys}` (have to be typed outside Insert mode, or it does not count as solved), `macro = true` (allows `q`), `long = true` (a text meant to scroll).

Every key counts, typed letters too. A Backspace that wipes a letter typed in the same Insert or `:` line is free and gives that letter back. Par is the key count of `solve`: 3 stars at par, 2 up to `par * 1.6 + 2`. So write `solve` as the natural way with the keys taught so far, and say in the brief which key the lesson is about. `Ctrl-d` and `Ctrl-u` move by the height of the window, which differs between the checker and the game: follow them with an absolute move (`30G`, `:30`, a search) before changing anything.

`:5`, `:s` and `:%s` work in an edit challenge, and `must = { ':' }` asks for an Ex command. With `ft = 'python'` Neovim indents by itself after a line ending in `:`, here and in code challenges, so `solve` types no indent of its own there.

`:5`, `:s` and `:%s` are all the Ex commands an edit challenge takes. `:e`, `:help`, `:!` and windows are not allowed there (teach those in a shell mission with real vim).

### code

A real Python file, run on `:w`. The cursor starts on the last line of `start`: before `o` is taught (zone 4), end `start` with an empty line and tell them to press `i`. Fields: `brief` (in a box 28 wide, at most 20 rows), `start` (at most 12 lines, must not pass, and must end by itself: no loop that only the player's fix would stop), `solution` (must pass; lines at most 40 wide), `check`, `hints` (the last one gives the lines; after it the menu offers the answer for one star), `stdin = 'Ada\n'` for `input()`, `limit` (seconds, default 4). Stars: 3 with no hint, 2 with one, else 1. Hints are spoken by `who`, default `ada`.

`check` is one check or a list, each with an optional `say` (how the test is named on screen):

- `{ kind = 'stdout', want = 'hello\n' }`: prints exactly this.
- `{ kind = 'has', want = 'text' }` or a list: the output contains it.
- `{ kind = 'lines', n = 3 }`: prints this many lines.
- `{ kind = 'src', has = {'for '}, lacks = {'print(6)'} }`: the code itself, without its comments and docstrings, contains or avoids these. Spaces do not count, and `'for '` is the whole word. Prefer `again`, `calls`, `call` and `expr`, which test what the code *does*: a right answer may be written in many ways.
- `{ kind = 'vars', vars = { x = '5' } }`: variables have these values (Python expressions).
- `{ kind = 'call', fn = 'double', cases = { { '2', '4' }, { '"ab"', '"abab"' } } }`: `double(2) == 4`. Arguments and results are Python expressions. A case may list several results, each of them right.
- `{ kind = 'expr', cases = { { 'len(names)', '3' } } }`: any expression. Give a long one a `say`.
- `{ kind = 'again', cases = { { set = { fish = '11' }, stdin = 'Ada\n', want = 'Big spender\n' } } }`: runs the whole program once more, with the first `fish = ...` changed to another value, or with other typing, and it prints exactly this (in a case, `ends = true`: ends with this, `has = true`: contains it). The way to refuse a typed-out answer.
- `{ kind = 'calls', fn = 'NAND', run = '[NOT(0), NOT(1)]', least = 2, say = '...' }`: running this expression calls `NAND` at least twice.

The cases should tell the right answer from the likely slips: the last item left out, `<=` for `<`, the first one that fits instead of the best one. What `input('...')` asks is not counted as printed.

Python 3.8 and later, standard library only. No `match`, no `list[int]` hints, no `|` in types.

### shell

Real bash in a sandbox, the *practice island*: `~/.vimsy/sandbox/<id>/`, made fresh on every play. The prompt reads `name@vimsy:path$`. `hint` gives the next hint, `answer <text>` hands in an answer, `exit` leaves, `vim` opens the game's own Neovim. `rm`, `mv` and `rmdir` refuse to touch anything outside the sandbox.

Fields: `brief`, `goals` (at most 7; brief rows plus goals at most 12, about 7 when vim is opened inside), `solve` (the commands the bot types), `hints` (plain text, printed in the terminal 76 wide: no markup, commands set off by two spaces, the last one starting "In order:"), `files = { ['notes.txt'] = {lines} or 'text', ['dir/'] = true }`, `exec = {paths}` (made runnable), `setup` (a bash line run in the sandbox first; `{{name}}` is filled in here and in `files`), `needs = { 'git' }` (tools that must work, else the player is told how to install them: only `git`, `python3`, `curl` or `ssh`, since each is tried with `--version`. For `man`, which a Mac has and a tiny Linux may lack, let the goal be `ran = '^man '` with `fail = true`).

Goals are met in order and stay met. Each has `say` (at most 70 wide) and one check:

- `ran = 'lua pattern'`: a command that matches was run and succeeded (`fail = true`: it may fail; `but = 255`: it may fail with any status except this one, which is what `ssh` gives when it never got there). The pattern sees the whole command line: `'^ls'`, `'^grep .+ | *wc'`, and a `-` is written `%-`. One command ticks one `ran` goal.
- `file = 'path'` with `contains = 'text'`, `is = 'whole text'`, `lines = n`, `exec = true`.
- `dir = 'path'`, `absent = 'path'`, `cwd = 'path'` (they went there).
- `answer = 'text'`: they typed `answer text` (case does not matter). The way to check what a command printed. `answer = { file = 'path' }`: the text is whatever that file holds at the moment, for a word that is new each time.
- `sh = 'bash test'`: this line succeeds in the mission's folder. Run again after each command, so keep it quick and without side effects.

Paths are relative to the sandbox. In `solve` a step may be `{ 'vim notes.txt', keys = 'ihello\27:wq\r', wait = 400 }`: raw bytes typed once vim is up.

- `real = true`: the shell starts in the real home folder and paths are relative to it. `free = true`: no guard on `rm` and `mv`. Only for missions that must leave something real behind (the Workshop). In tests the home folder is a temporary one.
- A server in a mission is started by the player in the background and bound to this computer only: `python3 -m http.server 8123 --bind 127.0.0.1 &`. Background jobs are killed when the mission ends.
- Works on macOS and Linux alike: bash 3.2, BSD tools. No GNU-only flags (`ls --color`, `sed -i` without a suffix, `grep -P`, `head -n -1`), no `ping`, nothing that needs `sudo`. `wc` pads its output differently on each, so check a count with `answer`.
- Git missions: `needs = { 'git' }` and, in a sandbox, a `.gitconfig` in `files` with a user name and an email. In every mission `git init` makes the branch `main`, `git commit` without `-m` opens the game's Neovim, git never pages its output, and a commit with no name and email set fails with git's own "Please tell me who you are".
- `at = 'journal'` (with `real = true`): the shell opens in that folder of `~/.vimsy` and goal paths are relative to it; git looks no higher than `~/.vimsy` for a repository. `rm` and `mv` touch nothing there, unless `own = true` gives them that folder in place of the sandbox. `plain = true`: not a challenge of the course (no stars, no xp).

## The journal

Progress lives in `~/.vimsy/journal/progress.json`, beside a `logbook.md` the game keeps. The mission that gives the flag `journal` (`grove.journal`) has the player run `git init` there and make the first commit. After that every finished challenge is a *page* that waits for a commit: the top bar shows `± n`, and with 5 waiting (`VIMSY_CAP` in tests) Twig opens the Save mission before the next new challenge. Menu, Journal, `s` opens it at any time. A gate with `saved = true` waits for the first commit made that way.

Once the journal has a remote (`yard.remote` adds a bare repository in `~/.vimsy/boathouse`) the bar also shows `↑ n`, the commits not pushed yet, and the Save mission ends with `git push`. A push that fails never blocks play.

## Gems

A gem is a flashcard: `{ id, cat, t = 'title', q = 'question', a = 'answer' }` with `cat` one of `vim terminal python cs net git`. It is given by a challenge's `gems`, a chest or a `give`, so the player only ever gets cards for what they have done. They are drilled in the game and sent to Anki, so each must stand alone outside the game: one fact, a question that makes sense with no context, a short answer.

## Checking

```sh
tests/run.sh                 # everything: the lab, then all zones
tests/run.sh river           # checker and bot for one zone
```

To work on zones before their neighbours exist, put links to them in a folder of your own and point `VIMSY_ZONES` at it:

```sh
mkdir -p /tmp/z && ln -s $PWD/lua/vimsy/data/zones/river.lua /tmp/z/
VIMSY_ZONES=/tmp/z CHECK_KEYS=1 tests/run.sh river
```

The checker reads the files; the bot plays them like a careful player: every room, thing and challenge, from the author's `solve` or `solution`, wanting three stars everywhere, every shard, every gem. `BOT_ZONE` (what `run.sh river` sets) starts in that zone with the keys and finished challenges of the zones before it. `BOT_UNTIL=<challenge id or flag>` stops the bot once that is done and leaves its home as a save to look at by hand.

To look at a screen, start the game in a room or straight in a challenge:

```sh
VIMSY_HOME=/tmp/h VIMSY_ZONES=/tmp/z VIMSY_WARP=river.bank bin/vimsy     # a room
VIMSY_HOME=/tmp/h VIMSY_ZONES=/tmp/z VIMSY_WARP=river.hop bin/vimsy      # a challenge
```

`tools/shot.py` does the same in a headless terminal and saves what it shows as text and as a picture.
