# Vimsy

[![License: MITNC-1.1](https://img.shields.io/badge/License-MITNC--1.1-red.svg)](https://github.com/the-shop/mitnc/blob/v1.1/LICENSE)

A tiny world inside your terminal that teaches programming from zero: Vim's keys, the command line, Python and git. Walk with `h j k l`, rescue bytelings, fill a chest with flashcards for Anki, and end up building something of your own.

Try it in the browser first: **[vimsy.lifeos.casa](https://vimsy.lifeos.casa)**

![The Harbour: a quay, a tower and boats, with the player as an @](server/site/world.png)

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
