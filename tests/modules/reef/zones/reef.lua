-- A module with no rooms: the game builds its hall, here with two rows of desks.
local challenges = {
  { id = 'reef.code', type = 'code', name = 'Reef Code', brief = 'Print `7`.', start = { '' },
    check = { kind = 'stdout', want = '7\n' }, solution = { 'print(7)' }, hints = { 'Use print.' }, gems = { 'reef.g1' } },
  { id = 'reef.edit', type = 'edit', name = 'Reef Edit', brief = 'Delete the `x`.',
    start = { 'rexef' }, goal = { 'reef' }, solve = 'llx' },
  -- What the module brought is at $VIMSY_MODULE.
  { id = 'reef.shell', type = 'shell', name = 'Reef Shell', brief = 'Read what the module brought.',
    setup = 'cp "$VIMSY_MODULE/data/note.txt" .',
    goals = { { say = 'Tell me the word in `note.txt`', answer = 'coral' } },
    solve = { 'cat note.txt', 'answer coral' } },
}
for i = 1, 10 do
  challenges[#challenges + 1] = { id = 'reef.q' .. i, type = 'quiz', name = 'Reef Quiz ' .. i,
    ask = 'Pick number *one*.', options = { 'one', 'two' }, answer = 1 }
end
return {
  id = 'reef', name = 'Test Reef', about = 'A reef made for the tests.', intro = 'Welcome to the reef, {{name}}.',
  challenges = challenges,
  gems = { { id = 'reef.g1', cat = 'cs', t = 'Reef', q = 'What is a reef?', a = 'A test.' } },
}
