-- The Living Reef: small rules that make living things. Random walks, cellular automata, the Game of Life,
-- the Mandelbrot set and a Markov chain, each drawn in plain text.

-- The mission's program: the player's two functions, with a tank around them.
local LIFE = [[
import sys

H, W = 8, 14

def near(grid, r, c):
    n = 0
    for y in (r - 1, r, r + 1):
        for x in (c - 1, c, c + 1):
            if grid[y % H][x % W] == "#":
                n += 1
    if grid[r][c] == "#":
        n -= 1
    return n

def rule(cell, n):
    if n == 3:
        return "#"
    if n == 2:
        return cell
    return "."

def step(grid):
    new = []
    for r in range(H):
        row = ""
        for c in range(W):
            row += rule(grid[r][c], near(grid, r, c))
        new.append(row)
    return new

# Five pictures side by side, the oldest on the left.
def show(grids, t):
    heads = ["%d: %d alive" % (t + i, "".join(g).count("#")) for i, g in enumerate(grids)]
    print(" ".join(h.ljust(W) for h in heads).rstrip())
    for r in range(H):
        print(" ".join(g[r] for g in grids))

if len(sys.argv) < 2:
    sys.exit("usage: python3 life.py FILE STEPS")
steps = int(sys.argv[2]) if len(sys.argv) > 2 else 0

# The creature goes near the middle of an empty tank.
art = open(sys.argv[1]).read().split("\n")
tank = [["."] * W for r in range(H)]
for r, line in enumerate(art[:H]):
    for c, ch in enumerate(line[:W]):
        if ch == "#":
            tank[(r + 2) % H][(c + 5) % W] = "#"
grid = ["".join(row) for row in tank]

grids = [grid]
for t in range(steps):
    grids.append(step(grids[-1]))
for t in range(0, steps + 1, 5):
    show(grids[t:t + 5], t)
]]

local function station(count)
  return {
    ('*THE LIVING REEF.* Field station of Dr Fathom. Species counted today: %d.'):format(count),
    '(Under it, in pencil.) Five small lights in the deep water last night. They crawled. Gone before I found a pen.',
  }
end

-- Coral that grows once a challenge is done.
local function coral(id, g, hl) return { when = id, g = g, hl = hl } end

return {
  id = 'life', n = 1, name = 'The Living Reef', start = 'life.shore',
  needs = { 'peaks.total', 'Opens in the Algorithm Peaks' },
  after = 'The reef is alive, and it is your doing.',
  goals = {
    { 'life.seed', 'Meet Dr Fathom, the F' },
    { 'life.crab', 'Through the gate: wake the crab at the ?' },
    { 'life.shell', 'The next ?: a shell that paints itself' },
    { 'seen:life.shelf', 'East along the sand → to the Grid Shelf' },
    { 'life.grid', 'Learn to find a cell: the first ?' },
    { 'life.near', 'Count neighbours at the next ?' },
    { 'life.rule', 'One rule for all of life: the ? past the gate' },
    { 'life.glider', 'Down the gap, then draw a creature: the ?' },
    { 'seen:life.lab', 'West, then down ↓ to the Tank Room' },
    { 'life.tank', 'Fill the tank at the first ?' },
    { 'life.deep', 'Look out of the deep window: the ?' },
    { 'seen:life.parlour', 'East → to whoever is doing all that talking' },
    { 'life.learn', 'Teach the parrotfish to listen: the ?' },
    { 'life.next', 'Three questions from Markov, the M' },
    { 'life.babble', 'Let Markov speak: the last ? in here' },
    { 'seen:life.end', 'East → to the Great Aquarium' },
    { 'life.boss', 'The empty aquarium: the ?' },
    { 'life.home', 'Something is at the glass. Go and see' },
  },
  cast = {
    life_fathom = { name = 'Dr Fathom', glyph = 'F', hl = 'VimsyPurple', art = { [[  .---.  ]], [[ ( o o ) ]], [[ /)) ((\ ]], [[(/ | | \)]] } },
    life_markov = { name = 'Markov the parrotfish', glyph = 'M', hl = 'VimsyGood', art = { [[   __/|_ ]], [[|\/  o  \]], [[|/\__=__<]], [[    \|   ]] } },
    life_ray = { name = 'Somebody shy', glyph = '∴', hl = 'VimsyCyan', art = { [[    #    ]], [[      #  ]], [[  # # #  ]] } },
  },
  rooms = {
    {
      id = 'life.shore', name = 'The Field Station', who = 'life_fathom',
      tip = 'Walk into the `F` to talk to Dr Fathom. Every `?` is something to bring to life.',
      map = {
        '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^',
        '^%%,,,,%%%%%,,%^~~~~~~~~~~~~~~~^~~~~~~~~~~~~~~^~~~~~~~~~~~~^',
        '^%,,,,,,,,,,,,,^~~~~~~~~g~~~~~~^~~~C~~~~C~~~~~^~~C~~~~~~~C~^',
        '^,,,S,,,,,,,*,,^~~~~~~~~~~~~~~~^~~~~~~~~~~~~~~^~~~~~D~~~~~~^',
        '^,,,,,,,,,F,,,,^....2..........^......3.......^...D........^',
        '<@,,,,,,,,,,,,,|...............[..............]............>',
        '^,,,,,,,,,,,,,,^............*..^....T.........^.......D....^',
        '^%,,,,,,,,,,,%%^...............^...........*..^..D.........^',
        '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^',
      },
      intro = { say = {
        'A visitor! With two hands! I have eight arms and not one of them can touch-type. *Dr Fathom*, marine biology. Mind the clipboards.',
        'The great storm swept this reef bare, {{name}}. Not a crab left. Everybody says it needs a hundred years. I say it needs *a few good rules*.',
      } },
      things = {
        ['<'] = { exit = 'back', g = '←' },
        ['>'] = { exit = 'life.shelf' },
        S = { when = 'life.shell', sign = station(2), off = { when = 'life.crab', sign = station(1), off = { sign = station(0) } } },
        F = { npc = 'life_fathom', talk = {
          { when = { no = 'life.seed' }, start = 'life.seed', say = {
            'Here is my secret. Nobody ever designed a reef. Each creature follows a tiny rule, over and over, and the *whole* turns out beautiful.',
            'So we shall write the tiny rules. But living things are never quite the same twice, so first we need *chance*. And a computer has none! It has to fake it.',
          } },
          { when = { no = 'life.crab' }, say = 'Chance, bottled! Take it through the gate. There is a crab-shaped hole in this reef.' },
          { when = { no = 'life.shell' }, say = 'It wanders! It dithers! It is *exactly* a crab! Now the shell, one gate further.' },
          { say = 'A crab and a shell. Species counted today: 2. I had to sit down for a moment. On all eight.' },
        } },
        ['|'] = { gate = 'life.seed', say = 'Dr Fathom would like a word first: the `F`.' },
        g = { when = { no = 'life.shell' }, g = '∴', hl = 'VimsyCyan' },
        ['2'] = { spot = 'life.crab', who = 'life_fathom', say = 'Prints in the sand, going nowhere in particular. A crab does not plan. It takes a step, forgets it, and takes another.' },
        ['['] = { gate = 'life.crab', say = 'The sand is too smooth. A crab should have walked here: the `?`.' },
        ['3'] = { spot = 'life.shell', who = 'life_fathom', say = 'Look at this shell: blank! The snail builds it one thin row at a time, at the edge. Each new row only ever sees the row before.' },
        T = { sign = {
          '*CONUS TEXTILE*, a sea snail. Its shell is covered in triangles that look just like the ones a row of cells makes.',
          'Admire it from a distance. The snail is venomous, and it has no sense of humour.',
        } },
        C = coral('life.crab', '♣', 'VimsyPink'),
        D = coral('life.shell', '▲', 'VimsyOrange'),
        [']'] = { gate = 'life.shell', say = 'The way on opens when the shell has its pattern: the `?`.' },
      },
    },
    {
      id = 'life.shelf', name = 'The Grid Shelf', who = 'life_fathom',
      tip = 'East along the top, down through the gap, and back west.',
      map = {
        '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^',
        '^~~~~~~~~~~~~~~^~~~~~~~~~~~~~~~~~^~~~~~~~~~~~~~~^',
        '^,,,,S,,1,,,,,,^......2..........^,,,3,,,,,,,,*,^',
        '<,,,,,,,,,,,F,,|.................[,,,,,,,,,,,,,,^',
        '^,,,,,,,,,,,,,,^....*............^,,,,,,,,,,,,,,^',
        '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^{^^^^^^^',
        '^~~~~~~~^~~~C~~~~~C~~~~g~~~~~~~~~C~~~~~...~~~~~~^',
        '^..*....^.........4..........................,,,^',
        '^.......].....................................,,^',
        '^^^^V^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^',
      },
      intro = { say = {
        'The Grid Shelf! Look down. The sea bed here is all little squares, in rows and columns. A crab is one creature. A shell is one row. But *this* is room for a whole world.',
        'Wait. Down there, between the rocks. Did you see five lights? They come when it is quiet. Hush. No, louder hush.',
      } },
      things = {
        ['<'] = { exit = 'life.shore', g = '←' },
        V = { exit = 'life.lab', g = '↓' },
        S = { sign = '*THE GAME OF LIFE.* Thought up by the mathematician John Conway in 1970. It has no players. You set out the cells, and then you watch.' },
        F = { npc = 'life_fathom', talk = {
          { when = { no = 'life.grid' }, say = 'Before a cell can live somewhere, we must be able to say *where*. The `?` on this shelf is good practice, and good exercise.' },
          { when = { no = 'life.near' }, say = 'Row first, then column. I have it tattooed on arm five. Now the `?` past the gate: counting neighbours.' },
          { when = { no = 'life.rule' }, say = 'Neighbours counted! The next `?` decides who lives. I shall look away.' },
          { when = { no = 'life.glider' }, say = 'Three lines of rule, and there is a universe. Down through the gap: it wants something to live in it.' },
          { say = 'Five cells. You drew it from my pencil sketch, and the lights in the deep went *bright*. Go down, go down! The Tank Room.' },
        } },
        ['1'] = { spot = 'life.grid' },
        ['|'] = { gate = 'life.grid', say = 'You will need to find your way round a grid: the `?` on this shelf.' },
        ['2'] = { spot = 'life.near', who = 'life_fathom', say = 'In a grid, every cell has eight neighbours: beside it, above, below and at the corners. A cell knows nothing else. Not the time, not the plan.' },
        ['['] = { gate = 'life.near', say = 'Count the neighbours first: the `?`.' },
        ['3'] = { spot = 'life.rule', who = 'life_fathom', say = 'Too few friends and a cell fades. Too many and it is crowded out. Three around an empty square, and somebody new is born. That is the whole rule.' },
        ['{'] = { gate = 'life.rule', say = 'Nothing goes down until there is a rule to live by: the `?`.' },
        ['4'] = { spot = 'life.glider', who = 'life_fathom', say = 'My sketch of the five lights! Would you copy it out neatly? My ink runs. It is a whole thing, being an octopus.' },
        g = { when = { no = 'life.glider' }, g = '∴', hl = 'VimsyCyan' },
        C = coral('life.rule', '♣', 'VimsyGood'),
        [']'] = { gate = 'life.glider', say = 'The tank is no use without a creature. Draw one at the `?`.' },
      },
    },
    {
      id = 'life.lab', name = 'The Tank Room', who = 'life_fathom',
      tip = 'The tank is the first `?`. The window is the second. The kelp in the corner is only kelp.',
      map = {
        '##################################################',
        '#    V   #  ~~~~~~~~~~~  #~~~~~~~~~~~~~~#   *    #',
        '#        #  ~~~~~~~~~~~  #~~~~~~~g~~~~~~#        #',
        '#      *    ~~~~~1~~~~~  #~~~~~~~2~~~~~~#    S   #',
        '#                        |              [        >',
        '#   F                    #              #        #',
        '#%%k     #               #   *          #        #',
        '#%%k%%%%%#################################%%%%%%%#',
        '#,,,,,,,,,,,,,,,,,,,,*,,,,,,,,,,,,,,,,,,,,,,,,$,,#',
        '##################################################',
      },
      intro = { say = {
        'The Tank Room. One tank, and in it your two functions, running for every cell at once. I typed them in myself. It took a week and all my elbows.',
      } },
      things = {
        V = { exit = 'life.shelf', g = '↑' },
        ['>'] = { exit = 'life.parlour' },
        F = { npc = 'life_fathom', talk = {
          { when = { no = 'life.tank' }, say = 'The tank is the `?` under the water. It is a real program in a real terminal, so roll up your sleeves. I have eight, it takes me ages.' },
          { when = { no = 'life.deep' }, say = 'It *swims*. Nobody told it to. There is no line in that program that says "move". Now come to the window.' },
          { say = 'Zoom in on the edge of that thing and there is more edge. For ever. I looked for an hour and missed lunch. And supper.' },
        } },
        ['1'] = { spot = 'life.tank' },
        ['|'] = { gate = 'life.tank', say = 'Try the tank first: the `?`.' },
        ['2'] = { spot = 'life.deep', who = 'life_fathom', say = 'The deep window. There is something enormous out there, {{name}}, and all it is made of is one short sum, done again and again.' },
        g = { when = { no = 'life.deep' }, g = '∴', hl = 'VimsyCyan' },
        ['['] = { gate = 'life.deep', say = 'Dr Fathom wants you to look out of the window: the `?`.' },
        k = { g = '♣', hl = 'VimsyTree' },
        ['$'] = { chest = { xp = 15 }, say = {
          'Behind the kelp, a crawl space! And in it a shell, and a scrap of paper: "Rule 30. The new cell is `#` when the left one differs from (the middle or the right)."',
          '"Almost the same rule as the triangles. But read straight down the middle, and nobody has ever found a pattern. I have looked. F."',
        } },
        S = { sign = 'Beyond this point: *MARKOV*. He will talk to you. He will talk to the wall. Please do not take it personally.' },
      },
    },
    {
      id = 'life.parlour', name = 'The Parrotfish Parlour', who = 'life_markov',
      tip = 'Markov is the `M`. The two `?` are his ears and his mouth, roughly.',
      map = {
        '%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
        '%~~~~~~~~~~~~~~~~%~~~~~~~~~~~~~~~~%~~~C~~~~~~~C~~~~%%%%',
        '%,,,,,1,,,,,,,,,,%......M.........%,,,,,,2,,,,,,*,,%%%%',
        '<,,,,,,,,,,,,,,,,|................[,,,,,,,,,,,,,,,,]..>',
        '%,,,*,,,,,,,F,,,,%..............*.%,,,,,,,,,,,,,,,,%%%%',
        '%~~~~~~~~~~~~~~~~%~~~~~~~~~~~~~~~~%~~~~~~~~~~~~~~~~%%%%',
        '%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%',
      },
      intro = { say = 'Crab! The! Sea! Crab? (A bright green fish with a beak looks at you with enormous hope.)' },
      things = {
        ['<'] = { exit = 'life.lab', g = '←' },
        ['>'] = { exit = 'life.end' },
        F = { npc = 'life_fathom', talk = {
          { when = { no = 'life.learn' }, say = 'Poor Markov. He loves words and has no idea what order they go in. But if he only *listened*, and noted which word follows which... the `?`.' },
          { when = { no = 'life.babble' }, say = 'He listens! He has a whole table of what follows what. Past the gate, he wants to show it to you: the `M`.' },
          { say = 'He said "the moon hums". I have worked here nine years and never noticed. He is quite right, you know.' },
        } },
        M = { npc = 'life_markov', talk = {
          { when = { no = 'life.next' }, start = 'life.next', say = 'The ray sees the crab! AND! (He holds up a table of words, very proudly, upside down.) Ask! Ask!' },
          { when = { no = 'life.babble' }, say = 'The crab! And the? (He points a fin at the next `?`. He seems to need a push.)' },
          { say = 'The moon loves the crab and the sea hums and the moon loves the. (He bows. It is not finished. It is never finished.)' },
        } },
        ['1'] = { spot = 'life.learn' },
        ['|'] = { gate = 'life.learn', say = 'Markov is not listening yet: the `?`.' },
        ['['] = { gate = 'life.next', say = 'Markov is in the way, asking questions. Walk into the `M`.' },
        ['2'] = { spot = 'life.babble' },
        C = coral('life.babble', '♣', 'VimsyPink'),
        [']'] = { gate = 'life.babble', say = 'Markov will not let you go until he has said something: the `?`.' },
      },
    },
    {
      id = 'life.end', name = 'The Great Aquarium', who = 'life_fathom',
      tip = 'The aquarium is the `?`.',
      map = {
        '######################################################',
        '#~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#',
        '#~~~~~~~a~~~~~~~~~~~~~b~~~~~~~~~~~~~~~a~~~~~~~~~b~~~~#',
        '#~~~~~~~~~~~~~a~~~~~~~~~~~~~~b~~~~~~~~~~~~~a~~~~~~~~~#',
        '#~~~~C~~~~~~~~~~~~~C~~~~~~~~~~~~~~~C~~~~~~~~~~~~~C~~~#',
        '#~~~~C~~C~~~~~~~~~CC~~~~~1~~~G~~~~~CC~~~~~C~~~~~CC~~~#',
        '#                                                    #',
        '<    *         F            P          B             #',
        '#                                                 *  #',
        '######################################################',
      },
      intro = { say = {
        'The Great Aquarium. The largest tank on the island, and nobody in it. I polish the glass every day, in case.',
        'You have made a crab, a shell, a glider and a fish who will not stop talking. One thing is left to do. *Fill it.*',
      } },
      things = {
        ['<'] = { exit = 'life.parlour', g = '←' },
        ['1'] = { spot = 'life.boss', who = 'life_fathom', say = 'Every creature needs its place and its little rule. And leave some room near the middle, would you? In case somebody shy is watching.' },
        F = { npc = 'life_fathom', talk = {
          { when = { no = 'life.boss' }, say = 'The tank is just a grid, you know. Rows and columns. You have been getting ready for this all day.' },
          { when = { no = 'life.home' }, say = 'Look at it. LOOK at it! And... oh. Do not turn round too fast. There is somebody at the glass.' },
          { say = 'Species counted today: I lost count, {{name}}. I *lost count*! It is the best thing I have ever written on a clipboard.' },
        } },
        B = { sign = {
          '*NOTE TO SELF.* Rules so far: a step left or right. One neighbour or the other. Two or three. One short sum. The word that came next.',
          'All of it together fits on one page. The reef does not.',
        } },
        G = { when = 'life.boss', npc = 'life_ray', off = { g = '~', kind = 'wall', hl = 'VimsyBlue' }, talk = {
          { when = { no = 'life.home' }, start = 'life.home', say = {
            '(Five small lights, right up against the glass. It is a ray, no bigger than your hand. It looks at the five cells you drew. It looks at you.)',
            '(It moves the way your drawing moved: one square across, one square down, never quite the same shape twice in a row. It has one last thing to ask.)',
          } },
          { say = '(Glider turns a slow circle, five cells wide. Then it settles just behind your shoulder, as if it had always been there.)' },
        } },
        P = { when = 'life.boss', sign = {
          'A brass plate, still warm. *THE LIVING REEF, as it was on its first day.*',
          '  ><((o>            #         O\n            ><((o>   #         O\n     V(o_o)V       ###        O',
          '(Under it, in eight different handwritings.) Species counted today: *all of them*.',
        } },
        a = coral('life.boss', '»', 'VimsyOrange'),
        b = coral('life.boss', '°', 'VimsyCyan'),
        C = coral('life.boss', '♣', 'VimsyGood'),
      },
    },
  },
  challenges = {
    {
      id = 'life.seed', type = 'quiz', name = 'Bottled Chance', who = 'life_fathom', gems = { 'life.prng', 'life.seed' },
      qs = {
        { ask = 'A computer fakes chance with a sum. This one makes a new number from the last:\n\n  x = (x * 5 + 3) % 16\n\nStart with `x = 1` and it gives 8. What comes after 8?',
          options = { '3', '8 again', '11', 'Nobody can know' }, answer = 3,
          why = '8 * 5 + 3 is 43, and 43 % 16 is what is left after taking out two 16s: 11. The sums jump about, and `%` keeps them small. It *looks* like chance.' },
        { ask = 'The number you start with is called the *seed*. Two people run the same program with the same seed. What do they see?',
          options = { 'The same numbers, in the same order', 'The same numbers, shuffled', 'Two different seas' }, answer = 1,
          why = 'Each number follows from the one before, so the same start gives the same everything. Same seed, same sea. The name for this is *pseudo-random*: random to look at, fixed underneath.' },
        { ask = 'A game builds a huge world by chance. You love yours, and want a friend to walk in the very same one. What do you send?',
          options = { 'A photo of every hill', 'The whole world, in a very big file', 'It cannot be done', 'The seed: one number' }, answer = 4,
          why = 'With the same program and the same seed, your friend\'s computer grows the same world, hill for hill. Programmers love seeds for another reason: a bug that turns up "by chance" can be made to turn up again.' },
      },
    },
    {
      id = 'life.crab', type = 'code', name = 'The Wandering Crab', who = 'life_fathom', gems = { 'life.walk' },
      brief = 'A crab takes a step left or right, by chance, for ever. That is a *random walk*.\n\nThe `seed` line makes the next number. You turn it into a step:\n\n  even: x goes up:   x += 1\n  odd:  x goes down: x -= 1\n\nText times a number repeats it, so `" " * x` is `x` spaces. That puts the crab in its place.',
      start = {
        'def crab(seed, steps):',
        '    x = 10',
        '    for i in range(steps):',
        '        seed = (seed * 75 + 74) % 65537',
        '        # even seed? x goes up',
        '        # odd seed? x goes down',
        '        print(" " * x + "o")',
        '    return x',
        '',
        'crab(7, 8)',
      },
      solution = {
        'def crab(seed, steps):',
        '    x = 10',
        '    for i in range(steps):',
        '        seed = (seed * 75 + 74) % 65537',
        '        if seed % 2 == 0:',
        '            x += 1',
        '        else:',
        '            x -= 1',
        '        print(" " * x + "o")',
        '    return x',
        '',
        'crab(7, 8)',
      },
      check = {
        { kind = 'call', fn = 'crab', cases = { { '3, 1', '9' }, { '2, 9', '11' }, { '8, 12', '14' } } },
      },
      hints = {
        'Even means nothing is left over when you divide by 2: `seed % 2 == 0`.',
        'An `if` and an `else`, inside the loop. One does `x += 1`, the other `x -= 1`.',
        'In place of the two comments:\n          if seed % 2 == 0:\n              x += 1\n          else:\n              x -= 1',
      },
    },
    {
      id = 'life.shell', type = 'code', name = 'The Shell That Paints Itself', who = 'life_fathom', gems = { 'life.automaton', 'life.ring' },
      brief = 'One row of cells makes the next. A cell looks at its left and right neighbour in the *old* row:\n\n  one is "#", not both: "#"\n  both, or none:        " "\n\nShorter: "#" when the two *differ*. `!=` asks that.\n\nThe row is a *ring*: `row[-1]` is the last cell, and `% len(row)` takes the end back to 0. So every cell has two neighbours.',
      start = {
        'def grow(row):',
        '    out = ""',
        '    for i in range(len(row)):',
        '        left = row[i - 1]',
        '        right = row[(i + 1) % len(row)]',
        '        # they differ? add "#". else " "',
        '    return out',
        '',
        'row = " " * 7 + "#" + " " * 7',
        'for i in range(8):',
        '    print(row)',
        '    row = grow(row)',
      },
      solution = {
        'def grow(row):',
        '    out = ""',
        '    for i in range(len(row)):',
        '        left = row[i - 1]',
        '        right = row[(i + 1) % len(row)]',
        '        if left != right:',
        '            out += "#"',
        '        else:',
        '            out += " "',
        '    return out',
        '',
        'row = " " * 7 + "#" + " " * 7',
        'for i in range(8):',
        '    print(row)',
        '    row = grow(row)',
      },
      check = {
        { kind = 'call', fn = 'grow', cases = { { '" # # "', '"#   #"' }, { '"#    "', '" #  #"' } } },
        { kind = 'has', want = { '# # # # # # # #' }, say = 'the triangles reach the edge' },
      },
      hints = {
        'By hand, for `"  #  "`: the cell just left of the `#` has a space on its left and a `#` on its right. They differ, so it becomes `#`.',
        '`if left != right:` adds `"#"` to `out`. The `else:` adds one space, `" "`.',
        'In place of the comment:\n          if left != right:\n              out += "#"\n          else:\n              out += " "',
      },
    },
    {
      id = 'life.grid', type = 'trial', name = 'Row First, Then Column', keys = { 'h', 'j', 'k', 'l' }, counts = true, need = 'all', who = 'life_fathom', gems = { 'life.grid' },
      brief = {
        'A *grid* is a list of rows. `grid[2]` is a whole row, and `grid[2][5]` is one cell in it: row 2, column 5. Both count from 0. You stand on `grid[0][0]`.',
        'So `grid[2][5]` is 2 down and 5 along: `2j` `5l`. Row first, then column! The numbers on the edges help.',
        'Pearls lie at `grid[2][5]`, `grid[4][5]` and `grid[4][14]`. The `★` is at `grid[7][20]`. Counts such as `5l` make it short.',
      },
      hints = {
        'From one pearl to the next, take the difference. From row 2 to row 4 is `2j`.',
        '`2j` `5l`, then `2j`, then along from column 5 to column 14.',
        'All of it: `2j` `5l` `2j` `9l` `3j` `6l`.',
      },
      map = {
        '~~0~~~~5~~~~10~~~15~~~20~',
        '0~@.....................~',
        '1~......................~',
        '2~.....*................~',
        '3~......................~',
        '4~.....*........*.......~',
        '5~......................~',
        '6~......................~',
        '7~....................&.~',
        '~~~~~~~~~~~~~~~~~~~~~~~~~',
      },
    },
    {
      id = 'life.near', type = 'code', name = 'Who Lives Next Door?', who = 'life_fathom',
      brief = 'How many of a cell\'s eight neighbours are alive, `"#"`?\n\nTwo loops visit all 9 squares: 3 rows, 3 columns. The edges join up as on the shell, thanks to `%`:\n\n  row = grid[y % h]\n  row[x % w]\n\n1. In the loops: is that square a `"#"`? `n += 1`\n2. After them: the middle was counted too, and no cell is its own neighbour. Is `grid[r][c]` a `"#"`? Take 1 off.',
      start = {
        'def near(grid, r, c):',
        '    h = len(grid)',
        '    w = len(grid[0])',
        '    n = 0',
        '    for y in [r - 1, r, r + 1]:',
        '        row = grid[y % h]',
        '        for x in [c - 1, c, c + 1]:',
        '            # 1. a "#" here? count it',
        '            pass',
        '    # 2. the middle does not count',
        '    return n',
        'print(near(["###", "#.#", "###"], 1, 1))',
      },
      solution = {
        'def near(grid, r, c):',
        '    h = len(grid)',
        '    w = len(grid[0])',
        '    n = 0',
        '    for y in [r - 1, r, r + 1]:',
        '        row = grid[y % h]',
        '        for x in [c - 1, c, c + 1]:',
        '            if row[x % w] == "#":',
        '                n += 1',
        '    if grid[r][c] == "#":',
        '        n -= 1',
        '    return n',
        'print(near(["###", "#.#", "###"], 1, 1))',
      },
      check = {
        { kind = 'call', fn = 'near', cases = { { '["###", "#.#", "###"], 1, 1', '8' }, { '["....", ".##.", "....", "...."], 0, 1', '2' } } },
        { kind = 'call', fn = 'near', cases = { { '["....", ".##.", "....", "...."], 1, 1', '1' }, { '["....", ".#..", "....", "...."], 1, 1', '0' }, { '["....", ".##.", "....", "...."], 1, 2', '1' } } },
        { kind = 'call', fn = 'near', cases = { { '["#...", "....", "....", "...."], 3, 3', '1' }, { '["#..#", "....", "....", "...."], 0, 0', '1' }, { '["....#", ".....", "....."], 1, 0', '1' } } },
      },
      hints = {
        'Draw a 3 by 3 square on paper with a cell in the middle. The loops visit all nine. `n` should be how many are `#`, less the middle one.',
        'In the loops: `if row[x % w] == "#":` and under it `n += 1`. After both loops, lined up with the first `for`: the same question about `grid[r][c]`.',
        'In place of the first comment and `pass`:\n              if row[x % w] == "#":\n                  n += 1\nIn place of the second comment:\n      if grid[r][c] == "#":\n          n -= 1',
      },
    },
    {
      id = 'life.rule', type = 'code', name = 'The Rule of Life', who = 'life_fathom', gems = { 'life.rule' },
      brief = 'The whole law of the Game of Life. `cell` is `"#"` or `"."`, and `n` is how many neighbours it has. What is it next?\n\n  n is 3:  "#"\n  n is 2:  the same as now\n  else:    "."\n\nSo three make a new cell or keep an old one, two keep things as they are, and any other number is too lonely or too crowded.\n\nThe table shows what becomes of a cell with 0 to 4 neighbours.',
      start = {
        'def rule(cell, n):',
        '    # 3 neighbours? "#"',
        '    # 2? it stays what it is',
        '    return "."',
        '',
        'print("n  # becomes  . becomes")',
        'for n in range(5):',
        '    a = rule("#", n)',
        '    b = rule(".", n)',
        '    print(f"{n}      {a}          {b}")',
      },
      solution = {
        'def rule(cell, n):',
        '    if n == 3:',
        '        return "#"',
        '    if n == 2:',
        '        return cell',
        '    return "."',
        '',
        'print("n  # becomes  . becomes")',
        'for n in range(5):',
        '    a = rule("#", n)',
        '    b = rule(".", n)',
        '    print(f"{n}      {a}          {b}")',
      },
      check = {
        { kind = 'call', fn = 'rule', cases = { { '".", 3', '"#"' }, { '"#", 2', '"#"' }, { '".", 2', '"."' }, { '"#", 1', '"."' }, { '"#", 4', '"."' }, { '"#", 3', '"#"' }, { '".", 4', '"."' } } },
      },
      hints = {
        'Two `if`s, one for each comment. When `n` is 3 the old cell does not matter at all.',
        '"The same as now" is easy to say in code: `return cell`.',
        'In place of the two comments:\n      if n == 3:\n          return "#"\n      if n == 2:\n          return cell',
      },
    },
    {
      id = 'life.glider', type = 'edit', name = 'Five Small Lights', who = 'life_fathom', must = { '<C-v>', 'I' }, gems = { 'life.blockinsert' },
      brief = 'Copy the sketch into the tank. Two tricks for drawing in Vim:\n*Glass first.* The left pane is missing. `Ctrl-v` starts a block, `G` takes it to the last row, `I` types in front of all of it: `|`, then `Esc`, and every row gets one.\n*Then the cells.* `r#` turns the water under the cursor into a cell. With a count it does several: `3r#` paints three in a row.',
      start = { '..........|', '..........|', '..........|', '..........|', '..........|' },
      goal = { '|.#........|', '|..#.......|', '|###.......|', '|..........|', '|..........|' },
      solve = '<C-v>GI|<Esc>2lr#jlr#j2h3r#',
      hints = {
        'You start on the top left. `Ctrl-v`, `G`, then capital `I`, type `|` and press `Esc`. The other rows follow when you press `Esc`.',
        'The first cell is two steps to the right: `2l`, then `r#`. The next is one down and one right.',
        'All of it: `Ctrl-v` `G` `I` `|` `Esc`, then `2l` `r#`, `j` `l` `r#`, `j` `2h` `3r#`.',
      },
    },
    {
      id = 'life.tank', type = 'shell', name = 'It Swims', who = 'life_fathom', needs = { 'python3' }, gems = { 'life.emerge' },
      brief = '`life.py` runs your `near` and your `rule` on every cell of a tank. Give it a drawing and a number of steps: `python3 life.py glider.txt 4`',
      files = {
        ['life.py'] = LIFE,
        ['glider.txt'] = { '.#.', '..#', '###' },
        ['blinker.txt'] = { '###' },
        ['spark.txt'] = { '.##', '##.', '.#.' },
      },
      goals = {
        { say = 'Let it swim for 4 steps. Compare the first picture and the last', ran = '^python3%s+life%.py%s+glider%.txt%s+4%s*$' },
        { say = 'Now `blinker.txt`: after how many steps is it back? `answer` it', answer = '2' },
        { say = '`spark.txt`, 40 steps: what is the most cells ever alive? `answer`', answer = '18' },
        { say = 'What is left at the end? The same run, with `| tail -n 9`', ran = '^python3%s+life%.py%s+spark%.txt%s+40%s*|%s*tail' },
        { say = 'Draw a creature of your own, made of `#`, in `mine.txt`', sh = 'grep -q "#" mine.txt' },
        { say = 'And let it live for 30 steps', ran = '^python3%s+life%.py%s+mine%.txt%s+30' },
      },
      solve = {
        'python3 life.py glider.txt 4', 'python3 life.py blinker.txt 4', 'answer 2',
        'python3 life.py spark.txt 40 | grep alive', 'answer 18', 'python3 life.py spark.txt 40 | tail -n 9',
        'echo "#######" > mine.txt', 'python3 life.py mine.txt 30',
      },
      hints = {
        'A program is given its file and its number after its name:  python3 life.py glider.txt 4   After 4 steps the glider has its old shape, one row down and one column along.',
        'Run the blinker for 4 steps:  python3 life.py blinker.txt 4   Which picture is the first to look like step 0?',
        'The spark prints a lot. Keep only the lines with the counts, and look for the largest:  python3 life.py spark.txt 40 | grep alive   Then hand it in:  answer 18',
        'The last picture is a line of text and 8 rows:  python3 life.py spark.txt 40 | tail -n 9   Five cells that never change again. Life-watchers call this one a boat.',
        'Draw with vim:  vim mine.txt   or quickly, with one row:  echo "#######" > mine.txt   Then run it for 30 steps.',
        'In order:  python3 life.py glider.txt 4   python3 life.py blinker.txt 4   answer 2   python3 life.py spark.txt 40 | grep alive   answer 18   python3 life.py spark.txt 40 | tail -n 9   echo "#######" > mine.txt   python3 life.py mine.txt 30',
      },
    },
    {
      id = 'life.deep', type = 'code', name = 'The Thing in the Deep', who = 'life_fathom', gems = { 'life.mandelbrot' },
      brief = '`complex(3, 2)` is a number with *two* parts: 3 across, 2 up. A point on a map! Python can add and multiply them, and `abs(z)` is how far `z` is from the middle.\n\nFor each point `c` of the picture, start at 0 and repeat `z = z * z + c`. Some points fly off. Others never do: after 20 steps we believe them.\n\nYou: once `z` is more than 2 away, it never comes back. So give back `n`, the step it left on.',
      start = {
        'def escape(c):',
        '    z = 0',
        '    for n in range(20):',
        '        z = z * z + c',
        '        # further than 2? give back n',
        '    return 20',
        'for r in range(-4, 5):',
        '    line = ""',
        '    for i in range(-28, 9):',
        '        n = escape(complex(i/14, r/4))',
        '        line += " .:-=+@"[n // 3]',
        '    print(line)',
      },
      solution = {
        'def escape(c):',
        '    z = 0',
        '    for n in range(20):',
        '        z = z * z + c',
        '        if abs(z) > 2:',
        '            return n',
        '    return 20',
        'for r in range(-4, 5):',
        '    line = ""',
        '    for i in range(-28, 9):',
        '        n = escape(complex(i/14, r/4))',
        '        line += " .:-=+@"[n // 3]',
        '    print(line)',
      },
      check = {
        { kind = 'call', fn = 'escape', cases = { { 'complex(0.5, 0.5)', '4' }, { 'complex(-1, 0)', '20' }, { 'complex(-2, 0)', '20' } } },
      },
      hints = {
        'By hand, with `c = 3`: `z` becomes 0 * 0 + 3, which is 3. Further than 2 already, on step 0. So the answer is 0.',
        'It is one `if` inside the loop, after `z` has moved: is `abs(z)` more than 2? Then `return n`.',
        'In place of the comment:\n          if abs(z) > 2:\n              return n',
      },
    },
    {
      id = 'life.learn', type = 'code', name = 'A Fish That Listens', who = 'life_fathom', gems = { 'life.markov' },
      brief = 'Markov hears a text and notes, for each word, every word that came *after* it:\n\n  "the ray and the crab"\n  {"the": ["ray", "crab"],\n   "ray": ["and"], ...\n\nA dict of lists. A new word needs an empty list first:\n\n  if a not in seen:\n      seen[a] = []\n\nAfter that, `b` can go on the list `seen[a]`. The text is a ring too: after the last word comes the first.',
      start = {
        'def learn(text):',
        '    seen = {}',
        '    words = text.split()',
        '    for i in range(len(words)):',
        '        a = words[i]',
        '        b = words[(i + 1) % len(words)]',
        '        # a is new? an empty list',
        '        # then add b to its list',
        '    return seen',
        'seen = learn("the ray and the crab")',
        'for a in seen:',
        '    print(a, seen[a])',
      },
      solution = {
        'def learn(text):',
        '    seen = {}',
        '    words = text.split()',
        '    for i in range(len(words)):',
        '        a = words[i]',
        '        b = words[(i + 1) % len(words)]',
        '        if a not in seen:',
        '            seen[a] = []',
        '        seen[a].append(b)',
        '    return seen',
        'seen = learn("the ray and the crab")',
        'for a in seen:',
        '    print(a, seen[a])',
      },
      check = { kind = 'call', fn = 'learn', cases = {
        { '"the ray and the crab"', '{"the": ["ray", "crab"], "ray": ["and"], "and": ["the"], "crab": ["the"]}' },
        { '"sea sea moon"', '{"sea": ["sea", "moon"], "moon": ["sea"]}' },
        { '"hum"', '{"hum": ["hum"]}' },
      } },
      hints = {
        'By hand: the first pair is *the*, *ray*. *the* is new, so it gets an empty list, and *ray* goes on it. Later comes *the*, *crab*: the list is there already, so *crab* goes on the end.',
        '`seen[a]` is a list, so it has `.append`. That line runs every time, not only for new words: line it up with the `if`, not under it.',
        'In place of the two comments:\n          if a not in seen:\n              seen[a] = []\n          seen[a].append(b)',
      },
    },
    {
      id = 'life.next', type = 'quiz', name = 'What Comes Next?', who = 'life_markov', gems = { 'life.llm', 'life.fluent' },
      qs = {
        { ask = 'Markov has read this, and nothing else:\n\n  the ray sees the crab and the crab sees the sea\n\nHe says "the" and picks from his list. Which word is the likeliest to come next?',
          options = { 'ray', 'crab', 'sea', 'sees' }, answer = 2,
          why = 'His list for "the" is ray, crab, crab, sea. Crab is on it twice, so a blind pick finds it half the time. Keeping the repeats *is* the learning.' },
        { ask = 'Can he ever say "the crab sees the ray"? Look: it is not in the text.',
          options = { 'No, he can only repeat what he read', 'Only if somebody adds it to the table', 'Yes: each pair of words in it is in the text' }, answer = 3,
          why = 'the-crab, crab-sees, sees-the, the-ray: he heard all four pairs, so he can chain them into a sentence nobody wrote. This is a *Markov chain*: the next step depends only on where you are now.' },
        { ask = 'A *language model*, the thing inside a chatbot, also writes by predicting what comes next, again and again. What is the big difference?', who = 'life_fathom',
          options = { 'It looks at far more than the last word', 'It looks each answer up in a list of facts', 'A person checks every word', 'It does not use chance' }, answer = 1,
          why = 'Markov sees one word back. A language model weighs up thousands of words at once, and has learned from a vast pile of text. But the game is the same: what comes next?' },
        { ask = 'So why can a chatbot say something false in a perfectly smooth sentence?', who = 'life_fathom',
          options = { 'It is lying on purpose', 'It learned what is likely, not what is true', 'Its seed was wrong' }, answer = 2,
          why = 'Likely and true often agree, but not always. Markov will tell you that the crab sees the ray, whether it did or not. So enjoy the talk, and check the facts.' },
      },
    },
    {
      id = 'life.babble', type = 'code', name = 'The Moon Hums', who = 'life_fathom', gems = { 'life.pick' },
      brief = 'Markov has listened to the reef all day. `SEEN` is his table. Let him speak!\n\nTo pick from a list by chance, let `%` cut the seed down to a place in it:\n\n  fish = ["cod", "eel"]\n  fish[seed % len(fish)]\n\nIn the loop:\n1. `word` becomes a pick from `SEEN[word]`\n2. add a space and `word` to `out`',
      start = {
        'SEEN = {"the": ["crab", "sea", "moon"],',
        '  "crab": ["loves", "and"],',
        '  "moon": ["loves", "hums"],',
        '  "sea": ["hums"], "hums": ["and"],',
        '  "loves": ["the"], "and": ["the"]}',
        'def babble(word, n, seed):',
        '    out = word',
        '    for i in range(n):',
        '        seed = (seed * 75 + 74) % 65537',
        '    return out',
        'for s in range(4, 9):',
        '    print(babble("the", 7, s))',
      },
      solution = {
        'SEEN = {"the": ["crab", "sea", "moon"],',
        '  "crab": ["loves", "and"],',
        '  "moon": ["loves", "hums"],',
        '  "sea": ["hums"], "hums": ["and"],',
        '  "loves": ["the"], "and": ["the"]}',
        'def babble(word, n, seed):',
        '    out = word',
        '    for i in range(n):',
        '        seed = (seed * 75 + 74) % 65537',
        '        nexts = SEEN[word]',
        '        word = nexts[seed % len(nexts)]',
        '        out += " " + word',
        '    return out',
        'for s in range(4, 9):',
        '    print(babble("the", 7, s))',
      },
      check = {
        { kind = 'call', fn = 'babble', cases = { { '"sea", 0, 1', '"sea"' }, { '"moon", 3, 5', '"moon hums and the"' }, { '"crab", 4, 2', '"crab loves the crab loves"' } } },
        { kind = 'has', want = 'the moon hums and the crab loves the', say = 'Markov speaks' },
      },
      hints = {
        'Start with `word = "the"`. `SEEN[word]` is `["crab", "sea", "moon"]`, three words long. `seed % 3` is 0, 1 or 2: exactly the places in that list.',
        'Give the list a name first: `nexts = SEEN[word]`. Then `word` becomes `nexts[seed % len(nexts)]`.',
        'In the loop, under the `seed` line:\n          nexts = SEEN[word]\n          word = nexts[seed % len(nexts)]\n          out += " " + word',
      },
    },
    {
      id = 'life.boss', type = 'code', name = 'The Great Aquarium', who = 'life_fathom', xp = 40,
      brief = 'A grid of single letters is a canvas. `put` paints a text on it. The rest is yours.\n\n1. `put`: letter `i` of `art` goes to `tank[r][c + i]`.\n2. *Bubbles* rise in a wobble. For `t` in 0 to 5: put `"O"` in row `t`, column `30 + t % 2`.\n3. *The glider*, last. It goes in rows 4, 5 and 6, from column 20:\n  " # "\n  "  #"\n  "###"\n\nThe fish show how a creature moves with `t`.',
      start = {
        'def put(tank, r, c, art):',
        '    # 1. each letter of art',
        '    pass',
        'tank = []',
        'for r in range(8):',
        '    tank.append([" "] * 36)',
        'for t in range(3):',
        '    put(tank, t + 1, t * 9, "><((o>")',
        'put(tank, 7, 9, "V(o_o)V")',
        '# 2. bubbles  3. the glider',
        'for row in tank:',
        '    print("".join(row))',
      },
      solution = {
        'def put(tank, r, c, art):',
        '    for i in range(len(art)):',
        '        tank[r][c + i] = art[i]',
        'tank = []',
        'for r in range(8):',
        '    tank.append([" "] * 36)',
        'for t in range(3):',
        '    put(tank, t + 1, t * 9, "><((o>")',
        'put(tank, 7, 9, "V(o_o)V")',
        'for t in range(6):',
        '    put(tank, t, 30 + t % 2, "O")',
        'put(tank, 4, 20, " # ")',
        'put(tank, 5, 20, "  #")',
        'put(tank, 6, 20, "###")',
        'for row in tank:',
        '    print("".join(row))',
      },
      check = {
        { kind = 'has', want = { '><((o>', 'V(o_o)V' }, say = 'three fish and a crab' },
        { kind = 'expr', say = 'a trail of bubbles, and a glider', cases = { { '[tank[t][30 + t % 2] for t in range(6)]', '["O"] * 6' }, { '["".join(tank[r][20:23]) for r in [4, 5, 6]]', '[" # ", "  #", "###"]' } } },
        { kind = 'has', want = { ' #        O', '  #        O', '###' }, say = 'and they are in the picture' },
      },
      hints = {
        '`put` is one loop over the places in `art`: `for i in range(len(art)):`. Inside it, one square of the tank becomes one letter.',
        'Bubbles: `for t in range(6):` and in it `put(tank, t, 30 + t % 2, "O")`. The glider is three calls of `put`, each one row lower. Both go before the loop that prints.',
        'In `put`:\n      for i in range(len(art)):\n          tank[r][c + i] = art[i]\nIn place of the last comment:\n  for t in range(6):\n      put(tank, t, 30 + t % 2, "O")\n  put(tank, 4, 20, " # ")\n  put(tank, 5, 20, "  #")\n  put(tank, 6, 20, "###")',
      },
    },
    {
      id = 'life.home', type = 'quiz', name = 'What the Ray Asked', who = 'life_ray',
      ask = '(It draws in the sand, very slowly, with one wing.)\n\nIn the Game of Life a glider crosses the whole tank. Which line of the program tells it to swim?',
      options = { 'The one in `near`', 'The one in `rule`', 'A line nobody has found yet', 'None: cells only switch on and off' }, answer = 4,
      why = '(It glows.) No cell ever moves. Cells go out behind and light up in front, and what crosses the tank is the *pattern*. Simple rules, and something nobody wrote down. The ray swims once round your head. It seems to be coming with you.',
    },
  },
  gems = {
    { id = 'life.prng', cat = 'cs', t = 'Pseudo-random numbers', q = 'How does an ordinary program make "random" numbers?', a = 'With a sum that turns the last number into the next, such as `x = (x * 75 + 74) % 65537`. They look random but follow a fixed order, so they are called *pseudo-random*.' },
    { id = 'life.seed', cat = 'cs', t = 'The seed', q = 'What is the *seed* of a random number generator, and why would you set it yourself?', a = 'The number it starts from. The same seed gives the same numbers every time, so a result, or a bug, can be made to happen again.' },
    { id = 'life.walk', cat = 'cs', t = 'Random walk', q = 'What is a *random walk*?', a = 'A path made of steps that are each chosen by chance, such as one left or one right. It is used to model things like drifting particles and prices.' },
    { id = 'life.automaton', cat = 'cs', t = 'Cellular automaton', q = 'What is a *cellular automaton*?', a = 'A row or grid of cells where each cell\'s next state follows from its own state and its neighbours\', by one rule for all. Rule 90 and the Game of Life are famous ones.' },
    { id = 'life.ring', cat = 'python', t = 'A list as a ring', q = 'How do you step to the next place in a list so that after the last comes the first?', a = '`(i + 1) % len(items)`. The `%` turns the place just past the end into 0.' },
    { id = 'life.grid', cat = 'python', t = 'Rows and columns', q = 'In Python, `grid` is a list of rows. What is `grid[2][5]`?', a = 'The cell in row 2, column 5, both counted from 0. `grid[2]` picks the row, `[5]` picks from that row. Row first, then column.' },
    { id = 'life.rule', cat = 'cs', t = 'The Game of Life', q = 'What are the rules of Conway\'s Game of Life?', a = 'With 3 live neighbours a cell is alive next. With 2 it stays as it is. With any other number it is dead.' },
    { id = 'life.emerge', cat = 'cs', t = 'Emergence', q = 'What is *emergence*?', a = 'When many simple parts following simple rules make something complex that no single rule mentions, such as a flock of birds, or a glider in the Game of Life.' },
    { id = 'life.blockinsert', cat = 'vim', t = 'Block insert', q = 'In Vim, how do you type the same text in front of many lines at once?', a = '`Ctrl-v`, move down to select a block, then `I`, type the text and press `Esc`. It appears on every line of the block.' },
    { id = 'life.mandelbrot', cat = 'cs', t = 'The Mandelbrot set', q = 'How is a picture of the Mandelbrot set made?', a = 'For each point `c`, start with `z = 0` and repeat `z = z * z + c`. If `z` stays within 2 of the middle for ever, `c` is in the set. The shades show how soon the others get away.' },
    { id = 'life.markov', cat = 'cs', t = 'Markov chain', q = 'What is a *Markov chain*?', a = 'A process where the next step is picked by chance and depends only on where you are now. One that picks each word from those that followed the last word can babble whole sentences.' },
    { id = 'life.llm', cat = 'cs', t = 'Language models', q = 'In one sentence, how does a language model write text?', a = 'It predicts what is likely to come next after everything so far, adds that, and does it again and again.' },
    { id = 'life.fluent', cat = 'cs', t = 'Smooth is not true', q = 'Why can a language model state something false in a perfectly smooth sentence?', a = 'It learned which words are *likely* to follow, not which statements are true. So check the facts.' },
    { id = 'life.pick', cat = 'python', t = 'A pick from a list', q = 'You have a big pseudo-random number `seed`. How do you use it to pick an item from a list?', a = '`items[seed % len(items)]`. The remainder is always a place that exists in the list.' },
  },
}
