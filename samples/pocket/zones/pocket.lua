-- Pocket Island: an app of the player's own on their Android phone, built by the Lighthouse's `lighthouse` command.
-- Its missions work in two real folders, ~/pocket-server and ~/pocket-app, and check what is there, not what was
-- typed: a mission left half-way goes on where it stopped.

-- The starter app as a repository, once. The number of the last build is noted, to tell a new one.
local APP = [[
A="$HOME/pocket-app"
cat "$A/.git/lighthouse/build" > before 2>/dev/null || echo 0 > before
if [ ! -e "$A" ]; then
  cp -R "$VIMSY_MODULE/data/app" "$A" && cd "$A" && git init -q && git symbolic-ref HEAD refs/heads/main && git add . &&
    git -c user.name="Pocket Island" -c user.email=pocket@vimsy.example -c commit.gpgsign=false commit -q -m "The starter app"
fi
]]
local NEWER = '[ "$(cat pocket-app/.git/lighthouse/build)" -gt "$(cat "$VIMSY_BOX/before")" ]'
local WORD = { file = 'pocket-app/.git/lighthouse/word' }
local MAIN = 'pocket-app/src/MainActivity.java'

return {
  id = 'pocket', name = 'Pocket Island',
  needs = { 'lighthouse.knock', 'Opens once the Lighthouse knows you' },
  about = 'Pocket Island. Small enough to carry about. Things made here leave in a pocket: *yours*.',
  intro = {
    'Welcome to Pocket Island, {{name}}! Say you study for an exam, and your planner lives in a browser tab. Tabs are easily lost.',
    'An app on your phone is not. So here you make one: *your* app, on *your* Android phone. First a tiny server, then a tiny app, then a countdown.',
    'And at the last desk you get a helper: an AI agent, to bring the planner\'s best parts over. You write the orders. Joey here will show you round.',
  },
  cast = {
    pocket_joey = { name = 'Joey', glyph = 'J', hl = 'VimsyOrange', art = {
      [[  (\_/)  ]],
      [[  ( ..)> ]],
      [[ /(_u_)  ]],
      [[~  ^ ^   ]] } },
  },
  challenges = {
    {
      id = 'pocket.wire', type = 'quiz', name = 'Two Ends of a Wire', who = 'pocket_joey', gems = { 'pocket.json' },
      qs = {
        { ask = 'Hop in! Your planner shows up in a browser tab. The browser *asks* for it. Who answers?',
          options = { 'The browser: it knows everything', 'A server: a program that waits to be asked', 'The tab' }, answer = 2,
          why = 'A server waits, and answers whoever asks. The planner has one, and in a minute so will you.' },
        { ask = 'A server listens at `127.0.0.1`, port 8000. Who can reach it?',
          options = { 'Anybody on the internet', 'Anybody on your Wi-Fi', 'Only programs on that same computer' }, answer = 3,
          why = '`127.0.0.1` always means "this very computer". A good place to practise: no visitors.' },
        { ask = 'A page is for people. An app wants plain facts, and a server might send it this:\n\n  {"days": 42}\n\nIt looks like a Python dict. What is it?',
          options = { 'JSON: facts written down as text', 'HTML with its tags missing', 'An error message' }, answer = 1,
          why = '*JSON* is how programs pass notes. It looks much like a Python dict, and nearly every language can read it.' },
      },
    },
    {
      id = 'pocket.reply', type = 'code', name = 'What Did They Ask For?', who = 'pocket_joey', gems = { 'pocket.get' },
      brief = 'A server\'s whole job: look at the *path*, give the answer.\n\n`.get` looks in a dict, and has a spare answer for when the key is missing:\n\n  ages.get("Bo", "who?")\n\n`json.dumps` turns a dict into JSON text.\n\nGive `/days` its page, then finish `reply`: the page, or `"Not here"`.',
      start = {
        'import json',
        '',
        'PAGES = {',
        '    "/": "Hello!",',
        '    # "/days": {"days": 42} as JSON',
        '}',
        '',
        'def reply(path):',
        '    # the page, or "Not here"',
        '    return ""',
      },
      solution = {
        'import json',
        '',
        'PAGES = {',
        '    "/": "Hello!",',
        '    "/days": json.dumps({"days": 42}),',
        '}',
        '',
        'def reply(path):',
        '    return PAGES.get(path, "Not here")',
      },
      check = { kind = 'call', fn = 'reply', cases = { { '"/"', '"Hello!"' }, { '"/days"', '\'{"days": 42}\'' }, { '"/cats"', '"Not here"' } } },
      hints = {
        'Two lines to write. In the dict, the key is `"/days"` and its value is `json.dumps(...)` with the small dict in the brackets.',
        'In `reply`, hand back what `PAGES.get` finds. Its second value is the spare answer.',
        'In the dict:\n      "/days": json.dumps({"days": 42}),\nand in reply:\n      return PAGES.get(path, "Not here")',
      },
    },
    {
      id = 'pocket.server', type = 'shell', name = 'Hello, Server', who = 'pocket_joey', real = true, free = true, needs = { 'git', 'python3', 'curl' },
      gems = { 'pocket.handler' },
      brief = 'Your real computer, and a real web server. The island\'s `server.py` explains itself line by line, but every line is asleep. Wake them up.',
      goals = {
        { say = 'Make a folder and go in: `mkdir pocket-server`, `cd pocket-server`', cwd = 'pocket-server' },
        { say = 'Fetch the sleeping file: `cp "$VIMSY_MODULE/data/server.py" .`', file = 'pocket-server/server.py' },
        { say = 'Read it and wake its lines: `vim server.py`, then `:wq`',
          sh = 'grep -q "^HTTPServer(" pocket-server/server.py && grep -q "^PAGES = .*Pocket Island" pocket-server/server.py' },
        { say = 'Start it in the background: `python3 server.py &`', ran = '^python3 server%.py *&' },
        { say = '`curl http://127.0.0.1:8000`, then the same with `/days`. How many?', answer = '42' },
        { say = 'Close the shop: `kill %1`', ran = '^kill ' },
        { say = 'Keep it: `git init`, `git add server.py`, `git commit -m "Hello, server"`',
          sh = '[ -n "$(git -C pocket-server log -1 --format=%h -- server.py)" ]' },
      },
      hints = {
        'In vim: go to a line that starts with #> and press 3x. Nine of them.',
        'All at once, after reading:  :%s/^#> //  takes #> off every line.',
        '"Failed to connect"? Start the server:  python3 server.py &  Just did? It is still waking up: ask again in a moment.',
        'Python shows an error? It names a line. Compare it with its note, mend it.',
        '"Address already in use"? An older one is running:  kill %1  then start again.',
        'Tell the game the number:  answer 42',
        'In order: mkdir and cd, cp, vim, python3 server.py &, curl, answer, kill, git.',
      },
      -- Played alone, the bot's home has no git identity yet.
      solve = { 'git config --global user.name "Bot"', 'git config --global user.email "bot@example.com"', 'mkdir -p pocket-server', 'cd pocket-server',
        'cp "$VIMSY_MODULE/data/server.py" .', { 'vim server.py', keys = ':%s/^#> //\r:wq\r' }, 'python3 server.py &',
        'curl -s --retry 60 --retry-connrefused --retry-delay 1 http://127.0.0.1:8000 | grep Pocket', 'curl -s http://127.0.0.1:8000/days', 'answer 42', 'kill %1',
        'git init', 'git add server.py', 'git commit -m "Hello, server"' },
    },
    {
      id = 'pocket.door', type = 'quiz', name = 'At the Phone\'s Door', who = 'pocket_joey', gems = { 'pocket.apk', 'pocket.manifest', 'pocket.oncreate' },
      qs = {
        { ask = 'Android apps can be written in *Java*. Python\'s older cousin: more brackets, same ideas.\n\n  String name = "Joey";\n\nWhat is new here, next to Python?',
          options = { 'It says what kind of thing `name` is, and ends in `;`', 'Text cannot go in quotes', 'Nothing: it is Python' }, answer = 1,
          why = '`String` means text. Java wants the kind of everything written down, and a `;` at the end, like a full stop.' },
        { ask = 'Your app is two files: `MainActivity.java`, which draws the screen, and `AndroidManifest.xml`. What might a *manifest* be for?',
          options = { 'It lists the bugs', 'It tells Android what is on board', 'It is the app\'s diary' }, answer = 2,
          why = 'As on a ship: the app\'s name, and which screen opens first. Android reads it before anything else.' },
        { ask = 'The Lighthouse packs those files into one, an *APK*: a crate that a phone can install. Yours comes from no shop. What will a Samsung do?',
          options = { 'Ask you, and perhaps refuse, until you allow it', 'Install it without a word', 'Ring the police' }, answer = 1,
          why = {
            'It is right to ask: this app comes from outside the shop. The browser wants your permission once. Play Protect may say it does not know the developer. That would be you.',
            '*Auto Blocker* refuses outright. Turn it off just for the installing: *Settings*, *Security and privacy*, *Auto Blocker*. Then on again. Do this for apps you built, not for ones that strangers send you.',
          } },
      },
    },
    {
      id = 'pocket.phone', type = 'shell', name = 'Hello, Phone', who = 'pocket_joey', real = true, free = true, needs = { 'git', 'python3' }, setup = APP,
      brief = 'A starter app waits in `pocket-app`, in your home folder. Make its greeting yours. The Lighthouse builds your *last commit* and prints a QR code: point the phone\'s camera at it, and tap *Install*. Auto Blocker off first!',
      goals = {
        { say = 'Go in: `cd pocket-app`', cwd = 'pocket-app' },
        { say = '`vim src/MainActivity.java`: change the words after `GREETING =`',
          sh = 'grep -q "GREETING = \\"..*\\";" ' .. MAIN .. ' && ! grep -q "Hello from your pocket" ' .. MAIN },
        { say = 'Commit it: `git commit -am "My own greeting"`', sh = 'git -C pocket-app diff --quiet HEAD' },
        { say = 'Now `lighthouse build`. Scan, install, open', ran = '^lighthouse build' },
        { say = 'A small word is at the bottom of the app: `answer` and that word', answer = WORD },
      },
      hints = {
        'In vim: /GREETING finds the line, and ci" changes what is in the quotes.',
        'Java complains? The error names a line. Often a lost quote or a lost ;',
        'The phone refuses? Settings > Security and privacy > Auto Blocker: off.',
        'The browser asks to allow installs from it: allow, go back, tap Install.',
        'Play Protect does not know the developer? It is you: More details, Install.',
        'QR code cut off? Make the window taller, then lighthouse build once more.',
        'Built twice? Every build has its own word: install the newest one.',
        'In order: cd, vim, git commit -am, lighthouse build, then answer the word.',
      },
      solve = { 'cd pocket-app', { 'vim src/MainActivity.java', keys = '/GREETING =\rci"Hello, me\27:wq\r' }, 'git commit -am "My own greeting"',
        'lighthouse build', 'answer "$(cat .git/lighthouse/word)"' },
    },
    {
      id = 'pocket.dates', type = 'quiz', name = 'How Many Sleeps?', who = 'pocket_joey', gems = { 'pocket.until', 'pocket.final' },
      qs = {
        { ask = 'It is on your phone! Next: how many days until your exam? Java keeps dates in a box called `java.time`. First we fetch it:\n\n  import java.time.LocalDate;\n\nPython has a word for that too. Which?',
          options = { '`import`: the very same', '`print`', '`def`' }, answer = 1,
          why = 'Same word, same job. `LocalDate` is a day on the calendar: no clock, no time zone.' },
        { ask = 'Then the day itself:\n\n  final LocalDate EXAM =\n      LocalDate.of(2030, 5, 1);\n\n`final` means it never changes. Which day is this?',
          options = { '5 January 2030', '1 May 2030', '30 May 2001' }, answer = 2,
          why = 'Year, month, day: the biggest first. `final` is a promise, and Java holds you to it.' },
        { ask = 'And the sum. Read it aloud, it is nearly English:\n\n  long days = LocalDate.now()\n      .until(EXAM, ChronoUnit.DAYS);\n\nWhat ends up in `days`?',
          options = { 'Today\'s date', 'A very long day', 'How many days from now until the exam' }, answer = 3,
          why = '"Now, until the exam, in days." `long` is only Java\'s word for a whole number with plenty of room.' },
      },
    },
    {
      id = 'pocket.countdown', type = 'shell', name = 'One Small Feature', who = 'pocket_joey', real = true, free = true, needs = { 'git', 'python3' }, setup = APP,
      gems = { 'pocket.feature' },
      brief = 'Five lines, and the app counts for you. `cd pocket-app`, then `vim src/MainActivity.java`. The first three go near the top, the other two under the first `addView`. Each ticks when you save with `:w`.',
      goals = {
        { say = 'Under the other imports: `import java.time.LocalDate;`', file = MAIN, contains = 'import java.time.LocalDate;' },
        { say = 'And one more: `import java.time.temporal.ChronoUnit;`', file = MAIN, contains = 'import java.time.temporal.ChronoUnit;' },
        { say = 'Under GREETING: `final LocalDate EXAM = LocalDate.of(2030, 5, 1);`', file = MAIN, contains = 'EXAM = LocalDate.of(' },
        { say = 'Then: `long days = LocalDate.now().until(EXAM, ChronoUnit.DAYS);`', file = MAIN, contains = '.until(EXAM, ChronoUnit.DAYS);' },
        { say = 'Below it: `middle.addView(text(days + " days to go", 48));`', file = MAIN, contains = 'text(days + ' },
        { say = 'Commit with `git commit -am "Countdown"`, then `lighthouse build`', sh = NEWER },
        { say = 'Install it over the old one. See your number? `answer` the new word', answer = WORD },
      },
      hints = {
        'The date is yours to choose: year, month, day. No zero in front: 5, not 05.',
        'In vim: /addView finds the spot, and o opens a new line under it.',
        'The last line puts the number on the screen: + glues it to the words.',
        '"cannot find symbol"? Java does not know a word: a typo, or a lost import.',
        '"Commit first"? git commit -am "Countdown"  and then build again.',
        'The app opens on a crash screen? Tap Copy: its first lines say what and where.',
        'In order: cd, vim, five lines, :wq, git commit -am, lighthouse build, answer.',
      },
      solve = { 'cd pocket-app', { 'vim src/MainActivity.java', keys = '/^import java.util\roimport java.time.LocalDate;\rimport java.time.temporal.ChronoUnit;\27'
        .. '/GREETING =\rofinal LocalDate EXAM = LocalDate.of(2030, 5, 1);\27'
        .. '/addView\rolong days = LocalDate.now().until(EXAM, ChronoUnit.DAYS);\27'
        .. 'omiddle.addView(text(days + " days to go", 48));\27:wq\r' },
        'git commit -am "Countdown"', 'lighthouse build', 'answer "$(cat .git/lighthouse/word)"' },
    },
    {
      id = 'pocket.orders', type = 'quiz', name = 'Good Orders', who = 'pocket_joey', gems = { 'pocket.brief', 'pocket.trace' },
      qs = {
        { ask = 'Five lines by hand. A whole planner is a few hundred, so you get a helper: an *AI agent*, a program that reads your code, writes more, builds it and tries again. It knows only what you write down. Which order is best?',
          options = { '"Make the app good"', '"Show today\'s tasks. A tick stays"', '"You know what I like"' }, answer = 2,
          why = 'It says what you will *see*, so both of you can tell when it is done.' },
        { ask = 'A good brief has four parts: what the app is *for*, its *screens*, what must *not change*, and one more. Which?',
          options = { 'How to know that it works', 'A compliment', 'Your exam results' }, answer = 1,
          why = 'Such as: "I close the app, open it again, and my tick is still there." An order nobody can check is only a wish.' },
        { ask = 'The agent never sees your phone. The new app crashes there, and next time it opens on a screen full of Java. What now?',
          options = { 'Throw the phone in the sea', 'Tap Copy, and paste it into the next brief', 'Tell the agent "it is broken"' }, answer = 2,
          why = 'That screen is a *stack trace*: what went wrong, and in which line. It is the best thing you can hand to an agent, or to anyone.' },
      },
    },
    {
      id = 'pocket.brief', type = 'shell', name = 'Brief the Agent', who = 'pocket_joey', real = true, free = true, needs = { 'git', 'python3' }, setup = APP,
      brief = 'The agent is an AI. It works on the keeper\'s account: *three launches a day* at most, so write first, then launch. It reads your last commit, and a copy of your planner\'s code if the keeper has put one on the Lighthouse. Ask the keeper if you are not sure.\n\nFour headings: `# For`, `# Screens`, `# Do not change`, `# It works when`.',
      goals = {
        { say = 'Go in: `cd pocket-app`', cwd = 'pocket-app' },
        { say = '`vim BRIEF.md`: the four headings, a sentence or two under each',
          sh = '[ "$(grep -c "^#" pocket-app/BRIEF.md)" -ge 4 ] && [ "$(wc -w < pocket-app/BRIEF.md)" -ge 40 ]' },
        { say = 'Commit: `git add BRIEF.md`, `git commit -m "Brief the agent"`',
          sh = 'cd pocket-app && git cat-file -e HEAD:BRIEF.md && git diff --quiet HEAD' },
        -- A run not older than the brief: leaving and coming back costs no second launch. A Mac's bash compares whole seconds.
        { say = 'Send it off: `lighthouse agent`', sh = 'cd pocket-app && [ -e .git/lighthouse/run ] && [ ! BRIEF.md -nt .git/lighthouse/run ]' },
        { say = 'Look over its shoulder until it is done: `lighthouse watch`', ran = '^lighthouse watch' },
      },
      hints = {
        'For: "My study planner for the exam, on my phone. It must work offline."',
        'Screens: name each one, and what you see and tap there. Two are plenty.',
        'Do not change: the countdown, the word at the bottom, the crash screen.',
        'It works when: what you will do on the phone, and what you should see.',
        'It wants 40 words at least. More detail now saves a launch later.',
        'Tired of watching? Ctrl-c stops the watching, not the agent. Watch again later.',
        'Another round? Change the brief first, commit, then lighthouse agent.',
        'In order: cd, vim BRIEF.md, git add, git commit, lighthouse agent, then watch.',
      },
      solve = { 'cd pocket-app', { 'vim BRIEF.md', keys = 'i# For\rMy study planner for the exam, on my phone. It must work with no internet.\r# Screens\r'
        .. 'Today: the tasks of the day. A tap ticks one.\r# Do not change\rThe countdown, the word at the bottom and the crash screen.\r'
        .. '# It works when\rI tick a task, close the app, open it, and it is still ticked.\27:wq\r' },
        'git add BRIEF.md', 'git commit -m "Brief the agent"', 'lighthouse agent', 'lighthouse watch' },
    },
    {
      id = 'pocket.judge', type = 'quiz', name = 'Who Decides?', who = 'pocket_joey', gems = { 'pocket.range', 'pocket.stat' },
      qs = {
        { ask = 'The agent says: "All done, works perfectly!" It has never seen your phone. What is that sentence worth?',
          options = { 'Everything: computers cannot be wrong', 'A claim to check: read it, then try it', 'Nothing: throw its work away' }, answer = 2,
          why = 'Agents are quick, tireless and sometimes sure of things that are not so. You review. You decide.' },
        { ask = 'Its work comes home on a branch of its own, `agent`. Your `main` stays as it was. Which line lists only the commits that are new there?',
          options = { '`git log main..agent --oneline`', '`git log`', '`git init agent`' }, answer = 1,
          why = 'Read the two dots as "to": from `main` to `agent`. `git diff main agent --stat` then shows which files changed, and how much.' },
      },
    },
    {
      id = 'pocket.review', type = 'shell', name = 'Bring It Home', who = 'pocket_joey', real = true, free = true, needs = { 'git', 'python3' }, setup = APP,
      brief = 'Now you are the reviewer. Look first, try it on the phone, then decide. Not happy? *Do not merge*: `exit`, and send a better brief from the desk before. `main` is safe all the while.',
      goals = {
        { say = '`cd pocket-app`, then fetch the work: `lighthouse fetch`', ran = '^lighthouse fetch' },
        { say = 'What is new? `git log main..agent --oneline`', ran = '^git log .*main%.%.agent' },
        { say = 'In which files? `git diff main agent --stat`', ran = '^git diff .*main.*agent' },
        { say = 'Step onto its branch: `git switch agent`', sh = '[ "$(git -C pocket-app symbolic-ref --short HEAD)" = agent ]' },
        { say = 'Build that one: `lighthouse build`', sh = NEWER },
        { say = 'Install it and try everything in your brief. Then `answer` its word', answer = WORD },
        { say = 'Happy? `git switch main`, then `git merge agent`',
          sh = '[ "$(git -C pocket-app symbolic-ref --short HEAD)" = main ] && git -C pocket-app merge-base --is-ancestor agent main' },
      },
      hints = {
        'Nothing to fetch yet? The agent may still be at work:  lighthouse watch',
        'To read every changed line:  git diff main agent',
        'It crashed? Tap Copy on the crash screen, and paste it into the next brief.',
        'Not happy?  git switch main  then exit. Write down what was wrong, brief again.',
        'An app can only be judged on the phone: do what "It works when" says.',
        'In order: fetch, git log, git diff, git switch agent, build, answer, merge.',
      },
      solve = { 'cd pocket-app', 'lighthouse fetch', 'git log main..agent --oneline', 'git diff main agent --stat', 'git switch agent', 'lighthouse build',
        'answer "$(cat .git/lighthouse/word)"', 'git switch main', 'git merge agent' },
    },
  },
  after = 'It is in your pocket. The next brief is up to you.',
  gems = {
    { id = 'pocket.json', cat = 'net', t = 'JSON', q = 'What is JSON?', a = 'A way to write facts down as plain text, such as `{"days": 42}`. Programs use it to pass data to each other, whatever language they are written in.' },
    { id = 'pocket.get', cat = 'python', t = 'dict.get', q = 'In Python, how do you look up a key in a dict and get a spare answer when it is missing?', a = '`ages.get("Bo", 0)`: the value for "Bo", or 0 when there is none.' },
    { id = 'pocket.handler', cat = 'python', t = 'do_GET', q = 'In Python\'s `http.server`, which method of your handler runs when a browser asks for a page?', a = '`do_GET`. The path asked for is in `self.path`.' },
    { id = 'pocket.apk', cat = 'cs', t = 'APK', q = 'What is an APK?', a = 'The single file that an Android app is installed from: its code, its pictures and its manifest, packed and signed.' },
    { id = 'pocket.manifest', cat = 'cs', t = 'AndroidManifest.xml', q = 'What does an Android app\'s `AndroidManifest.xml` say?', a = 'What Android must know before it runs the app: its id, its name, its screens and what it asks permission for.' },
    { id = 'pocket.oncreate', cat = 'cs', t = 'onCreate', q = 'In an Android app, when does `onCreate` run?', a = 'When Android makes the screen, such as when the app opens. It is where the screen gets its contents.' },
    { id = 'pocket.until', cat = 'cs', t = 'Days between dates in Java', q = 'In Java, how do you count the days from today until a date called `exam`?', a = '`LocalDate.now().until(exam, ChronoUnit.DAYS)`' },
    { id = 'pocket.final', cat = 'cs', t = 'final in Java', q = 'What does `final` mean in front of a variable in Java?', a = 'It is given a value once and never another.' },
    { id = 'pocket.feature', cat = 'cs', t = 'Small features', q = 'Why add one small feature at a time, and try it before the next?', a = 'If something breaks, you know which change did it.' },
    { id = 'pocket.brief', cat = 'cs', t = 'A brief for an AI agent', q = 'Which four things belong in a good brief for an AI agent that writes code?', a = 'What the program is for, what its screens do, what must not change, and how to know that it works.' },
    { id = 'pocket.trace', cat = 'cs', t = 'Stack trace', q = 'What is a stack trace?', a = 'What a program prints when it crashes: what went wrong, then the lines of code it was in, the innermost first in Java and last in Python.' },
    { id = 'pocket.range', cat = 'git', t = 'Two dots', q = 'What does `git log main..idea` show?', a = 'Only the commits that are on `idea` and not on `main`.' },
    { id = 'pocket.stat', cat = 'git', t = 'git diff --stat', q = 'How do you see which files differ between two branches, without every line?', a = '`git diff main idea --stat`' },
  },
}
