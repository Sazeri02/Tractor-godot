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
	"nitrous": {"name": "NITROUS BOTTLES", "does": "Much more pull. Runs much hotter.", "x": {"pull": 1.3, "heat": 1.35}},
	"blower": {"name": "BIG BLOWER", "does": "More pull, and the nose flies up.", "x": {"pull": 1.2, "lift": 1.5}},
	"bars": {"name": "WHEELIE BARS", "does": "You can't flip. The crowd pays less.", "x": {"cash": 0.85}, "add": {"wheelie_bars": 1}},
	"duals": {"name": "DOUBLE REAR TIRES", "does": "Grips and hits hard. Steers like a barn.", "x": {"grip": 1.3, "ram": 1.5, "steer": 0.6}},
	"skinnies": {"name": "SKINNY FRONTS", "does": "Darts across the track. Hits soft.", "x": {"steer": 1.6, "ram": 0.6}},
	"plow": {"name": "SNOW PLOW", "does": "Smash through anything. Heavy and slow.", "x": {"top": 0.85, "lift": 0.7}, "add": {"plough": 1}},
	"hubs": {"name": "SPIKED HUBS", "does": "Hit twice as hard.", "x": {"ram": 2.0}},
	"bounty": {"name": "BOUNTY PLATE", "does": "Every hit on the rival pays $150.", "add": {"ram_cash": 150}},
	"wheelie": {"name": "SHOWMAN'S SEAT", "does": "Triple money with the nose up.", "add": {"nose_cash": 2.0}},
	"pipes": {"name": "STRAIGHT PIPES", "does": "Double money in the red. Runs hotter.", "x": {"heat": 1.15}, "add": {"redline_cash": 1.0}},
	"junk_turbo": {"name": "JUNKYARD TURBO", "does": "Huge pull. Blows much sooner.", "x": {"pull": 1.45}, "add": {"heat_limit": -22}},
	"iron_block": {"name": "IRON BLOCK", "does": "Takes far more heat. A bit weaker.", "x": {"pull": 0.9}, "add": {"heat_limit": 25}},
	"nose_weights": {"name": "NOSE WEIGHTS", "does": "Nose stays down. Steers heavier.", "x": {"lift": 0.55, "steer": 0.85}},
	"water": {"name": "WATER JETS", "does": "Each time you let go, heat drops fast.", "x": {"pull": 0.93}, "add": {"cool_burst": 12}},
	"ether": {"name": "ETHER START", "does": "Double pull off the line.", "add": {"launch": 1.5}},
	"radiator": {"name": "BALE SCOOP", "does": "Smashing things cools the engine.", "add": {"bale_cooling": 12}},
	"magnet": {"name": "SCRAPYARD MAGNET", "does": "Money bags fly to you. A bit weaker.", "x": {"pull": 0.94}, "add": {"magnet": 6.5}},
	"decals": {"name": "SPONSOR DECALS", "does": "More money. The paint weighs nothing.", "x": {"cash": 1.35, "pull": 0.95}},
	"duct_tape": {"name": "DUCT TAPE", "does": "One blow-up throws you forward instead.", "add": {"second_wind": 1}},
	"grease": {"name": "GREASED SKIDS", "does": "The sled slides easier. Less money.", "x": {"sled": 0.78, "cash": 0.8}},
	"redline_cam": {"name": "REDLINE CAM", "does": "Nearly blown? It pulls like mad.", "add": {"last_gasp": 0.5}},
	"jet": {"name": "JET ENGINE", "gold": true, "does": "Hold the gas 2 seconds and it lights. Cooks itself.",
			"x": {"pull": 1.3, "top": 1.5, "heat": 1.45}, "add": {"spool": 0.9}},
	"gold_block": {"name": "RACE BLOCK", "gold": true, "does": "More pull and takes more heat.", "x": {"pull": 1.25}, "add": {"heat_limit": 15}},
	"gold_rake": {"name": "WRECKING BAR", "gold": true, "does": "Smash everything, hit like a truck.", "x": {"ram": 2.2}, "add": {"plough": 1, "ram_cash": 200}},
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

## Each lost or won run opens the next of these, in order.
const UNLOCKS: Array[String] = ["ether", "tractor:mule", "bounty", "wheelie", "jet", "tractor:hotwire",
		"radiator", "grease", "gold_rake", "tractor:piggy", "redline_cam"]


## The name to show for an unlock.
static func unlock_name(id: String) -> String:
	if id.begins_with("tractor:"):
		return "NEW TRACTOR: " + TRACTORS[id.trim_prefix("tractor:")].name
	return "NEW PART: " + ALL[id].name


static func apply(stats: Dictionary, part: Dictionary) -> void:
	for key: String in part.get("x", {}):
		stats[key] *= part.x[key]
	for key: String in part.get("add", {}):
		stats[key] += part.add[key]
