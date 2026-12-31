-- Zone 10: :e and :help; IP addresses, localhost, DNS, ports, client and server, HTTP and status codes, URLs, curl; what ssh is.

-- The one server of the zone: port 8123, and never reachable from another computer.
local SERVE = 'python3 -m http.server 8123 --bind 127.0.0.1 &'
local SERVED = '^python3%s+%-m%s+http%.server%s+8123%s+%-%-bind%s+127%.0%.0%.1%s*&'
-- The bot types faster than a server starts (half a minute on some Macs): its first fetch waits for the port.
local PATIENT = 'curl -s --retry 60 --retry-connrefused --retry-delay 1 '
local EARLY = '"Failed to connect"? The server is still waking up. Once it says "Serving HTTP", ask again: press Up until your curl is back, then Enter.'

local function shelf()
  return {
    ['tide.txt'] = 'TIDES FOR NETWORK HARBOUR\nhigh water  06:12\nlow water   12:31\nAll boats welcome. Mind the dolphin.\n',
    ['boats.txt'] = 'IN HARBOUR\nUnsinkable II\nSea Biscuit\nKnot Found\n',
  }
end

return {
  id = 'harbor', n = 10, name = 'Network Harbour', start = 'harbor.dock',
  goals = {
    { 'harbor.address', 'Walk into Bit, the B, on the quay' },
    { 'harbor.berths', 'Up the jetty: sail the berths at the ?' },
    { 'harbor.plates', 'Check the boat plates: the ? by the gate' },
    { 'seen:harbor.office', 'Through the gate → to the Harbour Office' },
    { 'harbor.serve', 'Hop the boats with w to the Captain, the C' },
    { 'harbor.links', 'Mend the notice board: the ? on the north wall' },
    { 'harbor.books', 'Do the books: the ? by the south wall' },
    { 'seen:harbor.point', 'East → to Lamp Point' },
    { 'harbor.ssh', 'Meet the Keeper, the K' },
    { 'harbor.manual', 'The Keeper knows every key. Ask how: the K again' },
    { 'harbor.journey', 'Mend the logbook: the ? on the south sand' },
    { 'seen:harbor.end', 'Out along the planks → to the Breakwater' },
    { 'harbor.codes', 'Walk into Bit, the B' },
    { 'harbor.pong', 'Answer Ping, the û, at the end of the jetty' },
    { 'seen:yard.slip', 'Up the cliff path ↑ to the Boatyard' },
  },
  rooms = {
    {
      id = 'harbor.dock', name = 'The Quay',
      tip = '`H` lifts you to a raft above, `L` drops you to one below, `M` comes back.',
      map = {
        '~~~~~~~~~~~~~~~~~~=*=~~~~~~~~~~~~~~~~~~~~~~~=*=~~~~~~~~~~###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~T~~~~~~~~~~~~~~~~~~~~~~~###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~!~~~~~~~~~~~~~~~~~~~~~~~###',
        'nnn~~~~~~____B_______S________________________________P__###',
        '<@=======________________________________________________|_>',
        'uuu~~~~~~________________________________________________###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~###',
        '~~~~~~~~~~~=*=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~=$=~~~~~~~~~~###',
      },
      intro = {
        say = {
          'Land ho! *Network Harbour*, {{name}}. Every message between computers sails through a harbour like this one: letters, photos, cat videos, all of it by boat.',
          'But listen. No horns. No gulls with opinions. Not one boat at the quay. This harbour is not resting: it is *shut*. Come and find me on the quay. I am the `B`.',
        },
      },
      things = {
        ['<'] = { exit = 'bog.end', g = '←' },
        n = { g = '▄', kind = 'wall', hl = 'VimsyPlank' },
        u = { g = '▀', kind = 'wall', hl = 'VimsyPlank' },
        B = { npc = 'bit', talk = {
          { when = { no = 'harbor.address' }, start = 'harbor.address', say = {
            'Every harbour has an *address*, so that boats can find it: four numbers with dots between them. This one is `127.0.0.1`. Each number is one *byte*, and you know how high a byte can count.',
            'Now, `127.0.0.1` is a special one. It always means *this very computer*: the one you are sitting at. It even has a nickname, `localhost`. Ready for the harbour exam?',
          } },
          { when = { no = 'harbor.berths' }, say = 'A harbour has thousands of *berths*, and every berth has a number. See the jetty north of the quay? Sail the berths at the `?` on its end. Your `/` will do the steering.' },
          { when = { no = 'harbor.plates' }, say = 'One more job on this quay: the gatehouse, the `?` by the east gate. Every boat shows its address there, and some of them are fibbing.' },
          { say = 'The Harbour Office is through the gate `→`. The Captain went ahead to open up. Mind the gap: the way across is over the moored boats.' },
        } },
        S = { sign = 'NETWORK HARBOUR. Address: `127.0.0.1`. Berths: 0 to 65535. Boats today: 0. Harbour master: Capt. Shell (out ferrying, back soon).' },
        T = { spot = 'harbor.berths', when = 'harbor.address' },
        P = { spot = 'harbor.plates', when = 'harbor.berths', who = 'bit', say = 'The gatehouse. Every boat that comes in holds up an address plate here. The gate keeper is... out. It is a *very* relaxed harbour.' },
        ['$'] = { chest = { gems = { 'harbor.portrange' } }, say = 'A harbour chart, rolled up tight. In the margin: "Berths run from `0` to `65535`, because a berth number is kept in *two bytes*. Ask Bit to do the sum."' },
        ['|'] = { gate = { done = { 'harbor.berths', 'harbor.plates' } }, say = 'The harbour gate opens for those who know their berths and their plates: the `?` up the jetty, then the `?` right beside this gate.' },
        ['>'] = { exit = 'harbor.office' },
      },
    },
    {
      id = 'harbor.office', name = 'The Harbour Office',
      tip = '`w` hops the boats. `H` and `L` reach the rafts. A dinghy answers to her name.',
      map = {
        '~~~~~~~~~~~~~~~~~~~~=*=~~~~~~~~~~~~~~~~~~~~~~~~~############',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~*Dot~~~~~~~~~~~~~~~############',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~############',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#_____N__###',
        '__X_~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~__#__C_____###',
        '<@__~~Unsinkable~II~~Sea~Biscuit~~Knot~Found_____________|_>',
        '____~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~__#________###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#___Y____###',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~############',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~############',
        '~~~~~~~~~=*=~~~~~~~~~~~~~~~~~~~~~~~=$=~~~~~~~~~~############',
      },
      intro = {
        say = 'The *Harbour Office* is across the water, and the boats moored here have not moved in days. Hop them with `w`: nobody minds. The Captain is inside, the `C`.',
      },
      things = {
        ['<'] = { exit = 'harbor.dock', g = '←' },
        X = { sign = 'MOORINGS. Tied up today: *Unsinkable II*, *Sea Biscuit* and *Knot Found*. The dinghy *Dot* has slipped her rope again. If seen, call her by name.' },
        C = { npc = 'shell', talk = {
          { when = { no = 'harbor.serve' }, start = 'harbor.serve', say = {
            'Ahoy, sailor! Did I mention that I am harbour master here as well? I am. And while I was away ferrying in the bog, nobody was *serving*.',
            'A harbour does not run itself. Somebody has to stand at a berth and hand out what the boats come for. Today that is you. I will show you the ropes.',
          } },
          { when = { no = 'harbor.links' }, say = 'Served like an old hand! Next, the notice board on the north wall, the `?`. Half an address is no address, and those links have all lost their front half.' },
          { when = { no = 'harbor.books' }, say = 'One thing left: the books, on the desk by the south wall. They still say the *Firefly* is waiting outside. She is right here! We sailed in on her.' },
          { say = 'Shipshape! East of here is Lamp Point. The Keeper there runs a whole lighthouse and never gets wet feet. Ask how it is done.' },
        } },
        N = { spot = 'harbor.links', when = 'harbor.serve', who = 'shell', say = {
          'The notice board! Somebody pinned up three links and forgot the front of every one. Not me. Probably.',
          'A whole link, such as `http://localhost:8123/tide.txt`, is called a *URL*. It says *how* to ask (`http://`), *where* (`localhost`), at which *port* (`8123`) and *what* for (`/tide.txt`).',
        } },
        Y = { spot = 'harbor.books', when = 'harbor.links', who = 'shell', say = 'The harbour books: one list of the boats waiting outside, one of the boats in harbour. Kept in ink, by a captain who is never in.' },
        ['$'] = { chest = { xp = 5 }, say = 'A biscuit tin, washed off the *Sea Biscuit*. Inside: one biscuit, harder than the tin.' },
        ['|'] = { gate = 'harbor.books', say = 'The east door stays bolted until the harbour is in order: boats served, notices mended, books straight. The Captain, the `C`, knows what is left.' },
        ['>'] = { exit = 'harbor.point' },
      },
    },
    {
      id = 'harbor.point', name = 'Lamp Point',
      tip = 'The `K` is worth more than one visit. `H` and `L` reach the rafts, `M` comes back.',
      map = {
        '~~~~~~~~~~~=*=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~^^^',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~c=======*=F~~~~~~~o~~~^^^',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~!~~~~~~~~~~~~~~~~~t~~~^^^',
        '~~~~~~~~.........................K...S..........~~~~^^^~~^^^',
        '~.................................................~~~~~~~^^^',
        '<@................................................=======|=>',
        '~.................................................~~~~~~~^^^',
        '~~~~~~~~...........J............................~~~~~~~~~^^^',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~^^^',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~^^^',
        '~~~~~~~~~~~~~~~~~~~~~~~~=*=~~~~~~~~~~~~~~~~~=$=~~~~~~~~~~^^^',
      },
      intro = {
        say = {
          '*Lamp Point*: the last sand before the open sea. See the little tower on the rocks out there? That is the *Lighthouse*. Another computer entirely, and tonight its lamp is dark.',
          'The Keeper, the `K`, looks after it. And has never once rowed out there. Ask how.',
        },
      },
      things = {
        ['<'] = { exit = 'harbor.office', g = '←' },
        c = { g = '╔', hl = 'VimsyPlank' },
        o = { g = '●', kind = 'wall', hl = 'VimsyGold', when = 'lighthouse' },
        t = { kind = 'wall', hl = 'VimsyStone' },
        F = { exit = 'lighthouse.shore', when = 'lighthouse', g = '→' },
        K = { npc = 'keeper', talk = {
          { when = { no = 'harbor.ssh' }, start = 'harbor.ssh', say = {
            'Evening. You are looking at my boots. Dry, yes. Thirty years I have kept that lighthouse, and I have never once rowed out to the rock.',
            'I work it from here, with `ssh`: the *secure shell*. I type on this sand, and my commands run out there, on the far computer. Let us see if you follow.',
          } },
          { when = { no = 'harbor.manual' }, start = 'harbor.manual', say = {
            'They say I know every key there is. Rubbish. Nobody does. Not me, not the Captain, not even the people who made them.',
            'What I know is *where to look*. That is the whole secret, and it is one word long.',
          } },
          { when = { no = 'harbor.journey' }, say = 'My logbook lies open on the south sand, the `?`. A gust got at the page where I wrote down how a web page reaches you. Put it back in order, would you?' },
          { when = 'lighthouse', say = 'Look at that, {{name}}: the lamp is *lit*! Somebody out there is answering. The ferry sails from the end of my jetty, whenever you like.' },
          { say = 'The lamp stays dark until a far computer answers. Bold sailors light one of their own, and Vimsy\'s page tells them how. The night it shines, the ferry will be waiting at the end of my jetty. Until then: the Breakwater is east.' },
        } },
        S = { sign = 'FERRY to the Lighthouse. Sails from the end of this jetty when the lamp is lit. No lamp, no ferry. No exceptions. No, not even for you.' },
        J = { spot = 'harbor.journey', when = 'harbor.manual', say = 'The Keeper\'s logbook, open at a page headed *How a web page reaches you*. The wind has had the lines all over the place.' },
        ['$'] = { chest = { gems = { 'harbor.hosts' } }, say = 'A bottle, with a note inside: "Every computer keeps a tiny name book of its own, in a file called `/etc/hosts`. Its first entry: `127.0.0.1 localhost`."' },
        ['|'] = { gate = 'harbor.journey', say = 'The planks to the Breakwater are roped off. A note on the rope: "Back soon. See the Keeper, the `K`. Then mind the logbook."' },
        ['>'] = { exit = 'harbor.end' },
      },
    },
    {
      id = 'harbor.end', name = 'The Breakwater',
      tip = 'Ping the dolphin wants an answer. Bit, the `B`, knows what kind.',
      map = {
        '~~~~~=*=~~~^^^^^^^^U^^^^^^^^~~~~~~~~~~~~~~~~=*=~~~~~~~~~~~~~',
        '~~~~~~~~~~~^^^^^^^^.^^^^^^^^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~^^^^^^^^|^^^^^^^^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~^^^^^^^^.^^^^^^^^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~________B________________________________________~~~~~~~~~~',
        '<@________________________________________________~~~~~~~~~~',
        '~__________________________________________p______~~~~~~~~~~',
        '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^]^^^^^^^^^^^^^^^^',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~!~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~Y~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~~~=$=~~~~~~~~~~~=*=~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
      },
      intro = {
        say = {
          'The *Breakwater*: the harbour\'s front door. Hear that clicking, out past the jetty? That is *Ping*, the harbour dolphin. Ping calls, and the harbour is meant to call back.',
          'All night Ping has called, and all night the answer has been the wrong one. Come and see me first, {{name}}. There is a thing about answers you should know.',
        },
      },
      things = {
        ['<'] = { exit = 'harbor.point', g = '←' },
        U = { exit = 'yard.slip', g = '↑' },
        B = { npc = 'bit', talk = {
          { when = { no = 'harbor.codes' }, start = 'harbor.codes', say = {
            'Every answer on the network starts with a number, {{name}}. Before the page, before anything else: three digits that say how it went.',
            'A dolphin can tell them apart by ear. You get to do it in Python.',
          } },
          { when = { no = 'harbor.pong' }, say = 'Now you can read an answer. Ping is at the end of the jetty, south-east of here: the `û`. Open the harbour, and hear what Ping has been hearing.' },
          { say = 'A harbour that answers! Next stop: *up*. The cliff path north of here climbs to the *Boatyard*, where the harbour\'s boats are built. There is a heron up there who has been waiting for somebody with a journal.' },
        } },
        [']'] = { gate = 'harbor.codes', say = 'A rope across the jetty, with a tag: "Dolphin at work. Know your answers first." Bit, the `B`, can help with that.' },
        Y = { spot = 'harbor.pong', g = 'û', who = 'ping', say = 'Eee-click! *pong?* ...Eee-click! *pong?* ...click.' },
        p = { trigger = { say = {
          'PONG! You have no idea how long I have waited to hear that. All night I asked, and all night the harbour said `404`. I was starting to take it personally.',
          'I am coming with you. Wherever we go, I shall ask "are you there?" And if anything is out there, we will hear a *pong*.',
        } }, who = 'ping', when = 'harbor.pong' },
        ['$'] = { chest = { xp = 5 }, say = 'A crate washed up from a film set. Stencilled on the lid: "PROP ADDRESS `192.168.300.1`. NOT REAL. DO NOT SAIL TO."' },
        ['|'] = { gate = 'harbor.pong', say = 'The cliff path up to the Boatyard, roped off. On the rope: "Harbour business first. There is a dolphin waiting on you."' },
      },
    },
  },
  challenges = {
    {
      id = 'harbor.address', type = 'quiz', name = 'Where Is Here?', who = 'bit', gems = { 'harbor.ip', 'harbor.localhost', 'harbor.dns' },
      qs = {
        {
          ask = 'An address is four numbers with dots between them, and each number is one byte: 0 to 255. One of these plates is a fake. Which?',
          options = { '10.0.0.7', '192.168.1.20', '172.16.300.4', '127.0.0.1' }, answer = 3,
          why = 'A byte stops at 255, so `300` cannot be part of an address. The other three are as real as they come.',
        },
        {
          ask = 'You type `localhost` into a program. Which computer have you just named?',
          options = { 'The one you are sitting at', 'The nearest one in the room', 'A computer called Local, somewhere in Wales', 'Whichever answers first' }, answer = 1,
          why = '`localhost` is `127.0.0.1`: every computer\'s name for itself. What you send there never leaves your machine.',
        },
        {
          ask = 'Nobody remembers `203.0.113.9`. So we type names, like `wikipedia.org`, and *DNS* looks up the number for us. What is DNS most like?',
          options = { 'A lock: it keeps strangers out', 'A phone book: a name in, a number out', 'A map of the sea floor', 'A faster kind of cable' }, answer = 2,
          why = 'DNS is the phone book of the network: you give it a name, it gives you the address. Boats sail to numbers, never to names.',
        },
      },
    },
    {
      id = 'harbor.berths', type = 'trial', name = 'Berth Numbers', keys = { 'h', 'j', 'k', 'l', '/' }, need = 'all',
      gems = { 'harbor.port' },
      brief = {
        'Every berth has a number, and a berth on a computer is called a *port*. Web pages land at port `80`, sealed ones at `443`, and something called `ssh` ties up at `22`. You will meet it.',
        'The high numbers are free for anyone: yours is `8123`. Sail by number! `/22` and Enter lands you at that berth, and one `h` picks up its `◆`. Take all three, then the `★` at 8123.',
      },
      hints = {
        'Type `/22` and press Enter: you land on the first `2`. The `◆` is one step to the left: `h`.',
        'Then `/80` and `/443`, the same way. A search looks all round the harbour, so the order is up to you.',
        'All of it: `/22` Enter `h`, `/80` Enter `h`, `/443` Enter `h`, `/8123` Enter `h`.',
      },
      map = {
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~~~~~~~~~*443~~~~~~',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~*22~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~.@.~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~*80~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
        '~~~~~~~~~~~~~~~~~~~&8123~~~~~~',
        '~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~',
      },
    },
    {
      id = 'harbor.plates', type = 'code', name = 'Plate Check', who = 'bit', gems = { 'harbor.split' },
      brief = 'Every boat shows an address plate at the gate, and some are fakes.\n\n`split` can cut a text at every dot:\n\n  "a.b.c".split(".")\n  # ["a", "b", "c"]\n\nA true plate has 4 parts, and no part is over 255.\n\nFinish `valid`, so that it answers `True` or `False`.',
      start = {
        'def valid(ip):',
        '    parts = ip.split(".")',
        '    # 1. not 4 parts? False',
        '    # 2. a part over 255? False',
        '    return True',
      },
      solution = {
        'def valid(ip):',
        '    parts = ip.split(".")',
        '    if len(parts) != 4:',
        '        return False',
        '    for p in parts:',
        '        if int(p) > 255:',
        '            return False',
        '    return True',
      },
      check = {
        { kind = 'call', fn = 'valid', cases = {
          { '"10.0.0.7"', 'True' }, { '"172.16.300.4"', 'False' }, { '"10.0.7"', 'False' },
          { '"255.255.255.255"', 'True' }, { '"1.2.3.4.5"', 'False' }, { '"127.0.0.1"', 'True' },
        } },
      },
      hints = {
        'Step 1: `if len(parts) != 4:` and under it, indented, `return False`. A `return` ends the function on the spot.',
        'Step 2 looks at every part: `for p in parts:`. A part is still text, so make it a number before you compare: `int(p) > 255`.',
        'The middle, line by line: `if len(parts) != 4:` `return False`, then `for p in parts:` `if int(p) > 255:` `return False`. Keep `return True` last.',
      },
    },
    {
      id = 'harbor.serve', type = 'shell', name = 'Open the Harbour', who = 'shell', needs = { 'python3', 'curl' },
      gems = { 'harbor.server', 'harbor.curl' },
      brief = 'A *server* waits at a port and hands out what it is asked for. Whoever asks is a *client*. `curl` is a client: it fetches a page and prints it.\nIn the long command, `8123` is the port, `--bind 127.0.0.1` keeps your harbour private to this computer, and `&` runs it in the background. It is open once it says `Serving`, and chats as it works: just keep typing.',
      files = shelf(),
      goals = {
        { say = 'See what this harbour has to hand out: `ls`', ran = '^ls' },
        { say = 'Start serving: `' .. SERVE .. '`', ran = SERVED },
        { say = 'Now be a client: `curl localhost:8123/tide.txt`', ran = '^curl .*localhost:8123/tide%.txt' },
        { say = 'Same harbour, by its number: `curl 127.0.0.1:8123/tide.txt`', ran = '^curl .*127%.0%.0%.1:8123/tide%.txt' },
        { say = 'Close up for now. The server is job 1: `kill %1`', ran = '^kill%s+%%1' },
      },
      hints = {
        'Type the long command exactly, with the & at the very end. Without it the server sits in front of you: Ctrl-c stops it, then try again.',
        'No prompt? It is hiding under the server\'s chatter: press Enter. Each line the server prints is one visit: who asked, what for, and a 200 for "here you are".',
        EARLY,
        '"Address already in use" means a server of yours is running already, and one is enough.  jobs  shows it,  kill %1  stops it.',
      },
      solve = { 'ls', SERVE, PATIENT .. 'localhost:8123/tide.txt', 'curl -s 127.0.0.1:8123/tide.txt', 'kill %1' },
    },
    {
      id = 'harbor.links', type = 'edit', name = 'Half a Link', gems = { 'harbor.url', 'harbor.blockinsert' },
      brief = 'Put `http://` back in front of all three, in one go. A block can *insert* too: `Ctrl-v` and `jj` paint the first column. Then `I`, and type `http://`. It shows on one line only, until you press `Esc`.',
      start = { 'localhost:8123/tide.txt', 'localhost:8123/boats.txt', 'localhost:8123/pong.txt' },
      goal = { 'http://localhost:8123/tide.txt', 'http://localhost:8123/boats.txt', 'http://localhost:8123/pong.txt' },
      must = { '<C-v>', 'I' }, solve = '<C-v>jjIhttp://<Esc>',
      hints = {
        'Start on the `l` of the top line. Hold `Ctrl`, tap `v`, then `jj`: a block one column wide and three lines tall.',
        'Now a capital `I`, and type `http://`. Only the top line shows it. Press `Esc`, and the other two catch up.',
        'All of it: `Ctrl-v jj I http:// Esc`.',
      },
    },
    {
      id = 'harbor.books', type = 'shell', name = 'The Harbour Books', who = 'shell', teach = { ':e' }, gems = { 'harbor.e' },
      brief = 'The *Firefly* is in, but the books still have her waiting outside. Vim can hop between files without closing: `:e name` *edits* another file. And a line cut with `dd` stays in your pocket until you `p` it.',
      files = {
        ['waiting.txt'] = 'WAITING OUTSIDE\nPier Pressure\nFirefly\nSeas the Day\n',
        ['berths.txt'] = 'IN HARBOUR\nUnsinkable II\nSea Biscuit\nKnot Found\n',
      },
      goals = {
        { say = 'In `vim waiting.txt`: `dd` the Firefly line, then `:w`', file = 'waiting.txt', is = 'WAITING OUTSIDE\nPier Pressure\nSeas the Day' },
        { say = 'Stay in Vim! `:e berths.txt`, then `G`, `p` and `:w`', file = 'berths.txt', contains = 'Firefly' },
        { say = 'Both files saved. Leave Vim: `:q`', ran = '^n?vim?%s+waiting' },
        { say = 'Admire your work: `cat berths.txt`', ran = '^cat%s+berths' },
      },
      hints = {
        'vim waiting.txt  opens the list. Put the cursor on the Firefly line:  j  twice, or  /Fire  and Enter. Then  dd  and  :w',
        'Still inside Vim, type  :e berths.txt  and Enter: the other file opens.  G  jumps to its last line,  p  puts your line under it,  :w  saves.',
        'Vim will not  :q ? Then a file still has changes that were not saved. Press Enter and Vim shows you which one:  :w  saves it, then  :q  again.',
      },
      solve = { { 'vim waiting.txt', keys = '/Firefly\rdd:w\r:e berths.txt\rGp:w\r:q\r', wait = 800 }, 'cat berths.txt' },
    },
    {
      id = 'harbor.ssh', type = 'quiz', name = 'Dry Boots', who = 'keeper', gems = { 'harbor.ssh', 'harbor.keys' },
      qs = {
        {
          ask = 'The Keeper sits on the sand, connected to the Lighthouse by `ssh`, and types `ls`. Whose files show up?',
          options = { 'The files on the sand computer', 'The files on the far-away Lighthouse', 'Both lists, mixed together', 'Nobody\'s: `ls` only works at home' }, answer = 2,
          why = 'With `ssh` you sit here, but your shell runs *there*. Every command you type happens on the far computer.',
        },
        {
          ask = 'No password crosses the sea. The Keeper has two *keys*, made as a pair: a *public* one, copied to the Lighthouse, and a *private* one that never leaves the Keeper\'s pocket. Which may be shown to anybody?',
          options = { 'The public key', 'The private key', 'Both: they are only numbers', 'Neither, ever' }, answer = 1,
          why = 'The public key is a padlock: hand out as many as you like. Only the private key opens what they lock. That is how the Lighthouse knows it is really you.',
        },
        {
          ask = 'A friendly stranger on the quay: "Send me your private key, and I will fix your lamp for free!" What do you do?',
          options = { 'Send it: the lamp does need fixing', 'Send only half of it, to be safe', 'Never send it. Not to anyone' }, answer = 3,
          why = 'Whoever holds your private key *is* you, as far as any computer can tell. It stays in your pocket. Always.',
        },
      },
    },
    {
      id = 'harbor.manual', type = 'shell', name = 'Where to Look', who = 'keeper', teach = { ':help' }, gems = { 'harbor.help' },
      brief = 'Nobody knows every key. Vim carries its whole manual inside: `:help` and the thing you wonder about, as in `:help dd`. The manual opens in a window of its own. `:q` closes it, and a second `:q` leaves Vim.',
      files = {
        ['lamp.txt'] = 'Keeper of the lamp: trim the wick at dusk.\n',
      },
      goals = {
        { say = 'Run `vim`. Ask it `:help holy-grail`, read, then `:q` twice', ran = '^n?vim?%s*$' },
        { say = 'What did the manual call you? `answer` and the name', answer = 'arthur' },
        { say = '`vim lamp.txt`: `:help ga`, `:q`, then try `ga` on the `K`. `:q`', ran = '^n?vim?%s+lamp' },
        { say = '`answer` the first number that `ga` showed for the `K`', answer = '75' },
      },
      hints = {
        'Inside Vim type  :help holy-grail  and Enter. The top line of the manual greets you by a name. It is not your name, but answer it anyway.',
        'The manual is long:  Ctrl-d  and  Ctrl-u  ride down and up in it, as in any text.  :q  closes the manual,  :q  once more leaves Vim.',
        ':help ga  says what  ga  does: it shows the number behind the letter under the cursor. On the K of lamp.txt, the first number is the one to answer.',
      },
      solve = {
        { 'vim', keys = ':help holy-grail\r:q\r:q\r', wait = 800 }, 'answer arthur',
        { 'vim lamp.txt', keys = ':help ga\r:q\rga:q\r', wait = 800 }, 'answer 75',
      },
    },
    {
      id = 'harbor.journey', type = 'edit', name = 'The Logbook Page', gems = { 'harbor.http', 'harbor.visit' },
      brief = 'The Keeper\'s logbook: *how a web page reaches you*, with the lines blown out of order. The true order: you type a name. *DNS* turns it into numbers. Your boat knocks at a port. It asks with `GET`: that way of asking is called *HTTP*. Then the answer comes back, a number first: `200` means "here you are".\n`dd` lifts a line, and `p` puts it down below the cursor.',
      start = {
        'your boat knocks at port 443',
        'you type wikipedia.org',
        'DNS turns the name into numbers',
        'the answer: 200 OK, and the page',
        'it asks: GET /wiki/Dolphin',
      },
      goal = {
        'you type wikipedia.org',
        'DNS turns the name into numbers',
        'your boat knocks at port 443',
        'it asks: GET /wiki/Dolphin',
        'the answer: 200 OK, and the page',
      },
      solve = 'ddjpjddp',
      hints = {
        'The top line belongs third. `dd` lifts it, `j` steps down one line, and `p` puts it under that one.',
        'Now only the last two lines are the wrong way round. Go to the upper one of them: `dd`, then `p`.',
        'All of it: `dd j p`, then `j dd p`.',
      },
    },
    {
      id = 'harbor.codes', type = 'code', name = 'The First Digit', who = 'bit', gems = { 'harbor.status' },
      brief = 'Every answer starts with a *status code*: three digits. The first digit is the news:\n\n  2..  here you are\n  3..  it has moved\n  4..  you slipped\n  5..  I slipped\n\n`404` is the famous one: you asked for a thing that is not there.\n\nFinish `news`. The first digit of a code is `code // 100`.',
      start = {
        'def news(code):',
        '    first = code // 100',
        '    if first == 2:',
        '        return "here you are"',
        '    # 3: "it has moved"',
        '    # 4: "you slipped"',
        '    # 5: "I slipped"',
      },
      solution = {
        'def news(code):',
        '    first = code // 100',
        '    if first == 2:',
        '        return "here you are"',
        '    elif first == 3:',
        '        return "it has moved"',
        '    elif first == 4:',
        '        return "you slipped"',
        '    return "I slipped"',
      },
      check = {
        { kind = 'call', fn = 'news', cases = {
          { '200', '"here you are"' }, { '301', '"it has moved"' }, { '404', '"you slipped"' },
          { '500', '"I slipped"' }, { '403', '"you slipped"' }, { '503', '"I slipped"' },
        } },
      },
      hints = {
        'Carry on where the `if` stops: `elif first == 3:` and under it, indented, `return "it has moved"`.',
        'The same again for 4, with `"you slipped"`. Mind the spelling: the checker reads every letter.',
        'Whatever is left must be a 5: `else:` with `return "I slipped"` under it. Or a plain `return "I slipped"` as the last line.',
      },
    },
    {
      id = 'harbor.pong', type = 'shell', name = 'Answer the Dolphin', who = 'bit', reward = { pet = 'ping' }, needs = { 'python3', 'curl' },
      gems = { 'harbor.404' },
      brief = 'All night Ping has asked this harbour for `pong.txt`, and all night the answer has been the wrong one. Open the harbour, ask what Ping asks, and read what comes back. Then put it right.',
      files = shelf(),
      goals = {
        { say = 'Open the harbour: `' .. SERVE .. '`', ran = SERVED },
        { say = 'Ask what Ping asks: `curl localhost:8123/pong.txt`', ran = '^curl .*localhost:8123/pong%.txt' },
        { say = 'Find the *Error code* in that answer: `answer` and the number', answer = '404' },
        { say = 'Not found! So what IS in this harbour? `ls`', ran = '^ls' },
        { say = 'Give the harbour its answer: `echo pong > pong.txt`', ran = '^echo%s+["\']?pong["\']?%s*>%s*pong%.txt' },
        { say = 'Ask again: press `Up` until your `curl` comes back, then Enter', ran = '^curl .*localhost:8123/pong%.txt' },
        { say = 'pong! And a `200` in the log. Close up: `kill %1`', ran = '^kill%s+%%1' },
      },
      hints = {
        'The harbour opens as before:  python3 -m http.server 8123 --bind 127.0.0.1 &   Then press Enter for a fresh prompt.',
        'curl localhost:8123/pong.txt  prints a small page of complaints. One line reads "Error code:" and a number. That number is the answer.',
        EARLY,
        '4.. means the asker slipped: there is no pong.txt here.  echo pong > pong.txt  makes one. A server hands out whatever is in its folder, the moment it is there.',
      },
      solve = { SERVE, PATIENT .. 'localhost:8123/pong.txt', 'answer 404', 'ls', 'echo pong > pong.txt', 'curl -s localhost:8123/pong.txt', 'kill %1' },
    },
  },
  gems = {
    { id = 'harbor.ip', cat = 'net', t = 'IP address', q = 'What is an IP address?', a = 'The address of a computer on a network: four numbers from 0 to 255 with dots between them, such as 192.168.1.20.' },
    { id = 'harbor.localhost', cat = 'net', t = 'localhost', q = 'Which computer do `localhost` and `127.0.0.1` name?', a = 'The very computer you are using. What is sent there never leaves the machine.' },
    { id = 'harbor.dns', cat = 'net', t = 'DNS', q = 'What does DNS do?', a = 'It is the phone book of the internet: it turns a name such as wikipedia.org into the IP address of a computer.' },
    { id = 'harbor.port', cat = 'net', t = 'Ports', q = 'What is a port?', a = 'A numbered door on a computer, so that many programs can listen at one address. Web pages use 80, secure web pages 443, ssh 22.' },
    { id = 'harbor.portrange', cat = 'net', t = 'How many ports', q = 'What is the highest port number, and why?', a = '65535. A port number is kept in two bytes, and 16 bits count from 0 to 65535.' },
    { id = 'harbor.split', cat = 'python', t = 'split at a sign', q = 'In Python, what does `"a.b.c".split(".")` give?', a = 'The list `["a", "b", "c"]`: the text cut at every dot. With empty brackets, `split()` cuts at the spaces.' },
    { id = 'harbor.server', cat = 'net', t = 'Client and server', q = 'What is a server, and what is a client?', a = 'A server is a program that waits at a port and hands out what it is asked for. A client is whoever asks: a browser, or `curl`.' },
    { id = 'harbor.curl', cat = 'terminal', t = 'curl', q = 'In a terminal, what does `curl` with an address do?', a = 'It asks the server at that address for a page and prints what comes back: `curl localhost:8123/tide.txt`.' },
    { id = 'harbor.url', cat = 'net', t = 'A URL', q = 'What are the parts of `http://localhost:8123/tide.txt`?', a = 'How to ask (`http://`), which computer (`localhost`), which port (`:8123`) and what for (`/tide.txt`). Together they make a URL.' },
    { id = 'harbor.blockinsert', cat = 'vim', t = 'Block insert', q = 'In Vim, how do you type the same text in front of several lines at once?', a = 'Select a column with `Ctrl-v` and `j`, press capital `I`, type the text, then `Esc`: it lands on every line of the block.' },
    { id = 'harbor.e', cat = 'vim', t = ':e', q = 'In Vim, how do you open another file without leaving?', a = '`:e name` edits that file. What you cut or copied comes along, so `p` can paste it there.' },
    { id = 'harbor.ssh', cat = 'net', t = 'ssh', q = 'What is `ssh`?', a = 'The secure shell: a way to open a terminal on a far-away computer. You type here, and the commands run there.' },
    { id = 'harbor.keys', cat = 'net', t = 'Public and private keys', q = '`ssh` uses a pair of keys. Which one may you share?', a = 'The public key: it works like a padlock, and anyone may have one. The private key opens what it locks, and never leaves your computer.' },
    { id = 'harbor.help', cat = 'vim', t = ':help', q = 'In Vim, how do you look something up in the built-in manual?', a = '`:help` and the thing, such as `:help dd`. `:q` closes the manual again.' },
    { id = 'harbor.http', cat = 'net', t = 'HTTP', q = 'What is HTTP?', a = 'The language of the web: a client asks, for example `GET /tide.txt`, and the server answers with a status code and the page.' },
    { id = 'harbor.visit', cat = 'net', t = 'Visiting a web page', q = 'What happens when you visit a web page?', a = 'DNS turns the name into an address. Your computer knocks at a port there (443 or 80), asks for the page with `GET`, and the answer comes back.' },
    { id = 'harbor.status', cat = 'net', t = 'Status codes', q = 'What does the first digit of an HTTP status code tell you?', a = '2 means "here you are", 3 "it has moved", 4 "you made a mistake" and 5 "the server made a mistake".' },
    { id = 'harbor.404', cat = 'net', t = '404', q = 'What does the status code `404` mean?', a = 'Not found: the server is there and listening, but it has nothing by the name you asked for.' },
    { id = 'harbor.hosts', cat = 'net', t = '/etc/hosts', q = 'Which file is a computer\'s own small name book?', a = '`/etc/hosts`. Its first entry is nearly always `127.0.0.1 localhost`.' },
  },
}
