# Changelog

Versions follow [semantic versioning](https://semver.org). 1.0.0 is the first complete public release.

## Unreleased

- Three more cars: a rally hatchback with the sharpest steering, a van with the strongest brakes and a plough, and a hot rod that is quickest away but loose at the back. Each has its own model, armour, damage and engine sound. Bots take cars nobody else has picked
- Play online: host a party match for the network and others see it in a list and join, or host over the internet and pass on a room code. Up to four computers, several people at each, bots in the empty seats. If somebody leaves, a bot drives on
- Knocked-out players take the launcher on the helicopter that carries the camera: they aim a marker in their own colour and fire rockets at the cars still racing. The first two out bring something down first. Every rocket's landing spot is ringed in time to dodge it, and bots use the launcher too
- Six more weapons, twelve in all, each with a counter: road saw, tow hook, thumper, tipper, crash cage and girder
- No more stutter: bots no longer hold the game up five times a second, and every effect, wreck and sound is made ready behind the loading card instead of the first time it is needed. `tools/stutter.sh` finds hitches on any map
- Bots see narrow places coming, move over in time and brake if they cannot, and queue for a gap that is too narrow to share, so they rarely run into fallen pieces
- The camera sits lower, so the skyline and the wreckage ahead are in view, and no car is cut off by the edge of the picture. Signs that hide a car turn glassy
- No car leaves the picture any more, not even alone on a side way, and things that would hide a car fade before they do, on old graphics cards too
- Look back opens a driving mirror in the player's colour
- Small drops warn for three seconds, like the big pieces
- Hard bots drop a piece when a rival is on course to be under it
- Player tags are always drawn over weapon labels
- Weapon labels of cars close together no longer cover each other, and carry the player's colour
- Pools on Top Deck are dark enough to spot, landslide dust no longer hides cars, and the button hints in menus have a backing
- The game is now called Slabfall. Settings, medals and progress from test builds under the working title, Condemned, carry over on the first start
- Shared interfaces for cars, maps, falling pieces, weapons, drivers, camera, sound and saves
- Match rules, arcade driving, bots, one shared camera, red line and HUD
- Old Town with the falling chimney: brick streets, shops, wrecks, a wrecking crane and six small drops
- Old Town's wrecking ball: a crane swings into the corner house, which comes down slab by slab and opens a rubble shortcut between the two straights
- Old Town's gas main: the main straight bulges, burns and blows into a crater that leaves one lane
- Old Town's infield is closed off by hoardings until the shortcut opens; trees stand clear of the camera
- Automatic tests for rules, saves, input, all eight track combinations and full bot matches
- Windows build: one self-contained exe, exported and played on Windows by an automatic check
- Sound: engines, tyres, impacts, weapons, demolition, match signals and a track in four stems, all synthesised by script
- Sound for the other four weapons, seven more building materials, damaged engines, landings, road surfaces and all eight map backgrounds
- Music: three more race tracks and a menu track; the music goes muffled while paused
- All six weapons with models, effects, counters and bot use: rivet gun, dynamite, ball and chain, magnet, wet cement and breaker. Pick-ups show what they give; dents and set cement stay until the match ends
- The pickup is a little quicker and grips better, so all three cars win about as often in bot matches. `tools/car_balance.sh` measures this on any map
- The tow from the car ahead lasts long enough to get past, and the front of the grid starts on the outside of the first bend. The quicker inside places stand a little further back. All four places now win about as often in bot matches over the eight maps
- Bots move out of line when a car with a breaker or rivet gun is close behind them
- Last Ride: a dusk funfair on a figure of eight. The big wheel rolls through the crossing, the coaster folds over the back straight, the carousel waltzes into the left loop.
- Breaker's Beach: a long loop through a scrapped ship. The bridge slides off and pinches the lower road, the hull's side folds down into a way out, and a gantry crane drops a propeller on the right bend
- Breaker's Beach solo job, Before the Tide: steal ten loads of brass and copper while the sea floods the ship
- Blast Pit: a stepped quarry with a steep climb. A landslide buries the high road in boulders and opens a way down the scree, a conveyor snaps over the right bend, and a runaway dump truck rolls onto the low road.
- Blast Pit's solo job, Handle with Care: take two loads of explosives down to the pit floor without a hard knock
- Top Deck: a pinched loop on a car park roof. Half the roof tilts down a floor and its parked cars pile up on the bend, a water tank bursts and leaves slippery pools, and a spiral ramp comes down on the far bend
- Final Call: an abandoned airport at sunset, a wide fast triangle. The control tower falls across the runway, the airliner blows apart into a tunnel and a ramp, and the fuel tanks set the last bend on fire.
- Spillway: over the crest of a dam, down the valley and back up. The gate bursts and leaves a jump above and rafts on a flooded road below, a pylon pinches the uphill bend, and the turbine hall blows up over the downhill
- Whiteout: a ski village with four hairpins on packed snow. An avalanche buries the top straight and a chalet and leaves a higher road, the cable car tower drops two cabins on the bottom straight, and the pond breaks into sheets that each sink behind one car
- Solo job on Spillway, High Water: beat three waves to the top of the climb while the map comes down ahead of you
- Party matches with empty seats, the four-map Cup, Practice with pieces to drop and raise, a framework for Solo Jobs with three medals, and a playable tutorial
- Paint and armour looks that medals unlock
- Solo job in Old Town, Five to Flatten: ram five marked houses until they collapse while two rivals hunt you
- Solo job in Last Ride, Runaway Wheel: the big wheel follows you round the lap while the coaster and the carousel come down ahead. A mirror shows how close it is
- Menus for keyboard, controller and mouse: title, modes, players and cars, map select with previews, results, settings, controls and credits
- Remappable controls, two colour-blind palettes, player shapes, rumble, shake, sound, full screen and quality settings
- Pause menu; losing a controller pauses until it is back or another device or a bot takes the car
- Saves tested by killing the game while it writes
- Solo job on Top Deck, Clear the Roof: shove eight parked cars out through the gaps in the wall without going over with them
- Solo job in Final Call, Final Boarding: chase the last plane out round the airport while it comes down, and drive up its ramp before it takes off
- Solo job in Whiteout, Beat the Avalanche: outrun three slides from the top of the mountain to the pond
