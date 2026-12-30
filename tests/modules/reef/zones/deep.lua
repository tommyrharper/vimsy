-- A module zone with rooms of its own, shut until the reef's first desk is done.
return {
  id = 'deep', n = 2, name = 'Test Deep', start = 'deep.a', needs = { 'reef.code', 'Finish Reef Code first' },
  cast = { deep_eel = { name = 'An eel', glyph = 'e', art = { [[ ~~o> ]] } } },
  goals = {
    { 'deep.trial', 'Talk to the eel' },
    { 'seen:deep.b', 'Swim on' },
    { 'deep.quiz', 'The last desk' },
  },
  rooms = {
    {
      id = 'deep.a', name = 'Deep A', who = 'deep_eel',
      map = {
        '~~~~~~~~~~~~',
        '<@   E    >~',
        '~         ~~',
        '~~~~~~~~~~~~',
      },
      intro = { say = 'Glub.' },
      things = {
        ['<'] = { exit = 'back', g = '←' },
        ['>'] = { exit = 'deep.b' },
        E = { npc = 'deep_eel', talk = { { when = { no = 'deep.trial' }, start = 'deep.trial', say = 'Swim for me.' }, { say = 'Well swum.' } } },
      },
    },
    {
      id = 'deep.b', name = 'Deep B',
      map = {
        '~~~~~~~~~~~~',
        '<   1  $   ~',
        '~         ~~',
        '~~~~~~~~~~~~',
      },
      things = {
        ['<'] = { exit = 'deep.a', g = '←' },
        ['1'] = { spot = 'deep.quiz' },
        ['$'] = { chest = { xp = 5, gems = { 'deep.g1' } } },
      },
    },
  },
  challenges = {
    { id = 'deep.trial', type = 'trial', name = 'Deep Swim', keys = { 'h', 'l' }, brief = 'Swim across.',
      map = {
        '~~~~~~~~~',
        '~@     &~',
        '~~~~~~~~~',
      } },
    { id = 'deep.quiz', type = 'quiz', name = 'Deep Quiz', ask = 'Deep?', options = { 'no', 'yes' }, answer = 2 },
  },
  gems = { { id = 'deep.g1', cat = 'cs', t = 'Deep', q = 'How deep?', a = 'Very.' } },
}
