-- Loads, then breaks while it is played: a room that cannot be drawn, challenges that cannot start.
return {
  id = 'wreck', name = 'Test Wreck', start = 'wreck.a',
  rooms = {
    { id = 'wreck.a', name = 'Wreck A', map = { '<@ 1 2 >' },
      things = { ['<'] = { exit = 'back' }, ['>'] = { exit = 'wreck.b' }, ['1'] = { spot = 'wreck.quiz' }, ['2'] = { spot = 'wreck.trial' } } },
    { id = 'wreck.b', name = 'Wreck B', map = { '<@    ', '~~' }, things = { ['<'] = { exit = 'wreck.a' } } },
  },
  challenges = {
    { id = 'wreck.quiz', type = 'quiz', name = 'No Options', ask = 'What?' },
    { id = 'wreck.trial', type = 'trial', name = 'Ragged', keys = { 'h' }, map = { '@    &', '~~' } },
  },
}
