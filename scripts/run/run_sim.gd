class_name RunSim
extends ArcadeSim
## The player's side of one pull in a run.
##
## Get past the rival's mark or the run is over. After it the money for each foot keeps
## growing, and so does the heat. Let go of the gas until the sled stops to keep the money.
## The engine blows somewhere near 100 and takes the money with it.
##
## What the tractor can do comes from RunState.stats(): see Parts.DEFAULTS for each number.
##
## Every moment worth showing goes through tell(). RunGame turns those into sound and effects.

enum Outcome { NONE, KEPT, BLOWN, TIPPED, SHORT }

const HALF_BALE := 1.3
## Share of the speed lost to bales and cars, and the heat they cost.
const BALE_LOSS := 0.3
const CAR_LOSS := 0.5
const SMASH_HEAT := 6.0
## Heat from being rammed.
const RAM_HEAT := 9.0
const WATER_COOLS := 26.0
const TIPPING := 0.95
const FALL := 3.6
## Where wheelie bars stop the nose.
const BARS := 0.5
## A nose this high comes down on top of a car.
const CRUSH_NOSE := 0.16
const TOUCH_WIDTH := 2.35
const TOUCH_LENGTH := 3.4
const SLED_WIDTH := 2.7

## The tractor's numbers, from RunState.stats().
var stats := {}
## How hard gas lifts the nose. Below FALL the nose stays down. Far above it, it tips over.
var lift := 0.0
## Extra pull each second right now, for boosts. It fades by itself.
var boost := 0.0

# --- The pull ---
## The rival's mark, in feet. Wrecking the rival early brings it closer.
var mark := 100.0
var past_mark := false
var pot := 0.0
## What was in the pot when it was lost.
var lost_pot := 0.0
var heat := 12.0
## Where the engine really blows this time. The player only gets to hear it coming.
var limit := 100.0
var warning := 12.0
var outcome := Outcome.NONE
var rival: RivalSim
var hits := 0
var stunned := 0.0
var smashed := 0
## Blow-ups the engine still survives in this pull, and how many it used.
var saves := 0
var saved := 0

var _touch_wait := 0.0
var _next_bang := 0.0
var _gas_held := 0.0
var _launching := 0.0


## `pull_data` is one entry of RunRivals.ALL: who, how far, and what stands on the track.
func _init(tuning: Tuning, number: int, pull_data: Dictionary, tractor_stats := Parts.DEFAULTS) -> void:
	super(tuning, number)
	stats = tractor_stats
	pull = 5.4 * stats.pull * stats.grip
	top = 9.0 * stats.top
	_top_speed = top
	steer_speed = 6.5 * stats.steer
	# Power lifts the nose too, so a strong tractor turns wild without a part that says so.
	lift = 2.5 * stats.lift * sqrt(stats.pull)
	saves = int(stats.second_wind)
	_launching = stats.launch
	lane = 2.3
	sled_lane = lane
	mark = pull_data.mark
	max_pitch = 0.7
	limit = stats.heat_limit * rng.randf_range(0.93, 1.06)
	warning = rng.randf_range(8.0, 18.0)
	_place_items(pull_data)
	rival = RivalSim.new(tuning, number, pull_data, self)


## The two hold each other, so let go when the pull is over.
func release() -> void:
	if rival:
		rival.player = null
		rival = null


## The mark in metres of tractor travel.
func mark_x() -> float:
	return mark / FEET + SLACK


## How many times the normal money a foot is worth here.
func multiplier() -> float:
	return 1.0 + maxf(distance_feet() - mark, 0.0) / 25.0


## 0 is cold and 1 is where the red ends. Damage makes the bar shorter.
func heat_share() -> float:
	return heat / stats.heat_limit


func knocking() -> bool:
	return heat > limit - warning


func lead() -> float:
	return tractor_x - rival.tractor_x


func sled_drag() -> float:
	return (0.8 + 8.5 * pow(tractor_x / 91.0, 1.5)) * stats.sled


func add_heat(amount: float) -> void:
	heat = maxf(heat + amount, 0.0)


func add_money(amount: float) -> void:
	pot += amount


# --- Each tick ---

func step(controls: DriverControls) -> void:
	if phase != Phase.READY or controls.throttle > 0.0:
		rival.drive(1.0 / TICKS_PER_SECOND)
	super(controls)
	if rival and phase == Phase.PULLING:
		_collide(1.0 / TICKS_PER_SECOND)
		_part_sleds()


func _rules(dt: float) -> void:
	stunned = maxf(stunned - dt, 0.0)
	boost *= exp(-1.6 * dt)
	_work_parts(dt)
	var feet := distance_feet()
	pot += tractor_v * FEET * dt * 2.0 * pay() * (1.0 if past_mark else 0.5)
	# The last ten feet: so slow that the sled may still win.
	last_ten = not past_mark and mark - feet < 10.0 and tractor_v < 4.5
	tension = move_toward(tension, 1.0 - (mark - feet) / 10.0 if last_ten else 0.0, 2.5 * dt)
	if not past_mark and feet >= mark:
		past_mark = true
		tell("mark", {"words": "SAFE! NOW GET GREEDY"})
	_heat_up(dt)
	_pull_bags(dt)
	if phase == Phase.PULLING and tractor_x > track.length - 40.0:
		tell("end_of_track", {"words": "END OF THE TRACK! MONEY DOUBLED"})
		pot *= 2.0
		end(Ending.FULL_PULL)


## How many times the normal money everything is worth right now.
func pay() -> float:
	var times: float = stats.cash * multiplier()
	if pitch > CRUSH_NOSE and lift > FALL:
		times *= 1.0 + stats.nose_cash
	if heat > 70.0:
		times *= 1.0 + stats.redline_cash
	return times


## The parts that act by themselves during a pull.
func _work_parts(dt: float) -> void:
	if throttle > 0.5:
		_gas_held += dt
	else:
		if stats.cool_burst > 0.0 and _gas_held > 0.8:
			add_heat(-stats.cool_burst * minf(_gas_held / 2.0, 1.0))
			tell("steam")
		_gas_held = 0.0
	if _launching > 0.0:
		_launching -= dt
		boost = maxf(boost, pull * 0.8)
	if stats.last_gasp > 0.0 and heat > 85.0:
		boost = maxf(boost, pull * stats.last_gasp)
	# Jets only light after the gas has been held for a while.
	if stats.spool > 0.0 and _gas_held > 1.8:
		if _gas_held - dt <= 1.8:
			tell("jets", {"words": "JETS LIT!"})
		boost = maxf(boost, pull * stats.spool)


func _heat_up(dt: float) -> void:
	# Climbs with the load, and most when the engine is dragged down slow.
	var work := 3.7 + 2.3 * minf(sled_drag() / maxf(pull, 1.0), 1.3)
	var straining := 1.0 + 0.9 * clampf(1.0 - tractor_v / (top * 0.55), 0.0, 1.0)
	add_heat((work * straining * power * stats.heat - 14.0 * stats.cool * (1.0 - power)) * dt)
	if knocking():
		_next_bang -= dt
		if _next_bang <= 0.0:
			_next_bang = lerpf(0.16, 0.5, clampf((limit - heat) / 20.0, 0.0, 1.0))
			tell("bang")
	if heat < limit:
		return
	if saves > 0:
		saves -= 1
		saved += 1
		heat = 40.0
		boost += 24.0
		tell("saved", {"words": "KABOOM! STILL GOING"})
		return
	outcome = Outcome.BLOWN
	tell("blown", {"words": "BOOM!"})
	end(Ending.SPUN_OUT)


func _pull_bags(dt: float) -> void:
	var magnet: float = stats.magnet
	if magnet <= 0.0:
		return
	for item in items:
		if item.kind in ["cash", "jackpot"] and not item.gone and absf(item.x - tractor_x - 1.0) < magnet \
				and absf(item.lane - lane) < magnet:
			item.lane = move_toward(item.lane, lane, 14.0 * dt)


func _drive(dt: float) -> void:
	super(dt)
	if phase == Phase.PULLING and boost > 0.05:
		tractor_v += boost * dt


func _grip() -> float:
	return (0.35 if stunned > 0.0 else 1.0) * (1.0 if lift <= FALL else 0.85 + 0.15 * clampf(pitch / 0.3, 0.0, 1.0))


func _bite() -> float:
	return 1.0 - 0.65 * clampf(pitch / 0.45 - 0.35, 0.0, 1.0)


## The nose only comes alive once a part lifts it.
func _tip(dt: float) -> void:
	if outcome == Outcome.TIPPED:
		pitch_v = minf(pitch_v + 9.0 * dt, 5.0)
		pitch += pitch_v * dt
		if pitch >= 2.05:
			if pitch_v > 0.6:
				nose_hit = 1.0
				tell("landed")
			pitch = 2.05
			pitch_v = 0.0
		return
	if lift <= FALL:
		super(dt)
		return
	var holding := FALL * clampf(cos(pitch * PI / 2.0 / TIPPING), 0.0, 1.0)
	var lifting := lift * (0.75 * power + 0.25 * push) if phase == Phase.PULLING else 0.0
	pitch_v += (lifting - holding - 2.2 * pitch_v) * dt
	pitch += pitch_v * dt
	if pitch <= 0.0:
		if pitch_v < -0.5:
			nose_hit = clampf(-pitch_v / 1.6, 0.2, 1.0)
			tell("nose_down", {"hard": nose_hit})
		pitch = 0.0
		pitch_v = 0.0
	elif stats.wheelie_bars > 0.0 and pitch > BARS:
		if pitch_v > 0.6:
			bar_hit = clampf(pitch_v / 1.5, 0.2, 1.0)
		pitch = BARS
		pitch_v = minf(pitch_v, 0.0)
	elif pitch > TIPPING and phase == Phase.PULLING:
		outcome = Outcome.TIPPED
		pitch_v = maxf(pitch_v, 1.4)
		tell("flip", {"words": "TOO MUCH GAS!"})
		end(Ending.SPUN_OUT)


func _touch(item: Dictionary) -> void:
	match item.kind:
		"bolts":
			tractor_v *= 0.8
			add_heat(7.0)
			tell("bolts", {"item": item, "words": "JUNK!"})
		"cash", "jackpot":
			var worth := (40.0 + 0.3 * mark) * (3.0 if item.kind == "jackpot" else 1.0) * pay()
			add_money(worth)
			tell("cash", {"item": item, "worth": worth, "words": "+$%d" % worth})
		"water":
			add_heat(-WATER_COOLS)
			tell("water", {"item": item, "words": "COOLED"})
		"mud":
			tractor_v *= 0.6
			tell("mud", {"item": item, "words": "MUD!"})
		"bales":
			_smash(BALE_LOSS, SMASH_HEAT)
			tell("bales", {"item": item})
		"car":
			if stats.plough > 0.0 or (lift > FALL and pitch > CRUSH_NOSE):
				var worth := (60.0 + 0.4 * mark) * pay()
				add_money(worth)
				lurch = 1.0
				_smash(0.0, 0.0)
				tell("crush", {"item": item, "worth": worth, "words": "CRUNCH! +$%d" % worth})
			else:
				_smash(CAR_LOSS, SMASH_HEAT * 1.6)
				shove = 4.0 * (1.0 if lane > item.lane else -1.0)
				nose_hit = 1.0
				tell("crash", {"item": item, "words": "CRASH!"})


func _smash(loss: float, hot: float) -> void:
	smashed += 1
	if stats.plough > 0.0:
		loss = 0.0
		hot = 0.0
	tractor_v *= 1.0 - loss
	add_heat(hot)
	if stats.bale_cooling > 0.0:
		add_heat(-stats.bale_cooling)
		boost += 5.0
		tell("steam")


func _ended() -> void:
	last_ten = false
	if outcome == Outcome.NONE:
		outcome = Outcome.KEPT if past_mark else Outcome.SHORT
	if outcome == Outcome.KEPT:
		# The crowd likes a driver who gets out with the money.
		ending = Ending.FULL_PULL
		tell("kept")
	else:
		lost_pot = pot
		pot = 0.0
		tell("lost")


# --- Hits ---

func _collide(dt: float) -> void:
	_touch_wait = maxf(_touch_wait - dt, 0.0)
	var aside := lane - rival.lane
	var ahead := lead()
	var width := TOUCH_WIDTH * (1.0 + rival.size) / 2.0
	if absf(aside) >= width:
		return
	var side := 1.0 if aside >= 0.0 else -1.0
	if absf(ahead) > TOUCH_LENGTH:
		_rub_sled(side)
		return
	# Never inside each other.
	var overlap := (width - absf(aside)) / 2.0
	lane = clampf(lane + side * overlap, -HALF_FIELD, HALF_FIELD)
	rival.lane = clampf(rival.lane - side * overlap, -HALF_FIELD, HALF_FIELD)
	if _touch_wait > 0.0 or rival.out:
		return
	# Speed toward each other. Whoever brings more of it did the hitting.
	var mine := -(lane_v + shove) * side
	var theirs := (rival.lane_v + rival.shove) * side
	if mine + theirs < 1.5:
		return
	_touch_wait = 0.8
	var force := clampf((mine + theirs) / 6.0, 0.4, 1.3)
	if mine >= theirs:
		# From behind, the front wheel catches the other's back wheel.
		_hit_rival(side, force, ahead < -0.3)
	else:
		_take_hit(side, force, ahead > 0.3)


func _hit_rival(side: float, force: float, hooked: bool) -> void:
	hits += 1
	shove = side * 2.0
	tractor_v *= 0.97
	rival.tractor_v *= 1.0 - (0.5 if hooked else 0.2) * force
	rival.shove = -side * (8.0 if hooked else 5.5) * force * clampf(sqrt(stats.ram), 0.8, 1.6) * rival.habit.shoved
	rival.yaw -= side * (0.6 if hooked else 0.2)
	rival.stunned = (0.8 if hooked else 0.3) * force
	var damage: float = stats.ram * (2.0 if hooked else 1.0)
	tell("hit", {"mine": true, "hooked": hooked, "side": -side, "damage": damage, "words": "SPUN THEM!" if hooked else ""})
	add_money(stats.ram_cash)
	hurt_rival(damage)


func hurt_rival(damage: float) -> void:
	if rival.out:
		return
	rival.health -= damage
	if rival.health > 0.0:
		return
	rival.wreck()
	var worth := 150.0 + 1.5 * mark
	add_money(worth)
	var feet := rival.distance_feet()
	if not past_mark and feet < mark:
		mark = maxf(feet, distance_feet() + 3.0)
	tell("wreck", {"worth": worth, "words": "WRECKED! +$%d" % worth})


func _take_hit(side: float, force: float, hooked: bool) -> void:
	tractor_v *= 1.0 - (0.4 if hooked else 0.15) * force
	shove = side * (8.0 if hooked else 5.5) * force
	yaw += side * (0.6 if hooked else 0.2)
	stunned = 0.5 * force if hooked else 0.0
	add_heat(RAM_HEAT * (1.4 if hooked else 1.0))
	rival.shove = -side * 2.0
	rival.landed_hit()
	tell("hit", {"mine": false, "hooked": hooked, "side": -side, "damage": 0.0, "words": "THEY SPUN YOU!" if hooked else ""})


## Driving into the side of the other's sled just bounces off.
func _rub_sled(side: float) -> void:
	if absf(lead()) > 2.3 + SledView.LENGTH + 2.0 or _touch_wait > 0.0:
		return
	var back: ArcadeSim = self if lead() < 0.0 else rival
	var front: ArcadeSim = rival if back == self else self
	var gap := back.lane - front.sled_lane
	if absf(gap) < 2.1:
		back.shove = 4.5 * (1.0 if gap >= 0.0 else -1.0)
		back.tractor_v *= 0.93
		_touch_wait = 0.3
		tell("rub", {"mine": back == self})


func _part_sleds() -> void:
	var gap := sled_lane - rival.sled_lane
	if absf(gap) < SLED_WIDTH and absf(lead()) < SledView.LENGTH:
		var apart := (SLED_WIDTH - absf(gap)) / 2.0 * (1.0 if lane >= rival.lane else -1.0)
		sled_lane += apart
		rival.sled_lane -= apart


# --- The track ---

## What stands on the track. `mix` in the pull's data says how much of each there is.
func _place_items(pull_data: Dictionary) -> void:
	var mix: Dictionary = pull_data.get("mix", {})
	var x := 15.0
	var row := 0
	while x < track.length - 45.0:
		# Money and water are never on the same side.
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var rich := row % 3 == 2
		if rng.randf() < mix.get("cash", 1.0):
			add_item("jackpot" if rich else "cash", x, side * rng.randf_range(1.8, 3.7), 0.55)
		if rng.randf() < mix.get("water", 0.6):
			add_item("water", x + rng.randf_range(-1.0, 1.0), -side * rng.randf_range(1.8, 3.7), 0.5)
		var middle := x + rng.randf_range(4.5, 6.5)
		var across := rng.randf_range(-3.2, 3.2)
		var roll := rng.randf()
		for kind: String in ["bales", "car", "mud"]:
			var chance: float = mix.get(kind, 0.7 if kind == "bales" else 0.0)
			if roll < chance:
				add_item(kind, middle, across, {"bales": HALF_BALE, "car": 0.95, "mud": 1.0}[kind])
				break
			roll -= chance
		row += 1
		# Farther out everybody is faster, so things stand farther apart.
		x += rng.randf_range(10.5, 13.0) + x * 0.03
