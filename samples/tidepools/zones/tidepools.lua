-- The Tidepools: the island the Boatyard teaches installing with. Its missions make a git repository from
-- this folder: first without the lines between the update markers, then with them, for `git pull` to fetch.
-- The Tidepools, by Origin the heron. One file: that is the whole island.
return {
  id = 'tidepools', name = 'The Tidepools',
  about = 'The Tidepools. Small pools the tide left behind, with a small puzzle in each. Somebody wrote this whole island in *one text file*, and `git clone` carried it to your computer.',
  intro = 'You sailed here on a `git clone`, {{name}}! Everything on this island came out of one text file: the sign, the desks, even what I am saying now. Somebody wrote it, and git brought it to you.',
  challenges = {
    {
      id = 'tidepools.tide', type = 'quiz', name = 'Low Tide',
      qs = {
        { ask = 'The tide is out, and it left three pools:\n\n  pools = ["crab", "limpet", "starfish"]\n\nWhat is `pools[0]`?',
          options = { '"crab"', '"limpet"', '"starfish"', 'An error: nothing lives at 0' }, answer = 1,
          why = 'Counting starts at 0, so `pools[0]` is the first one.' },
        { ask = 'How many times does this say splash?\n\n  for p in pools:\n      print("splash")',
          options = { 'Once', 'Three times: once for each pool', 'For ever' }, answer = 2,
          why = 'A `for` loop runs its indented lines once for every item in the list.' },
      },
    },
    {
      id = 'tidepools.crab', type = 'edit', name = 'The Hermit Crab',
      brief = 'A hermit crab has outgrown its shell. Move it somewhere better:\nline 1: `fw` hops onto *whelk*, and `cw` changes the word.\nlines 2 and 3: `ci"` changes what is inside the quotes.',
      start = { 'home = "whelk shell"', 'size = "small"', 'mood = "cramped"' },
      goal = { 'home = "conch shell"', 'size = "roomy"', 'mood = "happy"' },
      solve = 'fwcwconch<Esc>jci"roomy<Esc>jci"happy<Esc>',
      hints = {
        'Line 1: `fw` jumps to the first *w* on the line. Then `cw`, type `conch`, and `Esc`.',
        'Line 2: `j` to go down. `ci"` empties the quotes and lets you type: `roomy`, then `Esc`.',
        'All of it: `fw` `cw` conch `Esc`, `j` `ci"` roomy `Esc`, `j` `ci"` happy `Esc`.',
      },
    },
    {
      id = 'tidepools.count', type = 'code', name = 'Counting Starfish', gems = { 'tidepools.tally' },
      brief = 'How many starfish are in a pool?\n\n  stars(["eel", "starfish"])\n  gives 1\n\nThe counter is there, and so is the answer line. The middle is yours: look at each thing in the pool, and add 1 when it is a `"starfish"`.',
      start = {
        'def stars(pool):',
        '    count = 0',
        '    # look at each thing in the pool',
        '    return count',
      },
      solution = {
        'def stars(pool):',
        '    count = 0',
        '    for thing in pool:',
        '        if thing == "starfish":',
        '            count += 1',
        '    return count',
      },
      check = { kind = 'call', fn = 'stars', cases = { { '["eel", "starfish"]', '1' }, { '["starfish", "eel", "starfish"]', '2' }, { '["crab"]', '0' }, { '[]', '0' } } },
      hints = {
        'A loop visits every thing: `for thing in pool:`. Under it, an `if` asks whether this one is a starfish.',
        'Inside the `if`, the counter goes up by one: `count += 1`. Mind the indents: each level is 4 spaces deeper.',
        'In place of the comment:\n      for thing in pool:\n          if thing == "starfish":\n              count += 1',
      },
    },
    -- >>> update
    {
      id = 'tidepools.limpet', type = 'code', name = 'The Limpet', gems = { 'tidepools.walk' },
      brief = 'A limpet goes for a walk at high tide and must be back on its own spot by low tide.\n\n`moves` is its walk: `R` is a step right, `L` a step left.\n\n  home("RRLL")\n  gives True\n\nIt can count its steps right already. Teach it left.',
      start = {
        'def home(moves):',
        '    spot = 0',
        '    for m in moves:',
        '        if m == "R":',
        '            spot += 1',
        '        # and a step to the left?',
        '    return spot == 0',
      },
      solution = {
        'def home(moves):',
        '    spot = 0',
        '    for m in moves:',
        '        if m == "R":',
        '            spot += 1',
        '        else:',
        '            spot -= 1',
        '    return spot == 0',
      },
      check = { kind = 'call', fn = 'home', cases = { { '"RRLL"', 'True' }, { '"RLR"', 'False' }, { '"LR"', 'True' }, { '"L"', 'False' }, { '""', 'True' } } },
      hints = {
        'Walk `"RRLL"` with a finger: `spot` should go 1, 2, 1, 0. Right now the two `L` steps do nothing.',
        'An `else:` under the `if` catches every step that is not `R`. There, `spot -= 1`.',
        'In place of the comment:\n      else:\n          spot -= 1',
      },
    },
    -- <<< update
  },
  gems = {
    { id = 'tidepools.tally', cat = 'python', t = 'counting matches', q = 'In Python, how do you count the items of a list that match something?', a = 'Start a counter at 0, loop over the list, and add 1 inside an `if`:\n`for x in items:`\n`    if x == "starfish":`\n`        count += 1`' },
    -- >>> update
    { id = 'tidepools.walk', cat = 'python', t = 'loop over a text', q = 'In Python, what does `for m in "RL":` loop over?', a = 'The letters of the text, one at a time: first `"R"`, then `"L"`.' },
    -- <<< update
  },
}
