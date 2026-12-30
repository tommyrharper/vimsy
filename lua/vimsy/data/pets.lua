-- Bytelings: pets that follow you. Each name is a word worth knowing.
-- how: shown while locked. test(S, Sv): unlocks by itself when true; others are challenge rewards.
-- zone: counted only once that zone is open.
local function zone(id)
  return function(S)
    local D = require('vimsy.data')
    for _, c in ipairs(D.zone[id] and D.zone[id].challenges or { false }) do
      if not c or not S.done[c.id] then return false end
    end
    return true
  end
end

return {
  { id = 'tab', name = 'Tab the cat', glyph = 'ö', how = 'Stuck at the end of the pier in Pebble Cove.',
    fact = 'The Tab key jumps ahead, and in a terminal it finishes a word you started typing.',
    art = { [[  /\_/\  ]], [[ ( o.o ) ]], [[  > ^ <  ]], [[  (") (")]] } },
  { id = 'queue', name = 'Queue the duckling', glyph = 'õ', how = 'Waiting in line somewhere along Word River.',
    fact = 'A queue is a line: the first one in is the first one out.',
    art = { [[    __   ]], [[  >(o )__]], [[   ( ._> ]], [[    `--' ]] } },
  { id = 'echo', name = 'Echo the bat', glyph = 'ê', how = 'Sleeps in the deepest Echo Cave.',
    fact = '`echo` is the command that says back whatever you give it.',
    art = { [[ /\   /\ ]], [[/  \o/  \]], [[\/\(")/\/]], [[    ""   ]] } },
  { id = 'stack', name = 'Stack the turtle', glyph = 'ô', how = 'Lives on top of Stack Mountain.',
    fact = 'A stack is a pile: the last thing put on is the first taken off.',
    art = { [[   ____  ]], [[  /_|__\ ]], [[ o(_____)]], [[   "   " ]] } },
  { id = 'pipe', name = 'Pipe the otter', glyph = 'ø', how = 'Swims in Loop Lagoon.',
    fact = 'A pipe `|` sends the output of one command into the next one.',
    art = { [[  .---.  ]], [[ ( o.o ) ]], [[ /(   )\ ]], [[~~~~~~~~~]] } },
  { id = 'loop', name = 'Loop the snail', glyph = 'ò', how = 'Goes round and round in Loop Lagoon.',
    fact = 'A loop runs the same lines again and again.',
    art = { [[    .--. ]], [[ oo ( @ )]], [[  \\_\_/_]], [[  ~~~~~~~]] } },
  { id = 'cache', name = 'Cache the squirrel', glyph = 'ç', how = 'Hides nuts in Function Forest.',
    fact = 'A cache keeps things close by so the next fetch is fast.',
    art = { [[  (\_/)  ]], [[  (o.o) @]], [[  (> <)/ ]], [[   " "   ]] } },
  { id = 'byte', name = 'Byte the hedgehog', glyph = 'ë', how = 'Counts to 255 in the Bit Bog.',
    fact = 'A byte is 8 bits: a number from 0 to 255.',
    art = { [[  ,,,,,  ]], [[ /////\  ]], [[(/////o> ]], [[ "   "   ]] } },
  { id = 'ping', name = 'Ping the dolphin', glyph = 'û', how = 'Answers calls at Network Harbour.',
    fact = '`ping` asks another computer "are you there?" and times the answer.',
    art = { [[     __  ]], [[ ___/o \_]], [[<___    _]], [[    \__/ ]] } },
  { id = 'branch', name = 'Branch the monkey', glyph = 'å', how = 'Swings through Git Grove.',
    fact = 'A branch is your own copy of the work, safe to try things in.',
    art = { [[  .---.  ]], [[ (o o )) ]], [[  (_)_/  ]], [[  /| |\  ]] } },
  { id = 'root', name = 'Root the mole', glyph = 'ã', how = 'Digs under Terminal Town.',
    fact = '`root` is the user who may do anything, and `/` is the root of all folders.',
    art = { [[   ___   ]], [[  (o.o)  ]], [[ /( " )\ ]], [[^^     ^^]] } },
  { id = 'daemon', name = 'Daemon the owl', glyph = 'î', how = 'Watches the Bit Bog by night.',
    fact = 'A daemon is a program that runs quietly in the background, like a web server.',
    art = { [[  ,___,  ]], [[  (O,O)  ]], [[  /)_)\  ]], [[   " "   ]] } },
  { id = 'clone', name = 'Clone the starfish', glyph = 'ä', zone = 'yard', how = 'Clinging to something in the Boatyard.',
    fact = '`git clone` makes a full copy of a repository: every file and the whole history.',
    art = { [[    /\   ]], [[ <_(..)_>]], [[   /  \  ]], [[  /_/\_\ ]] } },
  { id = 'sort', name = 'Sort the mountain goat', glyph = 'é', how = 'Climbs the Algorithm Peaks.',
    fact = 'Sorting puts things in order, and it is the classic first algorithm.',
    art = { [[ ((  ))  ]], [[  \(oo)  ]], [[  /|__|~ ]], [[  d  b   ]] } },
  { id = 'null', name = 'Null the ghost', glyph = 'ï', how = 'Appears to those who own 100 gems.',
    fact = 'Null means "nothing here". Python calls it None.',
    test = function(S) return require('vimsy.util').count(S.gems) >= 100 end,
    art = { [[  .---.  ]], [[ ( o o ) ]], [[ |  o  | ]], [[ '^v^v^' ]] } },
  { id = 'lazy', name = 'Lazy the sloth', glyph = 'ü', how = 'Comes home with you after the Workshop.',
    fact = 'LazyVim is Neovim dressed up with everything ready. Lazy loads things only when needed.',
    test = zone('workshop'),
    art = { [[ _______ ]], [[( -   - )]], [[ ( 'o' ) ]], [[  |\_/|  ]] } },
  { id = 'port', name = 'Port the puffin', glyph = 'ù', zone = 'lighthouse', how = 'Nests at the very top of the Lighthouse.',
    fact = 'A port is a numbered door on a computer: web pages knock on 443, ssh on 22.',
    art = { [[   .-.   ]], [[  (o )=> ]], [[  /(  )  ]], [[   ^ ^   ]] } },
}
