# Writing modules

A module adds zones to the game: more puzzles, a new subject, a whole sub-game. In the game a module's zone is an *island*, reached from the world map (Space, `m`).

A module is a folder named by its id, with `zones/*.lua` inside. Each file returns one zone in the format of [zones.md](zones.md).

```
tidepools/
  zones/tidepools.lua
  data/...            anything its missions need
```

It reaches players in one of two ways:

- **Merged**: the folder lives in this repository's `modules/`. Everyone gets it with the game.
- **Installed**: the folder, usually a git repository, sits in `~/.vimsy/modules/` on the player's computer. `git clone` puts it there, `git pull` updates it, deleting the folder removes it. The Boatyard teaches the player to do all three, and leaves *The Dock* on the world map: a shell in that folder.

A module's zone files and shell missions are code that runs as the player. Installing one means trusting whoever wrote it.

## The smallest island

A zone with no `rooms` gets a hall: one desk for each challenge, opened in order. `samples/myisle` is the one the Boatyard hands every player to make their own; `samples/tidepools` is the one they clone there, `samples/flotsam` is broken on purpose, and `samples/pocket` (Pocket Island, real missions with files of its own) is the crate at the Dock once the Lighthouse is linked.

```lua
return {
  id = 'tidepools', name = 'The Tidepools',
  about = 'What the sign in the hall says.',
  intro = 'What Bit says on the first visit.',
  challenges = {
    { id = 'tidepools.q1', type = 'quiz', name = 'Warm-up', ask = '...', options = { '...', '...' }, answer = 1, why = '...' },
  },
}
```

## What differs from a zone of the course

- `n` only orders the zones inside one module. `start`, `rooms`, `goals` and `after` are optional (the hall brings its own).
- `needs = { cond, 'Opens in the Algorithm Peaks' }`: no sailing there until the condition holds. The text, at most 40 letters, is shown while it does not.
- `about`, `intro`: the hall's sign and Bit's welcome. `any = true`: every desk open from the start.
- With rooms of its own: the start room needs a door with `exit = 'back'`, which leads to wherever the player sailed from. Doors lead only to the module's own rooms or `back`.
- Ids of zones, rooms, challenges and gems must not clash with the course or another module: start them all with the module's id.
- A module cannot teach keys, or give keys, bytelings or badges. Gems are fine, and finishing the island earns a badge named after it.
- Its own characters go in the zone's `cast`, ids `<zone id>_<name>`.
- A shell mission finds the module's folder in `$VIMSY_MODULE` (`setup = 'cp "$VIMSY_MODULE/data/notes.txt" .'`).
- Starting code of a code challenge must end by itself: no loop that waits for the player's fix to stop.

## Checking

```sh
vimsy check tidepools       # CHECK OK, or one line for each problem
```

The checker reads every field, runs each code challenge's `solution` and `start`, and replays each edit's `solve`. It cannot walk the map or type a mission's commands, so play the island once before sharing it: copy or clone it into `~/.vimsy/modules/` and sail there.

A zone file that fails to load never stops the game: the world map lists it in red with the reason.

## Merging

Add the folder to `modules/`, and:

- a byteling for finishing it in `lua/vimsy/data/pets.lua`
- its line in the islands list of `server/pages/index.html`, and the counts there
- a fresh `server/content.json`: the command is in `tools/export.lua`

Then run `tests/run.sh`.
