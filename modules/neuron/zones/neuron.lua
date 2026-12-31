-- Brainwave Bay: how a machine learns, with nothing but lists and loops.
local EXAM = [==[
import sys
NAMES = ["always", "sail", "light", "feathers", "horns"]

def read(path):
    rows = []
    for line in open(path):
        p = line.split()
        if len(p) == 6:
            rows.append(([1] + [int(n) for n in p[:4]], int(p[4])))
    return rows

def fire(x, w):
    return int(sum(a * b for a, b in zip(x, w)) > 0)

def lamp(rows):
    w = [0] * 5
    for epoch in range(20):
        for x, want in rows:
            miss = want - fire(x, w)
            for i in range(5):
                w[i] += miss * x[i]
    print("  weights: " + ", ".join(n + " " + str(k) for n, k in zip(NAMES, w)))
    return lambda x: fire(x, w)

def elephant(rows):
    seen = {}
    for x, want in rows:
        seen[tuple(x)] = want
    print("  things known by heart: " + str(len(seen)))
    return lambda x: seen.get(tuple(x), "no idea")

if len(sys.argv) != 4 or sys.argv[1] not in ("lamp", "elephant"):
    sys.exit("like this: python3 exam.py lamp train.txt test.txt")
who = sys.argv[1]
print(who + " learns from " + sys.argv[2])
guess = {"lamp": lamp, "elephant": elephant}[who](read(sys.argv[2]))
for path in sys.argv[2:]:
    rows = read(path)
    print("  " + path + ": " + str(sum(guess(x) == y for x, y in rows)) + " of " + str(len(rows)) + " right")
]==]

local BOATS = [[
1 0 0 0 1 dinghy
0 1 1 0 0 owl-with-torch
0 1 0 1 0 cow-with-torch
0 0 0 0 0 wave
1 1 0 0 1 yacht
0 0 1 0 0 gull
0 0 0 1 0 cow
0 1 0 0 1 tugboat
1 0 1 0 0 swan-in-a-sheet
1 1 1 0 1 ferry-with-gull
1 0 0 1 0 cow-in-a-sheet
1 1 0 1 1 ferry-with-cow
]]

return {
  id = 'neuron', name = 'Brainwave Bay', start = 'neuron.cove',
  needs = { 'peaks.total', 'Opens in the Algorithm Peaks' },
  after = 'The lamp is lit, and it remembers.',
  cast = {
    neuron_wick = { name = 'Marlow Wick', glyph = 'W', hl = 'VimsyOrange', art = { [[   ___   ]], [[  [o_o]  ]], [[  /|#|\  ]], [[   / \   ]] } },
    neuron_glim = { name = 'Glim the lamp', glyph = 'G', hl = 'VimsyGold', art = { [[   _^_   ]], [[ -(o o)- ]], [[  |___|  ]], [[  /___\  ]] } },
    neuron_shy = { name = 'Somebody grey', glyph = 'E', hl = 'VimsyBlue', art = { [[ __---__ ]], [[( (- -) )]], [[ \_) (_/ ]], [[ ~~~~~~~ ]] } },
    neuron_epoch = { name = 'Epoch the elephant', glyph = 'E', hl = 'VimsyBlue', art = { [[ __---__ ]], [[( (o o) )]], [[ \_) (_/ ]], [[   (_,   ]] } },
  },
  goals = {
    { 'neuron.rules', 'Walk into the W: the keeper needs a hand' },
    { 'neuron.near', 'Name the new shell at the first ?' },
    { 'neuron.label', 'Write the answers at the second ?' },
    { { flag = 'neuron.met' }, 'Up to the Lamp Room: walk into the G' },
    { 'neuron.fire', 'Build a neuron at the first ?' },
    { 'neuron.nudge', 'Now let it learn: the second ?' },
    { 'neuron.fog', 'Out to the Foggy Downs: the first ?' },
    { 'neuron.valley', 'Focus the lens at the second ?' },
    { 'neuron.exam', 'To the Gallery: a fair exam at the ?' },
    { 'neuron.heart', 'Talk to the big grey E' },
    { 'neuron.boss', 'A flag in the fog! The last ?' },
    { { flag = 'neuron.home' }, 'She is coming home! Go and tell the E' },
  },
  rooms = {
    {
      id = 'neuron.cove', name = 'The Shell Steps', who = 'neuron_wick',
      tip = 'Marlow is the `W`. The door to the lamp is in the east.',
      map = {
        '############################################################',
        '#   ^^        *           ########            #    *       #',
        '#  ^^^^                   #lamp  #            #            #',
        '#          W              # out  #     E      |            >',
        '<   @                     ########            #            #',
        '#                 S                           #            #',
        '#.............................................##############',
        '#.......1..............2...............^^^.................#',
        '#.....................................^^^^^....C...........#',
        '#~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#',
        '#~~~~~~~~~brain~~wave~~brain~~wave~~~~~~~~~*~~~~~~~~~~~~~~~#',
        '############################################################',
      },
      intro = { say = {
        'Careful on the steps, {{name}}. It is dark, and that is the trouble. I am *Marlow Wick*, and I keep the lighthouse.',
        'The lamp forgets. Every night it asks me what a boat is. Come over here, and I will tell you the plan.',
      } },
      things = {
        ['<'] = { exit = 'back', g = '←' },
        ['>'] = { exit = 'neuron.lamp' },
        W = { npc = 'neuron_wick', talk = {
          { when = { no = 'neuron.rules' }, start = 'neuron.rules', say = {
            'I gave the lamp *rules*. A boat has a sail. Then came a boat with no sail. Then a cow, under a sheet. I am on page 90.',
            'So: no more rules. We show it *examples*, and let it work out the rest. That is called *machine learning*. Three questions first.',
          } },
          { when = { no = 'neuron.near' }, say = 'Let us start on the beach, with shells. The first `?`. No lamp needed.' },
          { when = { no = 'neuron.label' }, say = 'A shell is what its neighbour is! Now the lamp needs lessons: questions *with* the answers. The second `?`.' },
          { say = 'Take the lessons up to the lamp. It is called *Glim*. Tell it who you are. Then tell it again.' },
        } },
        E = { npc = 'neuron_shy', when = { no = 'neuron.label' }, off = { g = 'o', hl = 'VimsyBlue', say = 'A round footprint, as big as a dinner plate. It goes up the steps.' }, talk = {
          { when = { no = 'neuron.near' }, say = '(A large grey rock. It is warm. It breathes in when you look at it, and does not breathe out.)' },
          { say = '(The rock whispers.) Conch, cockle, whelk. You had them in the order whelk, conch, cockle. I remember. I mean: I am a rock.' },
        } },
        S = { sign = { '*BRAINWAVE BAY.* Lighthouse open at all hours. Lamp open to suggestions.', 'Below, in chalk: *Boats that want in, please shout.*' } },
        ['1'] = { spot = 'neuron.near' },
        ['2'] = { spot = 'neuron.label', who = 'neuron_wick', say = 'When should the lamp shine? When a boat is *near*, or when somebody *calls*. Or both, goodness. Write it down as a table.' },
        ['|'] = { gate = 'neuron.label', who = 'neuron_wick', say = 'Not without the lessons, please. An empty lamp room is one thing, an empty lamp is another.' },
        C = { chest = { xp = 10 }, say = 'Under the sand: a tin of peanuts, half full. On the lid, in large round letters: *I know how many there were.*' },
      },
    },
    {
      id = 'neuron.lamp', name = 'The Lamp Room', who = 'neuron_glim',
      tip = 'Glim is the `G`, in the middle of the glass.',
      map = {
        '        ########################        ',
        '      ###          **          ###      ',
        '    ###       LLLLLLLLLLLL       ###    ',
        '   ##         L          L         ##   ',
        '  ##          L    G     L          ##  ',
        '  #           L          L           #  ',
        '###           LLLL    LLLL        ######',
        '<  @                              |    >',
        '###       1            2          ######',
        '  #                                  #  ',
        '  ##     B                    C     ##  ',
        '   ##                              ##   ',
        '    ################################    ',
      },
      intro = { say = {
        'Hello! I am *Glim*. I light the bay. Or do I? What is a bay?',
        'Come round to the front of my glass, and in. I would come to you, but I am screwed to the floor. I think.',
      } },
      things = {
        ['<'] = { exit = 'neuron.cove', g = '←' },
        ['>'] = { exit = 'neuron.downs' },
        L = { g = '░', kind = 'wall', hl = 'VimsyCyan' },
        G = { npc = 'neuron_glim', talk = {
          { when = { no = 'neuron.met' }, flag = 'neuron.met', say = {
            'Lessons? For me? How kind. Where do I put them? I seem to have nothing in here but wire.',
            'Marlow says I need a *neuron*: a very small thing that adds up what it notices, then says yes or no. Could you build me one? The first `?`.',
          } },
          { when = { no = 'neuron.fire' }, say = 'Have we met? Oh, the neuron! The first `?`, just outside the glass.' },
          { when = { no = 'neuron.nudge' }, say = 'I can say yes and no now. But the numbers were *yours*. I would like some of my own. The second `?`.' },
          { when = { no = 'neuron.boss' }, say = 'Near, or calling, or both: shine. Neither: do not. I *know* that, {{name}}. Three small numbers, and I still have them this morning!' },
          { say = {
            'You drew what I learned! `+` is where only the H has paint, and `-` where only the X has. The corners are in both, so I stopped caring about them.',
            'H is home. X is danger. You are {{name}}. See? I kept that one too.',
          } },
        } },
        ['1'] = { spot = 'neuron.fire' },
        ['2'] = { spot = 'neuron.nudge', who = 'neuron_glim', say = 'All my weights are 0. I shall guess, and I shall be wrong. You tell me *how* wrong, and I shall shuffle a little. Is that all right?' },
        B = { sign = {
          'A brass plate: *An early one of these: the Perceptron, Frank Rosenblatt, 1958. It learned to tell cards marked on the left from cards marked on the right.*',
          'Scratched under it: *One neuron cannot learn "one or the other, but not both". Put a few in layers, and they can.*',
        } },
        C = { chest = { gems = { 'neuron.xor' } }, say = 'A drawer full of wire. Somebody has sorted it by length and remembered every piece.' },
        ['|'] = { gate = 'neuron.nudge', who = 'neuron_glim', say = 'Are you off? Who are you? Could you teach me something before you go? Both `?`, please.' },
      },
    },
    {
      id = 'neuron.downs', name = 'The Foggy Downs', who = 'neuron_wick',
      tip = 'You see one step ahead. It turns out that is enough.',
      map = {
        '##############################################################',
        '#,,,,,,,%,,,,,,,,,,,,,,,,,,,,,,,,,,%%,,,,,,,,,,,,,,,,,,,,%,,,#',
        '#,,,*,,,,,,,,,,,^^,,,,,,fog,,,,,,,,,,,,,,,,,,,,,,,fog,,*,%,,,#',
        '#,,,,,,,,,,,,,,^^^^,,,,,,,,,,,,,,,,,,,E,,,,,,,,,,,,,,,,,,%,,,#',
        '<,,,,,,,,,1,,,,,,,,,,,,,,,,,fog,,,,,,,,,,,,,,2,,,,,,,,,,,|,,,>',
        '#,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,######',
        '#,,,W,,,,,,,,,,,,,fog,,,,,,^^^,,,,,,,,,,,,,,,,,,,,,,,,,,,%%%%#',
        '#,,,,,,,,,,,,,,,,,,,,,,,,,^^^^^,,,,,,,,fog,,,,,,,,,,,,,,,,%%%#',
        '#,,,,,,,,,%%,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,,P,,,,,,%#',
        '##############################################################',
      },
      intro = { say = {
        'There you are! At least, I think so. Glim shines now, but the beam is a smear. The *lens* is out of focus.',
        'Nobody can see the best spot for it. We can only feel which way is better. Same as walking home in this fog.',
      } },
      things = {
        ['<'] = { exit = 'neuron.lamp', g = '←' },
        ['>'] = { exit = 'neuron.gallery' },
        W = { npc = 'neuron_wick', talk = {
          { when = { no = 'neuron.fog' }, say = 'Try it with your feet first: the `?` over there. Always down, never mind the view.' },
          { when = { no = 'neuron.valley' }, say = 'Now let the lens do the walking. The other `?`. Its valley is made of blur.' },
          { say = 'Sharp as a pin! You walked down a hill you could not see. The big models learn just so, on hills with billions of directions.' },
        } },
        E = { npc = 'neuron_shy', when = { no = 'neuron.valley' }, off = { g = 'o', hl = 'VimsyBlue', say = 'Another footprint. This one is pointing at the Gallery.' }, talk = {
          { when = { no = 'neuron.fog' }, say = '(A small grey hill that was not there a moment ago. It has ears. They fold themselves away.)' },
          { say = '(The hill speaks, very low.) I know this path. 214 steps. I know every path. But I have never been on a *new* one. Is it nice?' },
        } },
        ['1'] = { spot = 'neuron.fog', who = 'neuron_wick' },
        ['2'] = { spot = 'neuron.valley', who = 'neuron_wick', say = 'One knob, `x`. Turn it wrong and the light is a smear, turn it right and it is a needle. *How* wrong is a number, and we want that number low.' },
        P = { sign = 'A bench, facing a wall of fog. *For everyone who sat here and waited for the view. It is a nice wall.*' },
        ['|'] = { gate = 'neuron.valley', who = 'neuron_wick', say = 'Not up there with a blurry lamp. It makes the gulls seasick. The second `?`, please.' },
      },
    },
    {
      id = 'neuron.gallery', name = 'The Gallery', who = 'neuron_wick',
      tip = 'The railing looks out to sea. So does the elephant.',
      map = {
        '################################################################',
        '#       *         H~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~#',
        '#                 H~~~~~~~~~~~~~~~~~~~~~~m5~~~6~~~~~~~~~~~~~~~~#',
        '#    GG      2    H~~~~~~~~~~~~~~~~~~~~~~m57~~5~~~~~~~~~~~~~~~~#',
        '<    GG           HYYYYYYYYYYYYYYYYYYYYY~m55655~~~~~~~~~~~~~~~~#',
        '#    GG           HYYYYYYYYYYYYYYYYYYYYY~m6~~~5~~~~~~~~~~~~~~~~#',
        '#           E     H~~~~~~~~~~~~~~~~~~~~~~m5~~75~~~~~~~~~~~~~~~~#',
        '#   W          1  H~~~~~~~~~~~~~~~~~~~~~~m~~~~~~~~~~~~~~~~~~~~~#',
        '#                 H~~~~~~~~~~~~~~~~~~ttttttttttt~~~~~~~~~~~~~~~#',
        '#         $    *  H~~~~~~~~~~~~~~~~~~~ttttttttt~~~~~~~~~~~~~~~~#',
        '################################################################',
      },
      intro = { say = {
        'The Gallery, {{name}}. Top of the light. And there is an *elephant* on it. I have kept this place for thirty years. Was it always here?',
        'It knows every boat that ever came by. Every one! I asked it to do the lamp\'s job, and it went quiet. Do talk to it. Gently.',
      } },
      things = {
        ['<'] = { exit = 'neuron.downs', g = '←' },
        H = { g = '║', kind = 'wall', hl = 'VimsyOrange' },
        G = { g = '█', kind = 'wall', hl = 'VimsyGold', say = '(Glim, from inside the glass:) `+-.-+`, `++.++`, `+-.-+`. I say it to myself, so it does not slip out.', when = 'neuron.boss', off = { g = '█', kind = 'wall', hl = 'VimsyGold', say = '(Glim, from inside the glass:) I can see so *far* now! What am I looking at?' } },
        Y = { g = '░', kind = 'wall', hl = 'VimsyGold', when = 'neuron.boss', off = { g = ' ', kind = 'water', hl = 'VimsyWater' } },
        ['5'] = { g = '█', kind = 'wall', hl = 'VimsyPink' },
        ['6'] = { g = '█', kind = 'wall', hl = 'VimsyPink', when = 'neuron.boss', off = { g = ' ', kind = 'water', hl = 'VimsyWater' } },
        ['7'] = { g = ' ', kind = 'water', hl = 'VimsyWater', when = 'neuron.boss', off = { g = '█', kind = 'wall', hl = 'VimsyPink' } },
        m = { g = '│', kind = 'wall' },
        t = { g = '▀', kind = 'wall', hl = 'VimsyOrange' },
        E = { npc = 'neuron_epoch', talk = {
          { when = { no = 'neuron.exam' }, say = {
            'You found me. I am *Epoch*. I remember every boat I ever saw. The lamp has a few small numbers, and Marlow is prouder of the *lamp*.',
            'Could we both sit an exam? A fair one? It is at the `?` just up there. I have been revising since 1987.',
          } },
          { when = { no = 'neuron.heart' }, start = 'neuron.heart', say = 'None. None of the new ones. I looked them up, and they were not *there*. What does the lamp do that I do not? May I ask you some things?' },
          { when = { no = 'neuron.boss' }, say = 'So one does not need to remember every boat. Only what makes them different. There is one out there now, {{name}}. I have not seen it before.' },
          { when = { no = 'neuron.home' }, flag = 'neuron.home', say = 'A new boat, and it is coming *home*. I could walk down to meet it. On a path I do not know! Would you... go beside me? I brought peanuts.' },
          { say = 'I shall not learn this walk by heart. I shall only remember that it was good.' },
        } },
        W = { npc = 'neuron_wick', talk = {
          { when = { no = 'neuron.exam' }, say = 'I have set an exam, at the `?`. The elephant against the lamp. I am not taking bets. Well, one bet.' },
          { when = { no = 'neuron.heart' }, say = 'Talk to the elephant first, would you? I only have a biscuit, and it is looking at me.' },
          { when = { no = 'neuron.boss' }, say = 'A boat flies an `H` when it is coming *home*, and an `X` when it is in *danger*. That one is so smudged that I cannot tell. Glim will have to. The last `?`.' },
          { say = 'Ninety pages of rules, {{name}}. I am going to fold boats out of them.' },
        } },
        ['2'] = { spot = 'neuron.exam', who = 'neuron_wick', say = 'Twelve things that came by, boats and otherwise. Do not show them all twelve! Eight to learn from, four for the exam. No peeking.' },
        ['1'] = { spot = 'neuron.boss', when = 'neuron.heart', who = 'neuron_glim', say = 'Two flags to learn from, 25 squares each. Then a smudge that nobody has shown me. Marlow gave me a fresh neuron for it, all 0. I am a little nervous.' },
        ['$'] = { chest = { xp = 10 }, when = 'neuron.boss', say = 'A tin of peanuts with a bow on it. *For {{name}}. I counted them, and then I decided to forget.*' },
      },
    },
  },
  challenges = {
    {
      id = 'neuron.rules', type = 'quiz', name = 'Rules or Examples?', who = 'neuron_wick', gems = { 'neuron.ml' },
      qs = {
        { ask = 'Two ways to make a program that spots boats. Which one is *machine learning*?',
          options = { 'Write a longer and longer list of rules', 'Run the rules on a faster machine', 'Show it boats and not-boats, let it adjust itself' }, answer = 3,
          why = 'In an ordinary program a person writes the rule. In machine learning a person brings *examples*, and the program finds numbers that fit them.' },
        { ask = 'For which of these jobs would you rather have examples than rules?',
          options = { 'Adding up a shopping bill', 'Reading handwriting', 'Turning metres into feet', 'Sorting names by letter' }, answer = 2,
          why = 'The other three have short, exact rules. But try writing down what every hand-drawn 7 looks like! When we can *do* a thing and cannot *say* how, examples win.' },
        { ask = 'All the boats we show the lamp are red. Then a blue one comes. What could go wrong?',
          options = { 'It may think that boats must be red', 'Nothing: a boat is a boat', 'It will turn blue' }, answer = 1,
          why = 'It learns from what it is shown, and nothing else. If red always goes with boat, red *is* a good clue, as far as it can tell. Lopsided examples make a lopsided lamp.' },
      },
    },
    {
      id = 'neuron.near', type = 'code', name = 'The Nearest Shell', who = 'neuron_wick', gems = { 'neuron.near' },
      brief = 'A shell we know is a list: length, ridges, name.\n\n  [9, 2, "conch"]\n\nWhat is a new one? Most likely the same as its *nearest neighbour*. The `gap` is how much the lengths differ, plus the ridges. (`abs(-3)` is 3: no minus.)\n\nWalk along the shells. Is this gap smaller than the `best` so far? Then keep the gap, and keep the name.',
      start = {
        'def nearest(known, size, ridges):',
        '    best = 999',
        '    name = "?"',
        '    for s in known:',
        '        gap = abs(s[0] - size)',
        '        gap += abs(s[1] - ridges)',
        '        # smaller than best? keep it',
        '    return name',
        'shells = [[5, 1, "whelk"],',
        '    [9, 2, "conch"], [3, 8, "cockle"]]',
        'print(nearest(shells, 8, 3))',
      },
      solution = {
        'def nearest(known, size, ridges):',
        '    best = 999',
        '    name = "?"',
        '    for s in known:',
        '        gap = abs(s[0] - size)',
        '        gap += abs(s[1] - ridges)',
        '        if gap < best:',
        '            best = gap',
        '            name = s[2]',
        '    return name',
        'shells = [[5, 1, "whelk"],',
        '    [9, 2, "conch"], [3, 8, "cockle"]]',
        'print(nearest(shells, 8, 3))',
      },
      check = { kind = 'call', fn = 'nearest', cases = {
        { '[[5, 1, "whelk"], [9, 2, "conch"], [3, 8, "cockle"]], 8, 3', '"conch"' },
        { '[[5, 1, "whelk"], [9, 2, "conch"], [3, 8, "cockle"]], 4, 7', '"cockle"' },
        { '[[5, 1, "whelk"], [9, 2, "conch"], [3, 8, "cockle"]], 5, 0', '"whelk"' },
        { '[[1, 1, "winkle"]], 40, 40', '"winkle"' },
        { '[[4, 4, "whelk"], [6, 4, "conch"]], 5, 4', '"whelk"' },
      } },
      hints = {
        'By hand, for 8 long and 3 ridges. The whelk: 3 + 2 is a gap of 5. The conch: 1 + 1 is 2. The cockle: 5 + 5 is 10. Smallest gap: conch.',
        'Under the `gap` lines, still inside the loop: `if gap < best:`. Two things happen in it: `best` becomes `gap`, and `name` becomes `s[2]`.',
        'In place of the comment:\n          if gap < best:\n              best = gap\n              name = s[2]',
      },
    },
    {
      id = 'neuron.label', type = 'edit', name = 'Lessons for a Lamp', who = 'neuron_wick', must = { '.' }, gems = { 'neuron.label' },
      brief = 'Each line is an example: *near*, *calling*, and after the `=` the answer. That answer is called a *label*. Put a 1 where the lamp should shine: a boat is near, *or* it calls, or both. Else a 0.\n`A` writes at the end of the line. When the next line wants the same, `j` and `.` do it again.',
      start = { 'near call', ' 0    0  =', ' 0    1  =', ' 1    0  =', ' 1    1  =' },
      goal = { 'near call', ' 0    0  = 0', ' 0    1  = 1', ' 1    0  = 1', ' 1    1  = 1' },
      solve = 'jA 0<Esc>jA 1<Esc>j.j.',
      hints = {
        'Only the first example gets a 0: no boat near, nobody calling. There is a space before the number.',
        'From the top: `j`, then `A`, a space, `0`, `Esc`. The next line the same way with `1`.',
        'All of it: `j` `A` space 0 `Esc`, `j` `A` space 1 `Esc`, `j` `.` `j` `.`',
      },
    },
    {
      id = 'neuron.fire', type = 'code', name = 'One Small Neuron', who = 'neuron_glim', gems = { 'neuron.neuron', 'neuron.bias' },
      brief = 'A *neuron* has a *weight* for each thing it notices: how much that counts. It multiplies, adds up, and says 1 if the total is above 0.\n\n  x = [1, 0, 1]\n  w = [-1, 2, 2]\n  1*-1 + 0*2 + 1*2 = 1\n\nAbove 0: shine! `x` is [always 1, near, calling]. The first is there every time, so its weight -1 means: no, unless I notice something.\n\n`int(True)` is 1.',
      start = {
        'def fire(x, w):',
        '    total = 0',
        '    # for each place i:',
        '    # add x[i] times w[i]',
        '    return int(total > 0)',
        'print(fire([1, 0, 1], [-1, 2, 2]))',
      },
      solution = {
        'def fire(x, w):',
        '    total = 0',
        '    for i in range(len(x)):',
        '        total += x[i] * w[i]',
        '    return int(total > 0)',
        'print(fire([1, 0, 1], [-1, 2, 2]))',
      },
      check = { kind = 'call', fn = 'fire', cases = {
        { '[1, 0, 1], [-1, 2, 2]', '1' },
        { '[1, 0, 0], [-1, 2, 2]', '0' },
        { '[1, 1, 1], [-3, 2, 2]', '1' },
        { '[1, 1, 0], [-3, 2, 2]', '0' },
              { '[1, 1, 0], [-1, 2, 2]', '1' }, { '[1, 1, 0], [-2, 2, 2]', '0' },
      } },
      hints = {
        'You need the *place*, since both lists are read at the same place. `for i in range(len(x)):` gives 0, 1, 2.',
        'Inside the loop: `x[i] * w[i]` is what this one thing adds. It goes onto `total` with `+=`.',
        'In place of the comments:\n      for i in range(len(x)):\n          total += x[i] * w[i]',
      },
    },
    {
      id = 'neuron.nudge', type = 'code', name = 'Wrong, but Less So', who = 'neuron_glim', gems = { 'neuron.perceptron', 'neuron.epoch' },
      brief = 'Glim guesses, and `miss` says how wrong it was: 1 is "say yes sooner", -1 is "say no sooner", 0 is "well done".\n\nThen *nudge*: each weight moves by `miss * x[i]`. What was 0 took no part, so it stays.\n\n  x = [1, 0, 1], miss = 1\n  w: [0, 0, 0]\n  becomes [1, 0, 1]\n\n`for x, want in table` takes each pair apart. One pass over them all is an *epoch*.',
      start = {
        'def fire(x, w):',
        '    total = x[0] * w[0] + x[1] * w[1]',
        '    total += x[2] * w[2]',
        '    return int(total > 0)',
        'def learn(table):',
        '    w = [0, 0, 0]',
        '    for epoch in range(20):',
        '        for x, want in table:',
        '            miss = want - fire(x, w)',
        '            # nudge every weight',
        '    return w',
        'print(learn([[[1, 0, 1], 1]]))',
      },
      solution = {
        'def fire(x, w):',
        '    total = x[0] * w[0] + x[1] * w[1]',
        '    total += x[2] * w[2]',
        '    return int(total > 0)',
        'def learn(table):',
        '    w = [0, 0, 0]',
        '    for epoch in range(20):',
        '        for x, want in table:',
        '            miss = want - fire(x, w)',
        '            for i in range(len(w)):',
        '                w[i] += miss * x[i]',
        '    return w',
        'print(learn([[[1, 0, 1], 1]]))',
      },
      check = {
        { kind = 'expr', say = 'near or calling', cases = { { '(lambda w: [fire([1, a, b], w) for a in (0, 1) for b in (0, 1)])(learn([[[1, 0, 0], 0], [[1, 0, 1], 1], [[1, 1, 0], 1], [[1, 1, 1], 1]]))', '[0, 1, 1, 1]' } } },
        { kind = 'expr', say = 'near and calling', cases = { { '(lambda w: [fire([1, a, b], w) for a in (0, 1) for b in (0, 1)])(learn([[[1, 0, 0], 0], [[1, 0, 1], 0], [[1, 1, 0], 0], [[1, 1, 1], 1]]))', '[0, 0, 0, 1]' } } },
      },
      hints = {
        'There are three weights, so this is one more loop, inside the loop over the table: `for i in range(len(w)):`.',
        'Inside it, one line: `w[i]` goes up by `miss * x[i]`. If `miss` is -1, it goes down by itself.',
        'In place of the comment:\n              for i in range(len(w)):\n                  w[i] += miss * x[i]',
      },
    },
    {
      id = 'neuron.fog', type = 'trial', name = 'Down Through the Fog', keys = { 'h', 'j', 'k', 'l' }, counts = true, need = 'all', who = 'neuron_wick', gems = { 'neuron.local' },
      brief = {
        'Every number is a *height*. In the fog you only feel the numbers beside you. So: never up, and down whenever you can, until nothing is lower.',
        'Take the lanterns `◆` on the way, and stop at the `★` in the valley. Counts such as `4l` make it short. Mind the dip round the 3 at the top: that is *a* bottom, not *the* bottom.',
      },
      hints = {
        'The first lantern is 3 down and 1 along. After that the way bends right.',
        'From each lantern to the next, count the difference: first the rows, then the columns.',
        'All of it: `3j` `l`, `j` `7l`, `2j` `4l`, `j` `7l`.',
      },
      map = {
        '^^^^^^^^^^^^^^^^^^^^^^^^^^',
        '^9@9999999988876555677777^',
        '^999999888877765434566666^',
        '^999988877776666555555555^',
        '^99*887776666555544444444^',
        '^988877666*55444443333333^',
        '^888776665554443332222222^',
        '^8877766555443*3222111112^',
        '^88776665544433222111&111^',
        '^887776655544333222111112^',
        '^^^^^^^^^^^^^^^^^^^^^^^^^^',
      },
    },
    {
      id = 'neuron.valley', type = 'code', name = 'The Ball in the Valley', who = 'neuron_wick', gems = { 'neuron.gradient', 'neuron.rate' },
      brief = '`blur(x)` says how bad the light is with the knob at `x`. Which way is better? Feel both sides: `slope` is how steeply the blur rises to the right.\n\nSo go *against* it. Slope 8? Go left. Slope -8? Go right. Not all the way, a quarter of it:\n\n  new x = x - slope / 4\n\nSteep: big steps. Nearly flat: tiny ones. This is *gradient descent*. Watch the ball.',
      start = {
        'def blur(x):',
        '    return (x - 20) ** 2',
        'def step(x):',
        '    slope = (blur(x+1) - blur(x-1)) / 2',
        '    # go against the slope',
        '    return x',
        '# "ab" * 2 is "abab"',
        'x = 0',
        'for n in range(7):',
        '    print("." * int(x) + "o")',
        '    x = step(x)',
        'print("=" * 20 + "V")',
      },
      solution = {
        'def blur(x):',
        '    return (x - 20) ** 2',
        'def step(x):',
        '    slope = (blur(x+1) - blur(x-1)) / 2',
        '    return x - slope / 4',
        '# "ab" * 2 is "abab"',
        'x = 0',
        'for n in range(7):',
        '    print("." * int(x) + "o")',
        '    x = step(x)',
        'print("=" * 20 + "V")',
      },
      check = {
        { kind = 'call', fn = 'step', cases = { { '0', '10' }, { '10', '15' }, { '40', '30' }, { '20', '20' }, { '19', '19.5' } } },
        { kind = 'has', want = { '...............o\n', '...................o\n', '====================V' }, say = 'the ball rolls to the V' },
      },
      hints = {
        'By hand, at 0: `blur(1)` is 361 and `blur(-1)` is 441. The difference is -80, halved -40. A quarter of that is -10, and 0 minus -10 is 10.',
        'Only the `return` has to change. It gives back `x` with a quarter of the slope taken off.',
        'In place of the comment and the line below it:\n      return x - slope / 4',
      },
    },
    {
      id = 'neuron.exam', type = 'shell', name = 'A Fair Exam', who = 'neuron_wick', needs = { 'python3' }, gems = { 'neuron.test' },
      brief = 'Each line of `boats.txt` is a thing at sea: sail, light, feathers, horns, then 1 for a boat, then its name. `exam.py` lets a pupil learn from one file and tests it on both.',
      files = { ['exam.py'] = EXAM, ['boats.txt'] = BOATS },
      goals = {
        { say = 'Read the list: `cat boats.txt`', ran = '^cat%s+boats%.txt' },
        { say = 'Put the first 8 lines in `train.txt`, with `head -n 8` and `>`', sh = 'head -n 8 boats.txt | cmp -s - train.txt' },
        { say = 'And the last 4 in `test.txt`, with `tail -n 4`', sh = 'tail -n 4 boats.txt | cmp -s - test.txt' },
        { say = '`python3 exam.py elephant train.txt test.txt`', ran = '^python3%s+exam%.py%s+elephant%s+train%.txt%s+test%.txt' },
        { say = 'How many of the 4 new ones did it get right? `answer` it', answer = '0' },
        { say = 'The same exam for the `lamp`', ran = '^python3%s+exam%.py%s+lamp%s+train%.txt%s+test%.txt' },
        { say = 'Which clue has the largest weight? `answer` its name', answer = 'sail' },
      },
      solve = {
        'cat boats.txt', 'head -n 8 boats.txt > train.txt', 'tail -n 4 boats.txt > test.txt',
        'python3 exam.py elephant train.txt test.txt', 'answer 0', 'python3 exam.py lamp train.txt test.txt', 'answer sail',
      },
      hints = {
        'cat prints a file:  cat boats.txt',
        'head gives the first lines, and > puts them in a file:  head -n 8 boats.txt > train.txt   The last lines come from tail:  tail -n 4 boats.txt > test.txt',
        'The elephant goes first:  python3 exam.py elephant train.txt test.txt   Look at the line that starts with test.txt, then hand in the first number:  answer 0',
        'Then the lamp:  python3 exam.py lamp train.txt test.txt   It prints its weights. The largest one belongs to sail:  answer sail',
        'In order:  cat boats.txt   head -n 8 boats.txt > train.txt   tail -n 4 boats.txt > test.txt   python3 exam.py elephant train.txt test.txt   answer 0   python3 exam.py lamp train.txt test.txt   answer sail',
      },
    },
    {
      id = 'neuron.heart', type = 'quiz', name = 'An Elephant Never Forgets', who = 'neuron_epoch', gems = { 'neuron.overfit', 'neuron.model' },
      qs = {
        { ask = '8 of 8 on the ones I had seen, 0 of 4 on the new ones. I learned the list by heart, and nothing about *boats*. What is that called?',
          options = { 'Overfitting', 'Underwater', 'Forgetting', 'A full disk' }, answer = 1,
          why = 'I fitted myself to the examples *too* closely: every scratch of paint, and not what boats have in common. A machine can do that too, if it has room for it.' },
        { ask = 'What if somebody had shown me those last 4 before the exam?',
          options = { 'The exam would be fairer', 'I would understand boats at last', 'Full marks for me, and you would learn nothing' }, answer = 3,
          why = 'Examples kept back are called *test data*. Once they have been used for learning, the test only shows that I have a good memory. You knew that already.' },
        { ask = 'The lens again. What if you take off the *whole* slope, and not a quarter?\n\n  x = 0:  slope -40, x is now 40\n  x = 40: slope 40, x is now ...',
          options = { '20: there faster', '0: it jumps to and fro for ever', '80: it has left the island' }, answer = 2,
          why = '40 minus 40 is 0, and it starts again. The size of the step is the *learning rate*. Too big, and you leap over the valley. Too small, and you are still walking at breakfast.' },
        { ask = 'And a large *language model*, that writes whole letters. What is inside it, once it has learned?',
          options = { 'Every sentence it read, in order', 'A great many weights: numbers', 'Rules about grammar, typed in by experts', 'A very fast librarian' }, answer = 2,
          why = 'Billions of weights, each nudged downhill until the guesses at the next *token* (a word, or a piece of one) got better. No shelf of facts to look things up on. It can still know some lines by heart. I sympathise.' },
      },
    },
    {
      id = 'neuron.boss', type = 'code', name = 'The Flag in the Fog', who = 'neuron_glim', xp = 40, gems = { 'neuron.weights' },
      brief = 'A flag is 25 squares, 5 rows of 5. `fire` adds the weights of the `#` squares.\n\n1. Learn: 5 epochs over\n  [[H, 1], [X, 0]]\nwith `miss` as before. Where the flag has a `#`, add `miss` to that weight.\n2. Draw `w`, 5 rows of 5: `+` above 0, `-` below 0, else `.`\nSquare: `w[r * 5 + c]`\n3. Does `FOG` fire? Print `HOME`, else `DANGER`.',
      start = {
        'H = "#...##...#######...##...#"',
        'X = "#...#.#.#...#...#.#.#...#"',
        'FOG = "#....##..###.##....##..##"',
        'def fire(flag, w):',
        '    total = 0',
        '    for i in range(25):',
        '        if flag[i] == "#":',
        '            total += w[i]',
        '    return int(total > 0)',
        'w = [0] * 25  # 25 zeros',
        '# 1. learn',
        '# 2. draw  3. read FOG',
      },
      solution = {
        'H = "#...##...#######...##...#"',
        'X = "#...#.#.#...#...#.#.#...#"',
        'FOG = "#....##..###.##....##..##"',
        'def fire(flag, w):',
        '    total = 0',
        '    for i in range(25):',
        '        if flag[i] == "#":',
        '            total += w[i]',
        '    return int(total > 0)',
        'w = [0] * 25  # 25 zeros',
        'for epoch in range(5):',
        '    for flag, want in [[H, 1], [X, 0]]:',
        '        miss = want - fire(flag, w)',
        '        for i in range(25):',
        '            if flag[i] == "#":',
        '                w[i] += miss',
        'for r in range(5):',
        '    row = ""',
        '    for c in range(5):',
        '        n = w[r * 5 + c]',
        '        if n > 0:',
        '            row += "+"',
        '        elif n < 0:',
        '            row += "-"',
        '        else:',
        '            row += "."',
        '    print(row)',
        'if fire(FOG, w) == 1:',
        '    print("HOME")',
        'else:',
        '    print("DANGER")',
      },
      check = {
        { kind = 'expr', say = 'it knows H from X', cases = { { '[fire(H, w), fire(X, w)]', '[1, 0]' } } },
        { kind = 'expr', say = 'and two smudges you have not seen', cases = { { '[fire("#...##...###.##.....#...#", w), fire("#.....#.#...#....#.#....#", w)]', '[1, 0]' } } },
        { kind = 'has', want = '.....\n+-.-+\n++.++\n+-.-+\n.....\n', say = 'what it learned, drawn' },
        { kind = 'expr', say = 'it reads the smudge', cases = { { 'fire(FOG, w)', '1' } } },
        { kind = 'again', say = 'HOME for an H, DANGER for an X', cases = {
    { set = { H = '"#...#.#.#...#...#.#.#...#"', X = '"#...##...#######...##...#"' }, want = '.....\n-+.+-\n--.--\n-+.+-\n.....', has = true },
    { set = { FOG = 'H' }, want = 'HOME', ends = true }, { set = { FOG = 'X' }, want = 'DANGER', ends = true } } },
      },
      hints = {
        'Learning is the program from the Lamp Room again: a loop over epochs, in it `for flag, want in [[H, 1], [X, 0]]:`, in that `miss = want - fire(flag, w)`, and then a loop over the 25 squares with an `if flag[i] == "#":`.',
        'Drawing: for each `r`, start with `row = ""`. For each `c`, look at `w[r * 5 + c]` and add one sign to `row`. After the 5 signs, `print(row)`.',
        'First the learning, at the left edge:\n  for epoch in range(5):\n      for flag, want in [[H, 1], [X, 0]]:\n          miss = want - fire(flag, w)\n          for i in range(25):\n              if flag[i] == "#":\n                  w[i] += miss',
        'Then the drawing and the answer:\n  for r in range(5):\n      row = ""\n      for c in range(5):\n          n = w[r * 5 + c]\n          if n > 0:\n              row += "+"\n          elif n < 0:\n              row += "-"\n          else:\n              row += "."\n      print(row)\n  if fire(FOG, w) == 1:\n      print("HOME")\n  else:\n      print("DANGER")',
      },
    },
  },
  gems = {
    { id = 'neuron.ml', cat = 'cs', t = 'Machine learning', q = 'How does machine learning differ from ordinary programming?', a = 'Ordinarily a person writes the rules. In machine learning a person brings *examples*, and the program adjusts its own numbers until they fit.' },
    { id = 'neuron.near', cat = 'cs', t = 'Nearest neighbour', q = 'How does the *nearest neighbour* method decide what a new thing is?', a = 'It measures the gap to every example it knows, and gives the new thing the label of the closest one.' },
    { id = 'neuron.label', cat = 'cs', t = 'Labelled data', q = 'In machine learning, what is a *label*?', a = 'The right answer that comes with an example, such as "boat" with a picture of a boat. The program learns by comparing its guess with it.' },
    { id = 'neuron.neuron', cat = 'cs', t = 'An artificial neuron', q = 'What does an artificial neuron work out?', a = 'It multiplies each input by a *weight* and adds it all up. The simplest kind then says 1 if the total is above 0, else 0.' },
    { id = 'neuron.bias', cat = 'cs', t = 'Bias of a neuron', q = 'What is the *bias* of an artificial neuron?', a = 'A number added whatever the inputs are: the weight of an input that is always 1. It sets how easily the neuron says yes.' },
    { id = 'neuron.perceptron', cat = 'cs', t = 'The perceptron rule', q = 'How does a perceptron, a single neuron, learn from a mistake?', a = 'Each weight moves by `(wanted - guess) * input`. A right guess changes nothing, and an input of 0 leaves its weight alone.' },
    { id = 'neuron.epoch', cat = 'cs', t = 'Epoch', q = 'In machine learning, what is an *epoch*?', a = 'One pass over all the training examples. Learning usually takes many.' },
    { id = 'neuron.xor', cat = 'cs', t = 'What one neuron cannot do', q = 'Name a simple rule of two inputs that a single neuron cannot learn.', a = '"One or the other, but not both", called *xor*. Neurons in layers can learn it.' },
    { id = 'neuron.local', cat = 'cs', t = 'Local minimum', q = 'What is a *local minimum*?', a = 'A dip where every small step goes up, though there is a deeper valley elsewhere. Always walking downhill can get stuck in one.' },
    { id = 'neuron.gradient', cat = 'cs', t = 'Gradient descent', q = 'How does *gradient descent* find a good value for a number?', a = 'It measures the slope of the error at that spot and takes a step against it, downhill, again and again.' },
    { id = 'neuron.rate', cat = 'cs', t = 'Learning rate', q = 'What goes wrong if the *learning rate* is too big, or too small?', a = 'It is the size of the steps downhill. Too big: you leap over the valley and may never settle. Too small: it takes ages.' },
    { id = 'neuron.overfit', cat = 'cs', t = 'Overfitting', q = 'What is *overfitting*?', a = 'Learning the examples by heart, quirks and all, instead of what they have in common. Such a model does well on them and badly on anything new.' },
    { id = 'neuron.test', cat = 'cs', t = 'Test data', q = 'Why keep some examples back when you train a model?', a = 'To test it on things it has never seen. That shows whether it learned something, or only has a good memory.' },
    { id = 'neuron.model', cat = 'cs', t = 'Inside a language model', q = 'What does a large language model consist of, once it is trained?', a = 'Billions of numbers called *weights*, nudged until they predicted the next *token* (a word or a piece of one) well. Not a list of facts to look up.' },
    { id = 'neuron.weights', cat = 'cs', t = 'Reading the weights', q = 'A neuron learned to tell two pictures apart. What does a weight of 0 for one square mean?', a = 'That the square does not help to tell them apart, for instance because it is the same in both.' },
  },
}
