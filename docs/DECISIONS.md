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

## 11. All sound is synthesised by script

Every sound and every note comes from Python in `tools/audio/`, with no samples and no outside recordings, so there is nothing to license and any sound can be changed and rebuilt. Falls are made by material, not by map: eight materials cover 24 pieces, and a table picks one for each. Music is four race tracks in four stems that join as pieces fall, two maps to a track, and one menu track. What would change it: a listener finding a sound unconvincing that synthesis cannot fix. Then a CC0 recording may replace it, logged in `ASSETS.md`.

## 12. Cup points are 5, 3, 2, 0

Level players share the better place. The table is split by matches won, then by round points; players level on all three share the cup. Winning matters most, but a steady second place can still take a cup from someone who won once and came last after that.

## 13. Short matches keep the demolition

Bots fill to four by default. If someone turns bots off, two or three cars race. The player whose knockout ends the round then still gets their charge or small drop, because otherwise a two-car match would never change the map. Four-car rules are untouched.

## 14. Looks unlock by medal count

Bronze counts one, silver two, gold three, 24 in all. Nothing is tied to one map, so nobody is stuck behind a job they dislike. The first unlock comes with the first medal and the last with the last.

## 15. The tutorial waits, but never traps

Each step waits for the player to do the thing. If they cannot, it lets them through after 14 to 40 seconds. All three big pieces start with two charges, so the player's own charge brings one down in front of them.

## 16. Menu keys are fixed, driving keys are not

Every driving button can be remapped, and a clash swaps the two actions, so nothing is left without a button. Menu buttons never change, so no binding can lock anyone out of the settings.

## 17. Colour-blind sets are measured

Each player palette is checked in a test by simulating full protan, deutan or tritan vision and requiring every pair to stay at least 0.2 apart in Oklab. Tags and optional shapes carry the same information without colour. Warnings turn from red to orange in both sets, because dark red disappears on asphalt without red cones.

## 18. The menus sit in a real place

The stage behind the menus is a real map with the chosen cars parked on it. It shows what the game looks like at once, and there is no second set of art to keep up.
