# Decisions

Newest last. Each entry says what was chosen, why, and what would change it.

## 1. Godot 4.7.2, GDScript, Forward+

Free, no royalties, exports to Windows, Linux and macOS, and runs headless, so rules, routes and whole bot matches are tested in CI on every push. Forward+ gives the shadows, decals and reflections a realistic look needs. 4.8 was 19 days old when this was decided; 4.7.2 has had two rounds of fixes. We move only for a fix we need.

## 2. Jolt physics, but arcade cars

Cars are rigid bodies on four sprung rays. Tyre forces act at the centre of mass and yaw is steered directly. That gives instant response and easy drifts while shoves, ramps and rubble still come from real collisions.

## 3. Falls are functions of time

A falling piece is posed by `_pose(t)` and nothing else. It lands in exactly the same place each time, so all eight combinations of a map can be tested in advance. Dust and small chips are the only free parts, and they never collide.

## 4. The main line is the ruler

Each map has one closed centre line. Progress, ranking, red line, camera and bots all use distance along it. Shortcuts and high roads map their own length onto it. One number means no system can disagree about who is ahead.

## 5. Track scale

The plans in the artifact are drawn at about one unit per metre, which would give a six second lap in Old Town. Maps scale them up (2.6 for Old Town: 375 m, about a 17 second lap), so a 40 second round passes each big piece two or three times.

## 6. Pack aid

Cars behind the leader get up to 11% more pace, by distance, humans and bots alike. One shared screen only works if the pack stays together.

## 7. Models are made by script

Cars, buildings and wreckage are generated with Blender's Python module and kept as scripts in `tools/`, with the exported `.glb` files committed. They are original, repeatable, and new wreckage variants are cheap.

## 8. Target hardware

**Target, not yet measured.** 1920x1080 at a steady 60 fps, high settings, four cars and one collapse on:

- GPU: GeForce GTX 1660 or Radeon RX 5600 class, 6 GB
- CPU: 6 cores from 2019 (Ryzen 5 3600 or Core i5-9400)
- Memory: 8 GB

Development so far runs on a machine with no GPU, so only script and physics cost can be measured here. Frame rate on the target must be confirmed on a real machine before 1.0; that check is an issue in the release milestone. Until then maps stay inside these budgets: 3 million triangles and 1500 draw calls in view, one shadowed sun, at most 8 other lights near the pack, 1.5 GB of textures.

## 9. CI needs checkout v6.0.3 or newer

This repository uses SHA-256 object names. Older `actions/checkout` versions fail with "could not find remote ref".

## 10. MIT for code and original assets

One simple licence for the whole project. Third-party assets keep theirs.

## 11. The game will be called Slabfall

"Condemned" is taken by the horror game *Condemned: Criminal Origins* (2005), so it stays a working title only. The public name is **Slabfall**, one word. It says what the game is about, big pieces of a map coming down on the road, it is short enough for a title screen, and it is spelled as it sounds. It does not say "racing", so the tagline and key art must.

Checked on 29 December 2026, with no exact match for "Slabfall" found:

- Steam's own store search: 0 results
- Web searches limited to itch.io, Google Play, the App Store, Epic, Nintendo, Xbox, PlayStation and GOG
- Web searches limited to MobyGames, IGDB, RAWG, IndieDB, ModDB, Giant Bomb and BoardGameGeek
- Web searches limited to Justia, Trademarkia, TrademarkElite, TMview, USPTO and IP Australia pages
- GitHub repository names, and the general web

Nearest names: Slatefall (falling-block game on itch.io), Slicefall (itch.io), Slabwell (Xbox) and SLAB (US trademark 5336618, Fallacy Labs). Each is a different word; none was found to be a demolition racing game.

**Limits.** The trademark registers could not be queried directly from the development machine, only through web search, which can miss entries. This is a screening, not legal clearance. Before 1.0, search "Slabfall" by hand in USPTO, TMview and IP Australia, and check the domain.

| Rejected | Why |
| --- | --- |
| Rubble Rousers | Already a board game, an organisation and an upcoming browser game |
| Wreckfall | Already listed as a game on gg.deals, and used by several GitHub projects |
| Razeway | Too close to the existing game Razed |
| Road to Rubble | Close to several games called Road to Ruin; descriptive, so weak as a name |
| Demolition Order, Third Charge | Ordinary phrases, hard to search for |
| Ruinway | No clash found, but says less about things falling |
| Kerbfall | No clash found, 0 results on Steam. Second choice: "kerb" is spelled "curb" in the US |

A direct clash in a register would change this; Kerbfall is the fallback, after the same checks. The repository, code and saves keep the working title until one planned rename.
