# Slabfall

Four armed cars race through places marked for demolition. Get knocked out and you bring part of the map down on everyone else. It stays down, so the track you finish on isn't the one you started on.

A local party game for 1 to 4 players on one shared screen, on several computers in the same house or over the internet, with bots filling the empty seats.

- **Eight maps**, from brick streets to a scrapped ship, a funfair, a dam and an abandoned airport. Each has three big pieces to bring down and a way through every combination of them
- **Three cars and twelve weapons**, each weapon with a counter
- **Out is not over**: whoever is knocked out drops something on the map, then fires rockets from the camera at the cars still racing
- **Party match, Cup, Solo Jobs, Practice** and a two-minute tutorial. Every map and car is open from the start; medals unlock paint and armour looks
- **Bots at three levels** that drive the same cars by the same rules
- Remappable controls, colour-blind palettes, player shapes, adjustable shake and rumble

**Target hardware:** 1080p at 60 fps on a GeForce GTX 1660 or Radeon RX 5600 with a six-core CPU from 2019 and 8 GB of memory. Not yet confirmed on a real machine, see [issue 32](../../issues/32).

**Status:** in development, no public release yet. See the [issue tracker](../../issues). The repository still carries the game's working title, Condemned.

## Run it

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) (standard build, no .NET).
2. Open this folder in Godot and press F5, or run `godot --path .`

| | Keyboard 1 | Keyboard 2 | Gamepad |
|---|---|---|---|
| Accelerate / brake, reverse | W / S | Up / Down | RT / LT |
| Steer | A D | Left Right | Left stick |
| Handbrake | Space | Ctrl | A |
| Fire | F | Enter | X |
| Look back | Q | Shift | Y |

`godot --path . -- --bots` lets the bots play by themselves.

## Documents

- [Design](docs/DESIGN.md): what the game is, map by map
- [Interfaces](docs/INTERFACES.md): how the systems fit together
- [Decisions](docs/DECISIONS.md): what was chosen and why, including target hardware
- [Contributing](CONTRIBUTING.md), [Changelog](CHANGELOG.md), [Asset sources](docs/ASSETS.md)

## Licence

Code and original assets are under the [MIT licence](LICENSE). Third-party assets keep their own licences, all listed in [docs/ASSETS.md](docs/ASSETS.md).
