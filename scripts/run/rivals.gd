class_name Rivals
extends RefCounted
## The eight pulls of a run, in order. Each rival's data:
##   name, color     who it is
##   mark            feet the player has to reach
##   health          hits it takes to wreck, counted in ordinary hits
##   wait, aim       seconds between attacks, and how well it steers (0 to 1)
##   cruise          metres each second it likes to go
##   habit           a name for RivalHabit.make()
##   brag            one line before the pull
##   mix             how much stands on the track: cash, water, bales, car, mud (0 to 1)
##   scene           "day" or "dusk"

const LADDER: Array[Dictionary] = [
	{"name": "RUSTY NAIL", "color": Color("9a6a3a"), "mark": 95.0, "health": 4.0, "wait": 3.4, "aim": 0.55, "cruise": 5.6,
		"brag": "Never been past 95 feet. Never been sober either.", "mix": {"bales": 0.5}},
	{"name": "THE MAGPIE", "color": Color("38424f"), "mark": 130.0, "health": 4.0, "wait": 3.6, "aim": 0.9, "cruise": 6.0,
		"habit": "thief", "brag": "Takes every bag you leave lying.", "mix": {"cash": 1.0, "bales": 0.6}},
	{"name": "GREEN MACHINE", "color": Color("3f8a3c"), "mark": 170.0, "health": 6.0, "wait": 2.0, "aim": 0.8, "cruise": 6.6,
		"brag": "Rams first. Asks nothing.", "mix": {"bales": 0.6, "car": 0.25}},
	{"name": "MUD QUEEN", "color": Color("6b4a33"), "mark": 215.0, "health": 6.0, "wait": 2.4, "aim": 0.8, "cruise": 7.2,
		"brag": "Brought her own mud.", "mix": {"mud": 0.7, "bales": 0.2}},
	{"name": "SCRAP KING", "color": Color("8d8f96"), "mark": 265.0, "health": 8.0, "wait": 1.8, "aim": 0.85, "cruise": 8.0,
		"brag": "Parks cars where you want to drive.", "mix": {"car": 0.8, "bales": 0.2}},
	{"name": "DRY SPELL", "color": Color("d0a24a"), "mark": 320.0, "health": 8.0, "wait": 1.8, "aim": 0.9, "cruise": 8.8,
		"brag": "Drank all the water before you came.", "mix": {"water": 0.2, "bales": 0.7, "cash": 1.0}},
	{"name": "NIGHT TRAIN", "color": Color("23508c"), "mark": 385.0, "health": 10.0, "wait": 1.4, "aim": 0.95, "cruise": 9.6,
		"scene": "dusk", "brag": "You hear it before you see it.", "mix": {"bales": 0.5, "car": 0.4}},
	{"name": "BIG BERTHA", "color": Color("5a3d8f"), "mark": 470.0, "health": 16.0, "wait": 1.1, "aim": 1.0, "cruise": 10.5,
		"scene": "dusk", "champion": true, "brag": "Champion for eleven years. Nobody has seen her stop.",
		"mix": {"bales": 0.4, "car": 0.35, "mud": 0.2}},
]
