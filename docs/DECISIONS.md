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

Cars behind the leader get up to 18% more pace and grip, by distance, humans and bots alike. The aid builds fast and fades slowly, so a car that catches up can also get past. The front car starts on the outside of the first bend, and the quicker inside places stand 2.5 m further back. One shared screen only works if the pack stays together.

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

## 12. The wrecking ball is not a physics body

A heavy body on a jointed chain tugs its car about, stretches at speed and tangles. The ball carries its own momentum in script, the chain only ever pulls the ball, and it glances off its own car's tail. So braking and turning swing it the same way every time and it cannot trip its owner.

## 13. Pick-ups show what they give

The weapon hovers over its plate, and a row of three always offers three kinds. Choosing a lane is then a choice of weapon. The order is fixed, not random, so tests repeat.

## 14. Marks on the road are low and capped

Dynamite dents (9 cm lip) and set cement (13 cm) are real bumps that last the match, but no more than 14 and 8 at a time, and tests drive every car over them at full speed. They can never close a route.

## 15. A crossing is two passes of one line

Last Ride's road meets itself on the level. It stays one centre line: a car's place is always looked up near its last place, so the two passes never swap, and cutting across a loop gains nothing. The open points of the loops have no barriers because the wheel and the carousel come through there.

## 16. The fallen wheel is solid only where it stands

Its hub and cabins stop cars. The lattice overhead has no collision, so resets, which look for the road from above, cannot put a car on top of it. It fades while anyone drives beneath.

## 17. The roof is a chain of rigid slabs, and the line follows it

When Top Deck's roof drops, everything on it moves with its slab, and the centre line, camera, bots and pick-ups are lowered to match. Distances along the lap are not measured again, so nobody's place changes. Cars standing on the slab ride it down: wrecking half the map at once would punish drivers who had nowhere to go.

## 18. Cup points are 5, 3, 2, 0

Level players share the better place. The table is split by matches won, then by round points; players level on all three share the cup. Winning matters most, but a steady second place can still take a cup from someone who won once and came last after that.

## 19. Short matches keep the demolition

Bots fill to four by default. If someone turns bots off, two or three cars race. The player whose knockout ends the round then still gets their charge or small drop, because otherwise a two-car match would never change the map. Four-car rules are untouched.

## 20. Looks unlock by medal count

Bronze counts one, silver two, gold three, 24 in all. Nothing is tied to one map, so nobody is stuck behind a job they dislike. The first unlock comes with the first medal and the last with the last.

## 21. The tutorial waits, but never traps

Each step waits for the player to do the thing. If they cannot, it lets them through after 14 to 40 seconds. All three big pieces start with two charges, so the player's own charge brings one down in front of them.

## 22. Old Town's job forgives a wreck

Two rivals ram the player, who also rams houses, so a car takes a lot. The player feels half of each blow, a fallen house mends the car, and a wreck costs a few seconds instead of the job. The clock is the only judge. Medals are 95, 65 and 45 seconds, set around a test bot that takes 34 to 54 over 12 seeds (gold in 9); people should check them.

## 23. The runaway wheel is seen in a mirror

The chase camera looks ahead, and a wheel 36 metres tall right behind the car would sit across the lens. A driving mirror shows it without turning the view. The wheel speeds up when it drops back, so it stays 12 to 35 metres behind, but it is never faster than a clean lap. Any finish earns bronze; silver is 19.5 seconds and gold 17.7. Test bots take 17.2 to 18.3, so people should check them.

## 24. Burning fuel hurts for a moment, not for as long as you touch it

On Final Call a car that enters the fire is alight until 1.6 seconds after it leaves, taking small bites. One crossing costs about a fifth of a car and a shield stops it, so cutting the bend through the flames is a real choice and never a death sentence. Only the inside of the bend burns.

## 25. Resets in the tunnel look for the road from below the roof

The game finds the road by looking down from above, which in the fallen fuselage finds its roof. Final Call answers for that stretch itself, from the track line.

## 26. Menu keys are fixed, driving keys are not

Every driving button can be remapped, and a clash swaps the two actions, so nothing is left without a button. Menu buttons never change, so no binding can lock anyone out of the settings.

## 27. Colour-blind sets are measured

Each player palette is checked in a test by simulating full protan, deutan or tritan vision and requiring every pair to stay at least 0.2 apart in Oklab. Tags and optional shapes carry the same information without colour. Warnings turn from red to orange in both sets, because dark red disappears on asphalt without red cones.

## 28. The menus sit in a real place

The stage behind the menus is a real map with the chosen cars parked on it. It shows what the game looks like at once, and there is no second set of art to keep up.

## 29. Top Deck's job has eight cars, not twenty-seven

Shoving out every car the map parks would take ten minutes, so for the job the bays in the middle are empty and eight are left, each near a gap in the wall. The roof's machinery goes too, and the camera stands further back. Pieces stay up. A car whose middle is within 1.5 m of a gap tips out by itself, because one balanced on the edge cannot be finished without going over. Going over costs the player a few seconds, not the job. Medals are 110, 75 and 55 seconds, set from a test bot that takes 60 to 110; people should check them.

## 30. What is over the road dissolves, its shadow stays

Breaker's Beach races inside a ship, under a crane. `SeeThrough` thins out decks, the bridge and girders while they stand between the camera and the pack, and leaves their shadows on the sand, so it still feels like being indoors. The camera never has to dive under a roof.

## 31. Every reset leaves room for a jump

A map can say how fast a stretch must be driven. Where that is 20 m/s or more, a car is never put back inside the stretch, because it could not reach the speed again. Spillway's broken crest is the first place that needs it.

## 32. The avalanche raises the line, and buries only the deep part

Whiteout's top road is the same centre line lifted 4.7 m, not a second road beside it, so distances, places and bots carry on unchanged. Cars where the snow ends up less than 0.9 m deep are lifted with it. Deeper in they are buried.

## 33. The broken pond always keeps one firm side

Every sheet carries one car, but the 3.9 m shelf along the village shore never sinks, so the brief's rule that a route always exists holds even for the fourth car. Blown snow marks the shelf. The sheets float back for each round. Bots pick a lane before the pond from what can be seen: which sheets are still afloat and who is making for them.

## 34. The game will be called Slabfall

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

A direct clash in a register would change this; Kerbfall is the fallback, after the same checks. The game, exe, zip and documents now use Slabfall; only the repository keeps the working title. Godot names the save folder after the game, so a first start with no save of its own reads the one in the old folder and writes it to the new one. The old folder is never changed.

## 35. The departing plane runs on a timetable

Final Call's plane is placed from the clock alone and never waits or speeds up for the player, so a time means the same on every attempt. It swings wide of whatever has already come down. Getting a car's middle over the ramp counts as aboard: asking for a neat stop inside a moving plane would punish the best part of the job.

## 36. The job's avalanche is not piece A

Piece A lands in one place and stays. The job needs snow that follows the road, so it has its own: a wall of blocks placed from the chase distance alone, which runs only downhill and dies at the pond. It never drops further back than it can recover, so the run stays tense, but a car that keeps moving always gets away. Piece A stays up, because the raised road would hide the start of each run.

## 37. Bots plan their way through, instead of reacting to the next narrow place

A bot works out where across the road it may be now and still get past everything it can see, allowing 17 cm sideways per metre forward. If a real swerve would not get it there, counting the slide it is already in, it slows down. Braking any sooner cost it whole seconds a lap. Easy bots see 1.5 seconds ahead, hard ones 2.4. Over 24 matches this took head-on hits against wreckage from about 150 to about 20. Half of that came from right of way: where a pack cannot stay abreast, a bot on the blocked side lets the others go first, and it only turns off onto a side way it can still reach. It needs maps to be truthful: a stretch must cover the slopes at the ends of the wreckage, not only its middle. `test_balance` counts the hits.

## 38. Look back is a mirror

One camera serves four people, so nobody may turn it. A small mirror gives the player who asks the same knowledge and costs the others nothing.

## 39. The camera is lower than first planned

At 31 degrees and more, every map looked like a plan and the big pieces stood outside the picture. At 24 the chimney, wheel and tower are in view before they matter, as in the concept pictures. It tips down to 37 when the pack spreads, so cars do not cover each other. When pulling back is not enough it also moves over, sharing out the room at the edges, which took cars out of view from up to 5% of the time to none.

## 40. Everything is shown once behind the loading card

The renderer builds a shader the first time something is drawn, and the game stops while it does. Before a match starts, `WarmUp` therefore draws every effect, weapon, hidden wreck and look-back mirror for three frames while the loading card covers the screen, and `Sfx.prepare()` loads the map's sounds. It keeps one material of each effect, because the renderer drops a shader when the last material using it goes. The first load on a computer takes a little longer in return; the driver remembers the result for the next one. New effects that a map makes while racing belong in `WarmUp._effects()`; hidden parts of a map are found by themselves.

## 41. The knocked-out shoot from the camera, at a spot and not at a car

The camera belongs to everyone, so whoever is out may shoot from it but not turn it. The marker is a place on the road that keeps pace with the pack. A rocket is led to where the car under the marker will be if it changes nothing, then never corrects itself, so a driver who sees the ring can always get out of it. Rockets wear cars down and do not wreck a healthy one, and two players at the launcher share one rate of fire, so being out early is worth playing without deciding the round.

## 42. Twelve weapons that belong on a demolition site

Each new weapon had to be something a wrecking crew owns, do something none of the others do, and have a counter that can be seen. Oil slicks, homing missiles, mines, mortars, flamethrowers and shotguns were left out: every other combat racer has them.

## 43. One computer runs a networked match, the others drive ahead of it

The physics are not the same twice, so sending only button presses would drift apart. The host's computer therefore plays the whole match, and `GuestRunner` on the others shows it. So that steering answers at once, each joining computer runs the same car physics as far ahead of the host as its messages need to travel, and thirty times a second nudges its cars towards what the host says. Falls depend on time alone, so only their start is sent. The host has the last word on hits and knock-outs. Cars of others are predicted with their last known steering, which looks wrong for a moment when they swerve on a slow connection.

Copies of a different build refuse each other: `Net.build_mark()` is a fingerprint of all scripts. Party matches only for now.

## 44. Internet play without a server of our own

A computer behind a home router cannot be called from outside. The host gets a room code. Both sides ask a public STUN server how the internet sees them, leave that for each other on ntfy.sh, a free public notice board, and then send to each other at the same moment, which opens most routers. A router that speaks UPnP is asked to open a door as well. The notes are sealed with a key made from the code, so the board learns neither the code nor the addresses. Nothing costs money and nobody needs an account.

What it cannot do: two networks where one hands out a new door for every address (some mobile, office and shared connections) do not get through, and ntfy.sh promises nothing about staying up. A relay would solve the first, and needs an account and possibly money. The choice sits in `Room` and `Mailbox` only. Games on the same network never contact anything outside it.

## 45. Six cars, still a few per cent apart

The hatchback, van and hot rod each lead in something the first three do not: steering, brakes and getting away. Every one gives a little back elsewhere, so no car is the right answer on every map. Each has an outline you can name from above, because that is how the camera sees it, and the player's colour on its largest upper surfaces. Bots draw from the cars no person has picked, so a grid shows as many different ones as it can.
