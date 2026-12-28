class_name Parts
extends RefCounted
## Everything that can be bolted on, and the tractors a run can start with. Only data.
##
## A tractor's driving is a flat set of numbers, DEFAULTS. A part multiplies some ("x"),
## adds to others ("add"), and the pull reads the result from RunState.stats().

const DEFAULTS := {
	# Multipliers on the pull's own values.
	"pull": 1.0,      # engine force
	"top": 1.0,       # top speed
	"lift": 1.0,      # how hard the gas lifts the nose
	"steer": 1.0,     # sideways speed
	"grip": 1.0,
	"ram": 1.0,       # how hard you hit the rival
	"sled": 1.0,      # how hard the sled holds back
	"heat": 1.0,      # how fast the engine heats under gas
	"cool": 1.0,      # how fast it cools off the gas
	"cash": 1.0,      # money earned per foot
	# Added. The engine blows somewhere near this heat.
	"heat_limit": 100.0,
	# Traits: 0 means off. Stacking the same trait makes it stronger.
	"wheelie_bars": 0.0,  # cannot flip over backwards
	"plough": 0.0,        # obstacles do not slow you
	"nose_cash": 0.0,     # money x(1 + this) while the front wheels are up
	"redline_cash": 0.0,  # money x(1 + this) while heat is above 70
	"ram_cash": 0.0,      # dollars for each hit on the rival
	"second_wind": 0.0,   # blow-ups survived, one per point, then the part is gone
	"cool_burst": 0.0,    # letting go drops this much heat at once
	"launch": 0.0,        # seconds of double pull at the start
	"last_gasp": 0.0,     # pull x(1 + this) once heat is above 85
	"bale_cooling": 0.0,  # heat removed by smashing through an obstacle, which also pushes you on
	"spool": 0.0,         # extra pull, times this, once the gas has been held for 1.8 seconds
	"magnet": 0.0,        # money bags this near slide over, in metres
}

## "gold" parts are stronger and are bought, not picked for free.
const ALL := {
	"nitrous": {"name": "NITROUS BOTTLES", "good": "Much more pull.", "bad": "Runs much hotter.", "x": {"pull": 1.3, "heat": 1.35}},
	"blower": {"name": "BIG BLOWER", "good": "More pull, nose up crushes cars.", "bad": "Can flip you.", "x": {"pull": 1.2, "lift": 1.5}},
	"bars": {"name": "WHEELIE BARS", "good": "Nose rides up and crushes cars, no flipping.", "bad": "Nose up steers badly.", "x": {"lift": 1.55}, "add": {"wheelie_bars": 1}},
	"duals": {"name": "DOUBLE REAR TIRES", "good": "Grips and hits hard.", "bad": "Steers like a barn.", "x": {"grip": 1.3, "ram": 1.5, "steer": 0.6}},
	"skinnies": {"name": "SKINNY FRONTS", "good": "Faster, darts across the track.", "bad": "Hits soft.", "x": {"steer": 1.7, "top": 1.15, "ram": 0.5}},
	"plow": {"name": "SNOW PLOW", "good": "Smash through anything.", "bad": "Heavy and slow.", "x": {"top": 0.85, "lift": 0.7}, "add": {"plough": 1}},
	"hubs": {"name": "SPIKED HUBS", "good": "Hit twice as hard.", "bad": "Weaker pull.", "x": {"ram": 2.0, "pull": 0.95}},
	"bounty": {"name": "BOUNTY PLATE", "good": "Every hit pays $150.", "bad": "The plate is heavy to steer.", "x": {"steer": 0.85}, "add": {"ram_cash": 150}},
	"wheelie": {"name": "SHOWMAN'S SEAT", "good": "Nose flies up, triple money while it is.", "bad": "Easy to flip.", "x": {"lift": 1.65}, "add": {"nose_cash": 2.0}},
	"pipes": {"name": "STRAIGHT PIPES", "good": "Triple money in the red.", "bad": "Runs hotter.", "x": {"heat": 1.2}, "add": {"redline_cash": 2.0}},
	"junk_turbo": {"name": "JUNKYARD TURBO", "good": "Huge pull.", "bad": "Blows much sooner.", "x": {"pull": 1.45}, "add": {"heat_limit": -22}},
	"iron_block": {"name": "IRON BLOCK", "good": "Takes far more heat.", "bad": "Weaker pull.", "x": {"pull": 0.9}, "add": {"heat_limit": 25}},
	"nose_weights": {"name": "NOSE WEIGHTS", "good": "Nose stays down, steers true.", "bad": "Heavier sled.", "x": {"lift": 0.55, "sled": 1.06, "steer": 1.15}},
	"water": {"name": "WATER JETS", "good": "Let go and the heat drops fast.", "bad": "Weaker pull.", "x": {"pull": 0.93}, "add": {"cool_burst": 30}},
	"ether": {"name": "ETHER START", "good": "Rockets off the line for 4 seconds.", "bad": "Runs hotter.", "x": {"heat": 1.1}, "add": {"launch": 4.0}},
	"radiator": {"name": "BALE SCOOP", "good": "Smashing things cools and pushes you.", "bad": "Steers heavier.", "x": {"steer": 0.9}, "add": {"bale_cooling": 12}},
	"magnet": {"name": "SCRAPYARD MAGNET", "good": "Money bags fly to you.", "bad": "Weaker pull.", "x": {"pull": 0.94}, "add": {"magnet": 6.5}},
	"decals": {"name": "SPONSOR DECALS", "good": "Sponsors pay far more.", "bad": "Their fuel runs hot.", "x": {"cash": 1.7, "heat": 1.2}},
	"duct_tape": {"name": "DUCT TAPE", "good": "One blow-up throws you forward.", "bad": "Used up after.", "add": {"second_wind": 1}},
	"grease": {"name": "GREASED SKIDS", "good": "The sled slides easier.", "bad": "Less money.", "x": {"sled": 0.78, "cash": 0.8}},
	"redline_cam": {"name": "REDLINE CAM", "good": "Nearly blown, it pulls like mad.", "bad": "Runs hotter.", "x": {"heat": 1.15}, "add": {"last_gasp": 1.4}},
	"jet": {"name": "JET ENGINE", "gold": true, "good": "Hold gas 2 seconds and it lights.", "bad": "Cooks itself.", "x": {"pull": 1.3, "top": 1.5, "heat": 1.45}, "add": {"spool": 0.9}},
	"gold_block": {"name": "RACE BLOCK", "gold": true, "good": "More pull, takes more heat.", "bad": "Nose gets lively.", "x": {"pull": 1.25, "lift": 1.2}, "add": {"heat_limit": 15}},
	"gold_rake": {"name": "WRECKING BAR", "gold": true, "good": "Smash everything, hit like a truck.", "bad": "Slower top speed.", "x": {"ram": 2.2, "top": 0.92}, "add": {"plough": 1, "ram_cash": 200}},
}

## Parts a new player can be offered. The rest come from UNLOCKS.
const STARTING: Array[String] = ["nitrous", "blower", "bars", "duals", "skinnies", "plow", "hubs",
		"pipes", "junk_turbo", "iron_block", "nose_weights", "water", "duct_tape", "decals", "magnet", "gold_block"]

const TRACTORS := {
	"rooster": {"name": "RED ROOSTER", "does": "Does everything, nothing special.", "color": "c4271c"},
	"mule": {"name": "THE MULE", "does": "Takes a beating. Slow to turn.", "color": "1c5ea8",
			"x": {"steer": 0.75, "ram": 1.4}, "add": {"heat_limit": 18}},
	"hotwire": {"name": "HOT WIRE", "does": "Light, fast and twitchy.", "color": "e2a312",
			"x": {"top": 1.15, "steer": 1.3, "lift": 1.35, "ram": 0.7}},
	"piggy": {"name": "PIGGY BANK", "does": "Weak, but earns half again.", "color": "22b8b0",
			"x": {"pull": 0.88, "cash": 1.5}},
}

## Parts that work together. The cards say so.
const COMBOS: Array[Array] = [
	["blower", "wheelie"], ["bars", "wheelie"], ["gold_block", "wheelie"], ["bars", "blower"],
	["pipes", "iron_block"], ["pipes", "water"], ["pipes", "redline_cam"], ["pipes", "duct_tape"],
	["redline_cam", "iron_block"], ["junk_turbo", "water"], ["junk_turbo", "duct_tape"],
	["nitrous", "water"], ["nitrous", "iron_block"], ["jet", "iron_block"], ["jet", "water"],
	["hubs", "bounty"], ["duals", "bounty"], ["duals", "hubs"], ["plow", "radiator"], ["gold_rake", "radiator"],
	["skinnies", "magnet"], ["decals", "pipes"],
]

## Each lost or won run opens the next of these, in order.
const UNLOCKS: Array[String] = ["ether", "tractor:mule", "bounty", "wheelie", "jet", "tractor:hotwire",
		"radiator", "grease", "gold_rake", "tractor:piggy", "redline_cam"]


## The name to show for an unlock.
static func unlock_name(id: String) -> String:
	if id.begins_with("tractor:"):
		return "NEW TRACTOR: " + TRACTORS[id.trim_prefix("tractor:")].name
	return "NEW PART: " + ALL[id].name


## The name of a part already on that this one works with, or "".
static func works_with(id: String, owned: Array[String]) -> String:
	for pair in COMBOS:
		if pair.has(id):
			var other: String = pair[1] if pair[0] == id else pair[0]
			if owned.has(other):
				return ALL[other].name
	return ""


static func apply(stats: Dictionary, part: Dictionary) -> void:
	for key: String in part.get("x", {}):
		stats[key] *= part.x[key]
	for key: String in part.get("add", {}):
		stats[key] += part.add[key]
