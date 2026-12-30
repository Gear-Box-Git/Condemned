# Interfaces

How the systems meet. Build against these and you can work in parallel. Changing one needs its own pull request that updates this file.

Units are metres, seconds, radians. Forward is -Z, up is +Y. Physics runs at 60 Hz. `player` is 0 to 3.

```
MatchScene ── MatchRunner ─┬─ GameMap ─ RouteMap ─ TrackLine
                           │      └─ DemolitionPiece A B C, SmallDrop
                           ├─ Car x4 ─ CarSpec, CarDamage, CarVisual, Weapon
                           ├─ HumanDriver / BotDriver ─► CarInput
                           ├─ RedLine, ChaseCamera, WeaponPickup
                           └─ MatchRules (no nodes)
Menus ─► Flow.play(GameConfig) ─► MatchScene ─► MatchRunner.finished ─► results screen
Bus (events) ─► Hud, Sfx, camera shake, rumble        Saves (settings, bindings, medals)
```

## Rules: `src/core/match_rules.gd`

Plain object, no clock, no scene. `start_round()`, `knock_out({player: progress})`, `plant_charge(player, piece)`, `use_small_choice(player)`. Read `points`, `alive`, `pending`, `charges`, `fallen_mask()`, `match_winner`. Every rule change starts here with a test.

**Mask:** bit 0 is A, bit 1 is B, bit 2 is C, set when that piece is down. Used everywhere.

## Events: `Bus` in `src/core/bus.gd`

Systems emit and listen here, and never call each other. Add a signal when you need one; do not change the arguments of an existing one.

## Driving: `CarInput`

`throttle`, `brake`, `steer`, `handbrake`, `fire`, `look_back`. Anything that drives a car fills one of these: `HumanDriver.poll(input)`, `BotDriver.poll(input, rivals, dt)`.

## Cars: `src/car/`

- `CarSpec.get_spec(id)`: handling numbers for `muscle`, `pickup`, `buggy`, `hatch`, `van`, `rod`. A new car needs a row here, a model, a smoke and a weapon place in `CarModel`, an engine in `CarVoice` and a line on the players page; `test_car_model` says what is missing.
- `Car.take_hit(world_point, world_direction, amount, attacker)`: the only way to hurt a car. `amount` is a share of a whole car, so 1.0 wrecks it. `attacker` is a player or -1.
- `Car.drag_factor` (0 to 1): set each tick while on something sticky.
- `Car.race_s`: distance raced, never wrapped. Compare cars with this.
- `Car.spot`: where it is on the route (`s`, `lateral`, `branch`, `off_road`).
- `CarDamage`: zones front, rear, left, right. Penalties are capped by `MAX_PENALTY`.
- `CarVisual`: everything drawn. Methods `pose`, `dent`, `set_damage`, `detach_panel`, `set_brake_lights`, `set_wreck`, `repair`, `weapon_mount`. The base class is a grey box; `CarModel` (`src/car/car_model.gd`) is used when `assets/cars/ID.glb` exists.

Car model file: origin on the ground between the wheels, nodes `body`, `bonnet`, `boot`, `side_l`, `side_r`, `wheel_fl`, `wheel_fr`, `wheel_rl`, `wheel_rr`, `engine` (seen once the bonnet is off) and optionally `arm_*` and `shock_*`, which follow the wheels. Hubs must match `CarSpec.wheel_position()`.

Collision layers: 1 ground (wheels ride it), 2 scenery (walls; wheels ride it too, and the camera fades it), 4 cars, 8 debris. A body with meta `rough` costs grip and pace. Meta `slick` (0 to 1) is the share of grip that water or ice takes away. A body with meta `fade` naming a node lets the camera make that node glassy when it hides a car.

## Track: `src/track/`

- `TrackLine`: a smooth line with `point(s, lateral)`, `tangent`, `right`, `curvature`, `project(pos, hint)`.
- `TrackLine.follow(height)`: when the ground itself sinks or rises, move the line with it. Distances do not change.
- `RouteMap.main`: the closed centre line, the ruler for progress.
- `RouteMap.add_branch(id, points, half_width, needs_down, needs_up)`: another road, open for some masks. Its length is mapped onto the main line between where it leaves and rejoins. It must skip less than half a lap.
- `RouteMap.add_stretch(s_from, s_to, needs_down, needs_up)`: changes part of the main line: `lat_min`, `lat_max` (what is still drivable), `speed_min` (jumps), `speed_max`, `closed` (only a branch leads on).
- `RouteMap.grip`: share of usual grip on this map's road, 1 by default. Bots brake earlier for corners by it.

Bots, resets and tests use only this. If a map describes its routes truthfully, bots can drive it.

`RoadBuilder.sweep(line, profile)` makes roads, kerbs and walls along a line. UVs are in metres.

## Maps: `src/map/game_map.gd`

A map is `maps/ID/ID.gd` extending `GameMap`. In `build()` it must set `title`, `routes`, `start_s`, three `pieces` in order A, B, C, `small_drops` (at least 6), and `pickups`. It may tune `line_pace`, `camera_pitch`, `camera_near`, `camera_far`, `kill_y`, `lost_beyond`, and restore moving parts in `on_round_start()`. IDs are in `GameMap.IDS`; `GameMap.plan(ID)` gives the centre line from the game plan.

Override `lane_for(car, s, state, margin)` only when cars use up the road, like ice that carries one car. It may tell a bot what a driver could see, and nothing more.

## Falling pieces: `src/map/demolition_piece.gd`

States: STANDING, WARNING (3 s, marker shown), FALLING, DOWN. The base runs them. A piece sets `index`, `title`, `fall_seconds`, `landing_zone`, `badge_standing`, `badge_down` and overrides:

| Method | Job |
|---|---|
| `_show_cracks(stage)` | look after 0, 1 or 2 charges |
| `_pose(t)` | place every moving part at `t` seconds. **Depends on `t` alone** |
| `_hazards(t)` | boxes that wreck cars at `t` |
| `_set_down(down)` | swap collision and art between standing and wreckage; must work both ways |
| `impacts()` | `[[t, position, strength], ...]` for dust, sound and shake |

The piece also adds the branches and stretches its fall creates. `maps/old_town/chimney.gd` is the worked example.

`SmallDrop` is the same idea for signs and barrels: `_pose(t)` from 0 to 1, then `_land()`. It may stand on a part of the map that moves: give it the transform of that part (`TopDeck` does).

## Weapons: `src/weapons/`

`src/weapons/ID.gd` extends `Weapon`: set `ammo` and `cooldown`, override `_use()`, `_automatic()` if held, and `bot_wants_fire(rivals)`. For something that goes on after the button (a ball on its chain, a pulling magnet) set `active`, do the work in `_running(dt, pressed)`, and set `ammo` to 0 when it ends. Add the ID to `Weapon.ids()`, its models to `tools/blender/build_weapons.py`, how it sits on a car to `WeaponRig` and how it looks on a pick-up to `WeaponArt.DISPLAY`.

- Spawn things under `world`; it is cleared each round except for nodes in the group `keep`.
- Hit cars with `Blow.strike(car, at, dir, damage, shove, spin, attacker)`. It respects the short shield after a reset, and heavy cars move less. `Blow.gap(car, point)` is the distance from the bodywork.
- Marks on the road extend `GroundPatch`: the mesh follows the ground, and it goes when the ground under it falls. Keep them under about 15 cm so every route stays open.
- Chip scenery with `Chips.spawn(world, at, normal, strength)`.
- Put anything bots should drive round in the group `bot_avoid` with meta `avoid_radius`. With meta `avoid_owner` that player's bot ignores it; with `avoid_only` no other bot heeds it. `LaneWarning` uses the second to move bots out of line with a breaker or rivet gun behind them.
- Any `RigidBody3D` in the group `magnetic` can be grabbed by a magnet. Meta `bite` is the damage it does when thrown.
- `Bus.weapon_moment(weapon, what, at, strength)` says what happens after the trigger, for sound and rumble:

| Weapon | Moments |
|---|---|
| `rivet_gun` | `chip` |
| `dynamite` | `land` |
| `ball_and_chain` | `drop`, `hit`, `clang` (scenery), `release` |
| `magnet` | `hum`, `grab`, `throw`, `hit` |
| `wet_cement` | `pour`, `splash`, `set` |
| `breaker` | `charge`, `hit`, `miss` |
| `road_saw` | `launch`, `bounce`, `bite`, `break` |
| `tow_hook` | `fire`, `latch`, `yank`, `snap` |
| `thumper` | `charge`, `slam`, `miss` |
| `tipper` | `dump`, `knock` |
| `crash_cage` | `deploy`, `block`, `drop` |
| `girder` | `extend`, `hit`, `snap` |
| `camera_rocket` | `ready`, `launch`, `hit` |

A held weapon can take a blow meant for its car: `Weapon.absorb(damage)` returns true when it does. `Blow.strike` asks, so ramming and falling pieces are not affected.

**Camera rockets.** `MatchRunner` puts a `Gunner` (`src/match/gunner.gd`, group `gunners`) in the world for each player who is out and has no choice open. It is the aiming point, moved in race distance and side by that player's `Car.input` or by its own bot logic, and the HUD draws the marker there. It launches a `CameraRocket`, whose path depends on time alone. Off when weapons are off.

**Networked matches.** The host simulates; a joining computer only shows weapons. A node under `world` that lasts (a stick, a ball, a dent, not an effect) joins the group `net_prop` and has `net_kind()`, `net_args()` (plain values, no objects) and a static `net_make(runner, args)` that builds a copy which hits nothing and emits nothing. Add the kind to `NetProps.KINDS`. Optional: `net_anchor()` is the player whose car it hangs on, `net_state()` and `apply_net_state(state)` carry extras, and `net_still()` returning true means the copy finds its own place. Transforms, `Fx`, `Chips`, `Tracer` and the weapon signals are sent for you. `Car.replica` is true where a car is only a prediction.

`WeaponPickup.offer` is the weapon a pick-up will give. It follows from the slot, the round and how often it was taken, so tests repeat.

## Look back: `LookBack`

The shared camera never turns round. While a person holds look back, a small mirror in their colour opens down their side of the screen. A mode with a mirror of its own puts it in the group `job_mirror`, and then these stay shut.

## Camera: `ChaseCamera`

Reads the map's main line and the live cars. Nothing else moves it. It centres on the outermost cars, so one car alone on a side way stays in the picture. If pulling back is not enough it slides over until the pack is evenly placed. Give a body the meta `fade` (a node) to have that node turn glassy when it is about to hide a car; the fallback renderer cannot fade, so there it leaves only its shadow. Shake it with `Bus.camera_shake`.

## Sound: `Sfx`

It listens to `Bus` itself, so most systems never call it.

- `Sfx.play(event, position, strength)`: any event in `SoundBank.EVENTS`; leave the position out for menus and signals. Unknown names only warn.
- `Sfx.loop_on(node, loop, level, pitch)`: a long noise that follows a node: `fire`, `gas_flame`, `water`, `slide`, `steel_roll`, `jet`. Call it when the level changes; 0 stops it.
- `Sfx.play_music(track)`, `Sfx.stop_music()`, `Sfx.set_music_intensity(0..1)`: rounds start the map's track by themselves and damage builds it up. With no map loaded, the menu track plays as long as the intensity is above 0.
- `Bus.weapon_moment(weapon, what, at, strength)`: what a weapon does after the trigger. `Sfx.MOMENTS` lists the pairs it answers.

**A new map** needs no sound code. Its line in `SoundBank.MAPS` already names the track, the ground on and off the road, and for A, B and C the material, extra sounds and what keeps burning or pouring afterwards. Correct the line if the fall you build differs. The landing sounds come from `impacts()`; do not also emit `Bus.explosion` for a piece that is `gas` or lists `explosion`. A body with meta `surface` (`snow`, `ice`, `sand`, `plates`, `boards`, `wet`, `rubble`) changes the tyre noise on it.

## Launching a mode: `Flow`

Menus fill a `GameConfig` and call `Flow.play(config)`. `MatchScene` makes the runner for `config.mode`, adds the HUD, pause menu and results screen, and starts it. The runner emits `finished(result)` once. `Flow.to_menus(screen)` goes back. A runner never pauses the tree or changes scene itself. `Flow.cup` holds the cup being played between maps.

## Modes: `src/modes/`

`Modes.create_runner(config)` gives the runner for `config.mode`. All of them are `MatchRunner`s, so HUD, camera and sound need no special cases. A seat set to `DEVICE_EMPTY` has a parked car and no driver; `config.seats()`, `humans()` and `fill_with_bots(n)` help. Rules need at least two seats.

| Mode | Runner | Ends when |
|---|---|---|
| party, cup | `MatchRunner` | someone wins the match |
| job | `JobRunner` | the job is done or failed |
| practice | `PracticeRunner` | the player leaves; no result |
| tutorial | `TutorialRunner` | the last step; sets progress `tutorial_done` |

`FreeRunner` is the base for the last three: no points, no red line, and cars that go out return. Override `_go`, `_tick_racing`, `_tick_over`, `_on_out` or `_cause_of` to change what racing means. `ModeHud` draws what these modes say.

**Cup.** `Cup.new(four map ids, base config)`, then `next_config()`, play it, `record(result)`, until `is_over()`. Read `table`, `standings()`, `champions()`. `Cup.draw_maps(seed)` picks four.

**Solo jobs.** A map's job is `maps/ID/job.gd` extending `SoloJob`; `Jobs.for_map(ID)` finds it, or gives null. In `_init()` set `title`, `goal`, `targets` (bronze, silver, gold), `unit`, `lower_is_better`, and if needed `rivals`, `time_limit`, `steps_total`, `always_armed`. Then override what the job needs:

| Method | Job |
|---|---|
| `_begin()` | build markers and moving parts under `runner.world`, in group `keep` |
| `_tick(dt)` | watch progress; call `step_done()`, `complete()` or `fail(why)` |
| `score()` | time or steps by default |
| `marks()` | world points the HUD rings, with arrows when off screen |
| `_on_hit(strength)`, `_on_player_out(cause)`, `_on_time_up()`, `_on_caught()` | events |

`rival_driver(car)` can give rivals their own driver; `HunterDriver` rams the player when near. `softness` is the share of each blow the player feels. `maps/old_town/job.gd` is the worked example.

`start_chase(behind, pace)` runs something after the player: a flood, a wheel, an avalanche. Draw it from `chase_s`. The result adds `medal`, `score`, `best`, `done`, `improved`, `lines` and `unlocked` (look ids). Tests check every job's facts through `problems()`.

**Looks.** `Looks.paints()` and `armours()` list `{id, title, medals}`. `is_paint_unlocked(id)` and `is_armour_unlocked(id)` compare with the medals won. `Looks.apply(visual, look)` dresses a car. Looks never change handling, and paint keeps the player's colour on most of the car.

## Menus: `src/ui/`

`MenuHost` holds a stack of `MenuScreen`s and is used by both the main menus and `PauseMenu`. A page overrides `build()` and, if a `MenuList` is not enough, `nav(action, device)`, where the action is up, down, left, right, accept or back. `UiStyle` has the fonts, colours and slabs. `Seats` is the joining logic, without nodes.

- Player colours: always `Palette.player(p)`, never `GameConfig.PLAYER_COLOURS`, so colour-blind sets work. Warnings: `Palette.warning()`.
- Button names: `KeyNames.text(device, action)`.
- `MatchRunner.set_driver(player, device)` hands a car to another device or a bot in the middle of a round.
- **A new map** needs its picture: `tools/make_preview.sh ID` writes `assets/previews/ID.webp`. Its name, sentence and piece names are in `src/ui/map_info.gd`. It opens in the menus as soon as `maps/ID/ID.gd` exists.
- Pictures of every page: `tools/menu_capture.sh DIR`.

## Saves: `Saves`

`setting(key)`, `set_setting(key, value)`, `bindings_for(device)`, `bind(device, action, code)`. Solo jobs: `medal(map)`, `best(map)`, `record_job(map, medal, score, lower_is_better)`, `medal_total()`. Other facts: `progress(key, none)`, `set_progress(key, value)`. Looks picked: `look(player, car)`, `set_look(player, car, look)`. Which looks are unlocked is worked out from the medals, never stored.

```
{ "version": 1, "settings": {}, "bindings": {"keys1": {}, "keys2": {}, "pad": {}},
  "medals": {"old_town": {"medal": 0-3, "best": 41.2}},
  "looks": {"0_muscle": {"paint": "id", "armour": "id"}},
  "progress": {"tutorial_done": true}, "setup": {last choices in the menus} }
```

Always write through `save_file()`: it writes a temporary file, checks it, keeps a backup and swaps.

## Materials: `MatLib`

Models carry material names only. `MatLib.apply(node)` swaps in `assets/materials/NAME.tres`. UVs on models are in metres.

## Tests

`tests/run.tscn` runs every `tests/test_*.gd`. `test_maps` and `test_falls` pick up a new map as soon as its folder exists: eight combinations on paper, a clear road, bots lapping each one, and identical falls.
