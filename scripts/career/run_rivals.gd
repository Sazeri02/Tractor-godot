class_name RunRivals
extends RefCounted
## The eight drivers of a run, in order. Only data.
##
## mark          feet the player has to get past
## trick         the one thing this driver does: a name for RivalHabit.make()
## health        ordinary hits it takes to wreck them
## wait, aim     seconds between rams, and how well they steer (0 to 1)
## cruise        metres each second they like to go
## mix           chance of cash, water, bales, car and mud at each spot on the track
## dusk          pulled under the lights
## size          1 is an ordinary tractor; RivalLook draws the champion this much bigger

const ALL: Array[Dictionary] = [
	{"name": "RUSTY NAIL", "number": 3, "color": "9a6a3a", "mark": 100.0, "health": 3.0, "wait": 3.6, "aim": 0.6, "cruise": 5.6,
			"trick": "bolts", "warns": "Sheds junk into your lane.", "mix": {"bales": 0.4, "water": 0.7}},
	{"name": "MUD PIE MAE", "number": 8, "color": "6b4a2a", "mark": 135.0, "health": 4.0, "wait": 3.0, "aim": 0.7, "cruise": 6.0,
			"trick": "mud", "warns": "Slings mud in front of you.", "mix": {"mud": 0.35, "bales": 0.35}},
	{"name": "THE MAGPIE", "number": 66, "color": "2b5fa8", "mark": 175.0, "health": 4.0, "wait": 3.4, "aim": 1.0, "cruise": 6.6,
			"trick": "thief", "warns": "Grabs every money bag before you can.", "mix": {"bales": 0.6, "cash": 1.0}},
	{"name": "GREEN MACHINE", "number": 21, "color": "3f8a3c", "mark": 205.0, "health": 6.0, "wait": 1.5, "aim": 0.85, "cruise": 7.2,
			"trick": "ram", "warns": "Rams your back wheel, again and again.", "mix": {"bales": 0.4, "car": 0.3}},
	{"name": "HOT ROD HATTIE", "number": 13, "color": "d8622a", "mark": 250.0, "health": 6.0, "wait": 2.6, "aim": 0.9, "cruise": 8.0,
			"trick": "fire", "warns": "Never sit behind her. Her exhaust cooks you.", "mix": {"bales": 0.6, "water": 0.4}},
	{"name": "OLD SMOKEY", "number": 44, "color": "4a4a4e", "mark": 290.0, "health": 7.0, "wait": 2.2, "aim": 0.9, "cruise": 8.8,
			"trick": "smoke", "warns": "Smokes out the track ahead.", "mix": {"car": 0.6, "bales": 0.3}},
	{"name": "THE DEACON", "number": 7, "color": "1b1b20", "mark": 335.0, "health": 9.0, "wait": 1.8, "aim": 1.0, "cruise": 9.6,
			"trick": "block", "dusk": true, "warns": "Swerves in front of you and stays there.", "mix": {"bales": 0.5, "car": 0.3, "water": 0.45}},
	{"name": "BIG BERTHA", "number": 1, "color": "5a3d8f", "mark": 390.0, "health": 14.0, "wait": 1.2, "aim": 1.0, "cruise": 10.5,
			"trick": "champion", "size": 1.5, "dusk": true, "warns": "The champion. Rams, blocks and throws junk.",
			"mix": {"bales": 0.4, "car": 0.35, "mud": 0.15, "water": 0.5}},
]
