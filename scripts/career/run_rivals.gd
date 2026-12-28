class_name RunRivals
extends RefCounted
## The eight drivers of a run, in order. Only data.
##
## "mark" is the distance in feet the player must reach, "strength" the rival's own pull
## (1 is a stock tractor), "trick" the one thing this driver does, for the pull to act out.

const ALL: Array[Dictionary] = [
	{"name": "RUSTY NAIL", "number": 3, "color": "9a6a3a", "mark": 110.0, "strength": 0.85,
			"trick": "bolts", "warns": "Sheds junk into your lane."},
	{"name": "MUD PIE MAE", "number": 8, "color": "6b4a2a", "mark": 135.0, "strength": 0.9,
			"trick": "mud", "warns": "Throws mud: stay out from behind her."},
	{"name": "OLD SMOKEY", "number": 44, "color": "4a4a4e", "mark": 160.0, "strength": 0.95,
			"trick": "smoke", "warns": "Smokes out the track ahead."},
	{"name": "GREEN MACHINE", "number": 21, "color": "3f8a3c", "mark": 185.0, "strength": 1.0,
			"trick": "ram", "warns": "Rams your back wheel."},
	{"name": "BLUE MULE", "number": 66, "color": "2b5fa8", "mark": 210.0, "strength": 1.03,
			"trick": "heavy", "warns": "Too heavy to shove around."},
	{"name": "HOT ROD HATTIE", "number": 13, "color": "d8622a", "mark": 235.0, "strength": 1.12,
			"trick": "launch", "warns": "Gone off the line, fades late."},
	{"name": "THE DEACON", "number": 7, "color": "1b1b20", "mark": 260.0, "strength": 1.1,
			"trick": "block", "warns": "Swerves in front of you."},
	{"name": "BIG BERTHA", "number": 1, "color": "5a3d8f", "mark": 290.0, "strength": 1.2,
			"trick": "champion", "warns": "The champion. Rams, blocks and never cools down."},
]
