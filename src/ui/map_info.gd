class_name MapInfo
extends RefCounted
## What the menus say about each map without loading it.
## Preview pictures: assets/previews/ID.webp, 960x540, made with tools/make_preview.sh.

const MAPS := {
	&"old_town": [
		"Old Town", "One easy loop of brick streets. Everything falls where you'd expect.",
		"Chimney", "Wrecking ball", "Gas main"
	],
	&"spillway": [
		"Spillway", "A dam road on two levels. Break the dam and the bottom half goes under.",
		"Dam gate", "Power pylon", "Turbine hall"
	],
	&"breakers_beach": [
		"Breaker's Beach", "An old ship is being cut up on the sand. The road runs through its hull.",
		"Ship's bridge", "Hull wall", "Dockside crane"
	],
	&"last_ride": [
		"Last Ride", "A closing funfair at dusk. A figure of eight, so the pack meets itself.",
		"Big wheel", "Roller coaster", "Carousel"
	],
	&"blast_pit": [
		"Blast Pit", "A quarry with a high road and a low one. What's blasted at the top comes down.",
		"Rock face", "Conveyor bridge", "Dump truck"
	],
	&"top_deck": [
		"Top Deck", "A race on a car park roof. Half of it can drop to the floor below.",
		"Roof slab", "Water tank", "Spiral ramp"
	],
	&"whiteout": [
		"Whiteout", "A ski village under a loose mountain. Long, twisty and icy.",
		"Avalanche", "Cable car", "Frozen pond"
	],
	&"final_call": [
		"Final Call", "An abandoned airport at sunset. The widest and fastest track.",
		"Control tower", "Airliner", "Fuel tanks"
	],
}


static func title(id: StringName) -> String:
	return MAPS[id][0]


static func blurb(id: StringName) -> String:
	return MAPS[id][1]


static func piece(id: StringName, i: int) -> String:
	return MAPS[id][2 + i]


static func preview(id: StringName) -> Texture2D:
	var path := "res://assets/previews/%s.webp" % id
	return load(path) if ResourceLoader.exists(path) else null


## First map that can be played, from `wanted` if possible.
static func playable(wanted: StringName) -> StringName:
	if GameMap.exists(wanted):
		return wanted
	for id in GameMap.IDS:
		if GameMap.exists(id):
			return id
	return GameMap.IDS[0]
