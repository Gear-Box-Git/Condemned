# Design

This records what the owner's game plan shows, read in full with all 25 pictures. The plan wins on vision and look; the owner's written brief wins on rules. The pictures are private mock-ups and are not in this repository.

## The idea

Four drivers race through places marked for demolition. Lose, and you choose what falls on everyone else. Damage to the map lasts the whole match. "If you keep getting knocked out, you decide what the map becomes."

## Rules

- 1 to 4 players on one screen, bots fill to four.
- A round is about 40 seconds. A red line trails the pack; caught, wrecked or fallen cars are out. After 40 seconds the line closes in until one car is left.
- Last car 2 points, second 1. First to 8 wins. A tie for the lead at 8 or more plays a decider between the tied players.
- First out charges a big piece, A, B or C. Charges 1 and 2 crack it, the 3rd drops it. Second out drops something small. 5 seconds, then it picks for you.
- Then whoever is out takes the launcher on the helicopter that carries the camera. A marker in their colour moves over the road with the driving controls; fire sends a rocket from the camera to that spot, ringed for 1.35 seconds before it lands. Bots do it too. A new round ends it.
- 3 second warning and a red landing marker before a fall. Falls wreck cars.
- Cars are repaired each round. The map is not. Each piece always falls the same way. All 8 combinations leave a route.
- Simultaneous knockouts rank by progress. No charges on fallen pieces. Stuck and wrong-way cars are reset. Losing a controller pauses.
- Three charges on three pieces means the last piece tends to fall around round nine, near the end of a match.

## The look

"Real places, real materials and believable wreckage. The silly part is what the drivers do to it."

- **Light:** low warm sun, long soft shadows, slight haze, gentle vignette. Dusk on Last Ride and Final Call. Cold blue shade on Whiteout.
- **Colour:** muted, dusty surroundings. Saturated colour belongs to the four cars, shop awnings and the marker. This is what keeps the cars readable.
- **Cars:** true proportions, home-made armour bolted on, worn paint. Each has a silhouette you can name from behind:
  - Muscle car: long low coupe, boot spoiler, bull bar, side plates with rivets, a gun on the bonnet.
  - Pickup: cab with a rack of four round lamps, cables from rack to bed, crate and red drum in the bed, plank bumper.
  - Buggy: open tube frame, very large knobbly tyres, exposed engine at the back, visible driver, twin launcher boxes on top.
  - Hatchback: short and upright, square bolted arches, roof wing, spare wheel strapped to the roof, two taped lamps in front.
  - Van: tall slab sides, ladder, pipes and two horn speakers on the roof, barred back doors, plough blade in front.
  - Hot rod: narrow body between four bobbed guards, chopped cab, compressor standing out of the bonnet, side pipes, fuel drum on the tail.
- **Damage:** bonnet flips up and comes off, engine shows and burns, paint chips to bare metal, rust and soot. Pale smoke is a warning, black smoke is worse, flames are nearly out. Smoke rises off the road, never across it.
- **Wreckage:** brick breaks into chunks with ragged edges and rings of courses still showing; steel lattice bends; concrete shows bent bars. Every big piece needs standing, cracked and fallen versions.

## Camera

Behind and above the pack, looking forward along the track, 24 degrees down when the cars are close and up to 37 when they are spread out. All four cars sit in the middle of the picture with the next hazard visible beyond them. Never side-on.

## HUD

Heavy, wide sans-serif (Archivo, expanded). Top left: four chips, coloured tag then score on near-black. Top right: map name on near-black. Rounded coloured tag with a small pointer over each car. White discs with black rings and letters mark A, B and C. Nothing else during a race except the held weapon and charge count.

## Cars and weapons

| Car | Strength | Best on |
|---|---|---|
| Muscle car | fastest in a straight line | Final Call, Spillway |
| Pickup | heaviest, hardest to shove | Top Deck, Old Town |
| Buggy | grips and climbs rubble, better as the map gets worse | late rounds |
| Hatchback | sharpest steering | Whiteout, Last Ride |
| Van | strongest brakes, hard to shove | Blast Pit |
| Hot rod | quickest away, loose at the back | Old Town, Final Call |

The first three come from the game plan. The other three were added later at the owner's request.

| Weapon | What it does | Counter |
|---|---|---|
| Rivet gun | quick weak shots ahead, good for finishing a burning car | swerve, or hide behind another car |
| Dynamite | dropped behind, 2 s fuse, dents the road | steer round it, or shove its owner back |
| Ball and chain | trails; brake or turn hard to swing it | stay close behind, or well clear |
| Magnet | grabs loose panels and rubble, throws them forward | leave no litter near it, break its line |
| Wet cement | sticky patch, a small bump next round | go round; it helps nobody next round |
| Breaker | one big hit from the front bumper at close range | keep to the side |
| Road saw | a cutting disc rolls ahead and bounces off walls | change lane; it can come back to its owner |
| Tow hook | winches you up to the car ahead and holds it back; fire again to yank it aside | get scenery or another car across the cable |
| Thumper | slams the road, throwing every car near by outward | keep a few lengths away, or be in the air |
| Tipper | drops seven loose building blocks behind | go round, climb them in the buggy, or pick them up with a magnet |
| Crash cage | takes the harm of other weapons for a while | wear it down with cheap shots, wait, or ram |
| Girder | a beam out of both doors clouts cars alongside | get ahead or behind; walls and posts snap it |
| Camera rocket (knocked-out players) | hits the ringed spot | brake or change lane, or get under a roof |

Stray shots chip scenery.

As built (a car is wrecked at 100% damage):

| Weapon | Numbers |
|---|---|
| Rivet gun | 14 rivets, 4.5% each, 45 m |
| Dynamite | 2 sticks, 15 to 60% by distance, 6.5 m |
| Ball and chain | 9 s on a 4.4 m chain, 5 to 30% by closing speed; fire again lets it go |
| Magnet | pulls for up to 1.4 s from 15 m, throws up to 5 things at 5.5 to 11% each; always finds two scraps, more near litter and fallen pieces, tears off a panel that already hangs loose, and takes lit dynamite |
| Wet cement | 2 patches, costs about 8 m/s, no damage; sets into a 13 cm bump |
| Breaker | one blow of 40%, 2.3 m reach, 0.18 s wind-up |
| Road saw | 2 discs, 16% a bite, 19 m/s faster than the car, 3.4 s, 3 bounces, 2 bites |
| Tow hook | about 22 m reach, 5%, hauls for up to 2.4 s; the yank is 8% more; snaps at 30 m |
| Thumper | 2 slams, 4 to 15% by distance, 7.5 m, 0.24 s wind-up |
| Tipper | 2 loads of 7; 3.5% and 1.5 m/s a block, under half that for the buggy |
| Crash cage | 8 s, or until it has taken 50%; a rivet counts as 4.5%, and a third of the shove gets through |
| Girder | 7 s, 6 to 18% by closing speed, 1.9 m each side, an arm lasts 3 hits |
| Camera rocket | 4 to 17% by distance, 4.2 m; one each 3.6 s, shared by all who are out |

## Maps

Exact centre lines for all eight are in `data/track_plans.json`. Letters give what the late-round pictures show.

### Old Town
Warm afternoon, red and cream brick shops of two to four storeys, cobbled pavements, cracked asphalt with dashed white edges and yellow centre dashes, dusty lots. Boarded windows, fire escapes, awnings in red, blue, green and yellow, water tanks and air units on roofs, parked wrecks, curved lamp posts. Three blocks stand on the infield. Travel is anticlockwise, main straight along the south.
- **A Chimney:** stands on the infield before the east bend, falls south across the end of the straight. The shaft breaks into tubes with toothed ends; the rubble in front makes a ramp.
- **B Wrecking ball:** yellow crawler crane in the infield, inside the east bend. The infield block beside the chimney is flattened, opening a shortcut.
- **C Gas main:** crater early on the main straight with lifted slabs round the rim, so two cars no longer fit side by side.
- Job: flatten 5 marked buildings while rivals try to stop you.

### Spillway
Green valley, concrete dam with buttresses and streaks, brick gatehouses. Top road along the crest, big bends each side, low road past the outflow.
- **A Dam gate:** gap in the crest, wide waterfall; the low straight floods brown and four plank rafts replace it.
- **B Power pylon:** lattice tower across the uphill bend, one narrow way round.
- **C Turbine hall:** explodes, burning heap by the downhill road, debris on it.
- Job: outrun the flood to the top.
- As built: 401 m lap, about 18 s, with 12 m between the high and low roads. With the gate gone the crest has a 9 m gap: the near edge has heaved into a lip and the far side sits a metre lower, so any car clears it at 24 m/s, and resets put a car back far enough to reach that. The flood takes 73 m of the low road; four chained rafts, each 9.4 m wide, cross it in a gentle zigzag. The pylon leaves the outer 4 m of its bend. The hall throws two roof slabs on to the downhill, one to pass on the left and the next on the right.
- Job as built: High Water. Three waves run down the road from the dam, one a lap, each quicker than the last. The top of the climb is safe. The pylon, the hall and the gate come down ahead, one before each new danger, so the last lap has the jump and the rafts. The wave slows when it is close and hurries when it is far, so one mistake is not the end. Test bots take 48 to 51 seconds.

### Breaker's Beach
Pale sand, teal sea, palms, tyre stacks along the edge. A long rust and black hull lies over the north straight as a tunnel.
- **A Ship's bridge:** white tower slides off and lands beside the wavy south road, pinching it.
- **B Hull wall:** two plates fold out into ramps, opening the ship's side.
- **C Dockside crane:** yellow gantry comes down on the right bend, propeller in the road.
- Job: steal scrap before the tide. Ten loads of brass and copper, two yard drivers after you, 125 seconds. The hull is already cut open and both ways out hold loot, so it takes two laps; the sea runs up the beach meanwhile, floods the hull and slows cars, but stops short of the lower road.
- As built: 510 m lap. The bridge slides off the stern, tips over the side and ploughs across the sand; the lower road keeps its outer half. The hull plates open a second way out of the ship, up a sand drift and down the plates, which cuts inside the right bend under the crane and rejoins before the propeller. The crane's girders swing down but stay at least 3.5 m over both roads; its propeller blocks the inner half of the bend exit.

### Last Ride
Dusk funfair, strings of bulbs, striped tents, stalls. Flat figure of eight with a level crossing.
- **A Big wheel:** rolls off its stand through the crossing and lies flat, propped on its cabins, over the lower right bend. Drive the gaps.
- **B Roller coaster:** wooden section drops by the back straight, track across the verge, cars spilled.
- **C Carousel:** spins across the middle into the left loop and lies tilted.
- Job: stay ahead of the wheel for a lap. As built it is "Runaway Wheel": the coaster and the carousel fall ahead, and a mirror shows the wheel.
- As built: 417 m lap, about 16 s. The wheel takes 8 s to roll across and lie down. Two cabins stand in the road under it, each with a wide gap inside (5.8 m) and a tight one outside (3 m); the lattice is over 2.2 m up and thins out while a car is under it. The coaster leaves 7.9 m of the back straight with the fallen track as a bump across it. The carousel leaves 6.8 m of the left loop.

### Blast Pit
Ochre stepped quarry. High road along a ledge, low road with a kink.
- **A Rock face:** boulders the size of cars bury the top road; weave, or drop down the slope.
- **B Conveyor bridge:** breaks over the right bend, low gap to duck through.
- **C Dump truck:** yellow giant on its side across half the low road.
- Job: carry explosives down without a big hit.
- As built: 393 m lap. The high road is 10 m above the low one, and the climb back up is one in four. The landslide leaves three heaps to weave between and pours a ramp of scree down the drop, which any car can take. The broken conveyor leaves 6.9 m of the road under its raised half; it thins out while a car is beneath. The dump truck leaves 5.9 m on the inside.
- Job as built, "Handle with Care": two loads go from the high road to the pit floor, picked up and set down by slowing between the cones. Everything comes down between the two runs. A knock over 8 m/s, or a drop off the ledge, sets the load off and ends the job. The scree is safe with a load. Gold is 29 s; bots take 28 to 30 s.

### Top Deck
Overcast city. Two-storey car park roof, loop pinched in the middle, parked cars on the infield, guard hut.
- **A Roof slab:** the east half tilts down one floor; parked cars slide into a heap on the bend.
- **B Water tank:** red tank falls by the north-west corner; pools make it slippery.
- **C Spiral ramp:** collapses, rubble over the far bend.
- Job: push every parked car off.
- As built: 383 m lap, about 18 s, 20 with everything down. The slab folds in three as it drops 5.6 m, so the lap runs downhill, round a low far bend and back up. Cars on it ride it down; only the sliding parked cars wreck anyone. The pile leaves the outer 6.2 m of the bend, and the wall beside it is gone. The ramp's lift shaft falls across the end of the same bend and leaves the inner 6.4 m, so with both down it is a chicane. The tank leaves 7.5 m of the north road. Its four road pools and one infield pool take 45% of the grip.

### Whiteout
Ski village in low sun, log chalets with lit windows, snow banks and red poles. Longest track, four hairpins.
- **A Avalanche:** buries the top straight and a chalet; a higher snow road forms.
- **B Cable car:** tower falls, two red cabins on the bottom straight.
- **C Frozen pond:** breaks into sheets, each sinks after one car.
- Job, Beat the Avalanche: three laps, and on each a slide chases the car from the top straight to the far shore of the pond. The logs and the pond go on the second run, the cable car on the third. Medals are 90, 80 and 75.5 seconds; a test bot takes 74.7 to 78.3.
- As built: 583 m lap, about 28 s, 29 with everything down. Packed snow takes a little grip and the pond ice more. The avalanche lifts 84 m of the top straight by 4.7 m, and the chalet inside the first hairpin is gone. The two cabins lie on opposite sides of the bottom straight 37 m apart, each leaving nearly 7 m, so they make a slow S. The broken pond has two lanes of four sheets and a 3.9 m shelf along the village shore that never sinks.

### Final Call
Abandoned airport at sunset, terminal and round hangars. Wide fast triangle, runway along the south.
- **A Control tower:** topples over the runway, a gap at each end.
- **B Airliner:** snaps; the body is a one-car tunnel on the north-east road, a wing is a ramp on the runway.
- **C Fuel tanks:** blow up, burning fuel on the last bend sets cars alight.
- Job: catch a departing plane.
- As built: 536 m lap, about 22 s. Every piece leaves two ways. The tower snaps at the apron's edge, so there is a 5.9 m gap through the break and the open runway past the cab. The tunnel lane is 4.2 m wide and starts at the outer kerb; the apron road round it is wider and longer. The wing rises 1.75 m and is optional. The fuel burns over the inside half of the last bend: a crossing costs about a fifth of a car, the outer lane is clear and longer. The smoke leans away from the road.
- Job as built, Final Boarding: a cargo plane taxis round the lap at 19.5 m/s with a 170 m start and its ramp down, dropping freight on whoever is close. The fuel tanks, the tower and the airliner go off behind it as it passes. Drive up the ramp before it lifts off at 77 s. Medals at 70, 54 and 40 s; a test bot takes 26 to 37 depending on the car.

## Build order

Old Town with the chimney until racing is fun, then all systems, Last Ride, the other maps, Spillway and Whiteout last, then polish.
