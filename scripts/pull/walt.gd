class_name Walt
extends RefCounted
## The rival. He pulls first, on the same dirt, and leaves his ruts and his mark behind.
## His pull is really driven, a little each frame while the player reads the last result.

const NAME := "WALT"
const NUMBER := 42
const TRIES := 5
## Close enough to what makes a good contest, in feet.
const GOOD_ENOUGH := 7.0
const TICKS_EACH_FRAME := 150
## Seconds a pull may take before it is called off.
const TOO_LONG := 60.0

var ready := false
## The dirt after his pull.
var track: Track
var damp := 0.0
var feet := 0.0
## Where his sled stopped, across the track.
var lane := 0.0
var sled_weight := 1.0
## [distance, lane, sink on the left, on the right], for drawing his ruts.
var path: Array[Vector4] = []

var _tuning: Tuning
var _skill := 0.5
var _aim := 0.0
var _seed := 0
var _tries := 0
## His engine's own wear, found by trying.
var _worn := 0.0
var _sim: RealPull
var _hand: HiredHand
var _closest := INF
var _path: Array[Vector4] = []


func _init(tuning: Tuning, season: Season) -> void:
	_tuning = tuning
	var rng := RandomNumberGenerator.new()
	rng.seed = season.number * 1000 + season.pulls
	_seed = rng.randi() % 100000
	# The first day is ordinary dirt. After that the weather decides.
	damp = 0.0 if season.pulls == 0 else rng.randf_range(-1.0, 1.0)
	_skill = minf(0.2 + 0.15 * season.wins, 0.95)
	_aim = clampf(season.usual + 6.0 * season.wins - 6.0, 150.0, 290.0)
	_next_try()


## Drives on for a frame. Of a few pulls on the same dirt it keeps the best contest.
func work(ticks := TICKS_EACH_FRAME) -> void:
	for i in ticks:
		if ready:
			return
		_sim.step(_hand.drive(_sim))
		if _path.is_empty() or _sim.tractor_x > _path[-1].x + 0.25:
			_path.append(Vector4(_sim.tractor_x, _sim.lane, _sim.sink_left, _sim.sink_right))
		if _sim.phase == PullSim.Phase.DONE or _sim.tick > TOO_LONG * PullSim.TICKS_PER_SECOND:
			_keep_if_closer()
			_tries += 1
			if _tries < TRIES and _closest > GOOD_ENOUGH:
				_next_try()
			else:
				ready = true
				_sim = null


func _next_try() -> void:
	var how := PullSetup.make(0 if damp > 0.5 else 1, clampi(roundi(1.0 - damp * 1.2), 0, 2), 1)
	_sim = RealPull.new(_tuning, how, Track.clay(_tuning, _seed, damp), damp)
	_sim.worn = _worn
	_path = []
	_hand = HiredHand.make(_skill, _seed + _tries)


func _keep_if_closer() -> void:
	var got := _sim.distance_feet()
	_worn = clampf(_worn + (got - _aim) / 300.0 * 0.6, -0.15, 0.4)
	# A full pull cannot be beaten, so it is the last thing to pick.
	var away := absf(got - _aim) + (500.0 if got > 297.0 else 0.0)
	if away >= _closest:
		return
	_closest = away
	feet = got
	lane = _sim.sled_lane
	path = _path
	track = _sim.track
	sled_weight = _sim.sled_weight
