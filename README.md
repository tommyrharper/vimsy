<h1 align="center"><a href="https://vimsy.lifeos.casa"><img src="server/site/logo.svg" width="640" alt="Vimsy"></a></h1>

<p align="center">A tiny world inside your terminal that teaches programming from zero:<br>Vim's keys, the command line, Python and git.</p>

<p align="center">Try it in the browser first: <b><a href="https://vimsy.lifeos.casa">vimsy.lifeos.casa</a></b></p>

<p align="center"><a href="https://github.com/the-shop/mitnc/blob/v1.1/LICENSE"><img src="https://img.shields.io/badge/License-MITNC--1.1-red.svg" alt="License: MITNC-1.1"></a></p>

![The Harbour, a map drawn in letters: the player, an @, reads a sign, meets Captain Shell the crab and leaps on to a golden d](server/site/world.gif)

Walk with `h j k l`, rescue bytelings, fill a chest with flashcards for Anki, and end up building something of your own.

<table>
  <tr>
    <td width="50%"><img src="server/site/code.gif" alt="A Python loop beside its task: the first run gets a red cross, the loop is changed, and lantern 1 to lantern 8 come out green"><br><b>Write real Python.</b> Every error comes explained.</td>
    <td width="50%"><img src="server/site/shell.gif" alt="A terminal below a list of steps, each ticked off once its command is typed: ls, cd market, cd stalls, cd .."><br><b>Use a real terminal.</b> One command at a time.</td>
  </tr>
  <tr>
    <td><img src="server/site/git.gif" alt="A new git branch called treehouse, and the first commit on it"><br><b>Save with real git.</b> You make the commits.</td>
    <td><img src="server/site/pets.gif" alt="Tab the cat, Queue the duckling and Echo the bat, drawn in letters. Echo is chosen and comes along, over the lily pads"><br><b>Find the bytelings.</b> One of them follows you around.</td>
  </tr>
</table>

## Play

On macOS, Linux, or Windows with WSL:

```sh
curl -fsSL https://vimsy.lifeos.casa/i | sh
```

It puts the game and its own Neovim in `~/.vimsy` and starts it. Next time, type `vimsy`. [The installer](server/install.sh) needs no sudo and leaves a Neovim setup of your own as it is.

Or from a checkout, with Neovim 0.10 or newer, bash, Python 3.8 or newer and git: `bin/vimsy`.

**Scoreboard**: `Space` `s` `i` in the game joins it. Until then the game sends nothing about you: it asks for the newest version when it starts, and for the scoreboard when you open it. From then on it sends your name in the game and your progress. Everyone sees the name, level, stars and xp, and `x` takes you off again.

**The Lighthouse**, the one zone about `ssh`, needs a second computer to log in to. The game is complete without it. To play it, [run one of your own](docs/server.md#a-lighthouse-of-your-own).

## Adding to it

- A zone of the course: [docs/zones.md](docs/zones.md).
- A module (more puzzles, a new subject, installed with `git clone` or merged here): [docs/modules.md](docs/modules.md).
- A server for your own friends or class: [docs/server.md](docs/server.md).

## Tests

```sh
tests/run.sh             # everything, side by side: a checker, a bot that plays the whole game, the server and its pages
tests/run.sh river       # one zone
```

## Licence

[MITNC-1.1](LICENSE), "MIT + No Capture": free to use, change, share and sell for everyone but AI companies that train on public work and then restrict public research, or keep their best models for a chosen few. Source-available, not OSI open source.
