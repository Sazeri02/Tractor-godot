class_name RivalHabit
extends RefCounted
## The one thing that makes a rival different from the others: the "trick" in RunRivals.
## This plain one drives straight and rams now and then.

## How easily a hit pushes this rival aside.
var shoved := 1.0


static func make(trick: String) -> RivalHabit:
	match trick:
		"bolts":
			return Thrower.new("bolts", 2.2)
		"mud":
			return Thrower.new("mud", 2.6)
		"thief":
			return Thief.new()
		"fire":
			return Fire.new()
		"smoke":
			return Smoke.new()
		"block":
			return Blocker.new()
		"champion":
			return Champion.new()
	return RivalHabit.new()


## Every tick while it drives.
func step(_rival: RivalSim, _dt: float) -> void:
	pass


## Where across the track it wants to be, in metres.
func wants_lane(_rival: RivalSim, now: float) -> float:
	return now


## It drove into something. Return true if that is dealt with here.
func touches(_rival: RivalSim, _item: Dictionary) -> bool:
	return false


## How far ahead of the player it likes to be, in metres.
func likes_lead() -> float:
	return 0.0


## Lobs something into the player's way.
class Thrower:
	extends RivalHabit

	var kind: String
	var every: float
	var _left := 1.6

	func _init(what: String, seconds: float) -> void:
		kind = what
		every = seconds

	func step(rival: RivalSim, dt: float) -> void:
		_left -= dt
		var you := rival.player
		if _left > 0.0 or you.phase != PullSim.Phase.PULLING:
			return
		_left = every * rival.rng.randf_range(0.8, 1.2)
		# Far enough ahead to see it land and steer away.
		you.add_item(kind, you.tractor_x + 7.0 + you.tractor_v * 1.1,
				clampf(you.lane + rival.rng.randf_range(-1.0, 1.0), -3.6, 3.6), 1.0 if kind == "mud" else 0.7)
		you.tell("thrown", {"new_item": you.items.back()})


## Goes for the money bags, so they are gone when the player gets there.
class Thief:
	extends RivalHabit

	func likes_lead() -> float:
		return 2.0

	func wants_lane(rival: RivalSim, now: float) -> float:
		for i in rival.items.size():
			var item := rival.items[i]
			if item.kind in ["cash", "jackpot"] and not rival.player.items[i].gone and item.x > rival.tractor_x + 1.0 \
					and item.x < rival.tractor_x + 14.0:
				return item.lane
		return now

	func touches(rival: RivalSim, item: Dictionary) -> bool:
		if not item.kind in ["cash", "jackpot"]:
			return false
		var same: Dictionary = rival.player.items[rival.items.find(item)]
		if not same.gone:
			same.gone = true
			rival.player.tell("stolen", {"item": same, "words": "THEY TOOK IT!"})
		return true


## Flames out of the back cook anyone right behind.
class Fire:
	extends RivalHabit

	const REACH := 14.0
	var cooking := false

	func likes_lead() -> float:
		return 5.0

	func step(rival: RivalSim, dt: float) -> void:
		var you := rival.player
		cooking = you.lead() < -1.0 and you.lead() > -REACH and absf(you.lane - rival.lane) < 1.7
		if cooking and you.phase == PullSim.Phase.PULLING:
			you.add_heat(13.0 * dt)


## Black smoke over the track ahead. Only the picture shows it.
class Smoke:
	extends RivalHabit

	var _left := 1.5

	func likes_lead() -> float:
		return 3.0

	func step(rival: RivalSim, dt: float) -> void:
		_left -= dt
		if _left <= 0.0:
			_left = 2.8
			rival.player.tell("smoke", {"x": rival.player.tractor_x + 16.0 + rival.player.tractor_v * 0.8})


## Gets in front and stays there. Ram it, or slip past.
class Blocker:
	extends RivalHabit

	func likes_lead() -> float:
		return 6.5

	func wants_lane(rival: RivalSim, now: float) -> float:
		if rival.player.lead() < -2.0:
			return rival.player.lane
		return now


## All of it, in turns.
class Champion:
	extends RivalHabit

	var _thrower := Thrower.new("bolts", 3.0)
	var _blocker := Blocker.new()
	var _clock := 0.0

	func _init() -> void:
		shoved = 0.6

	func likes_lead() -> float:
		return 5.0 if _blocking() else 0.0

	func step(rival: RivalSim, dt: float) -> void:
		_clock += dt
		if not _blocking():
			_thrower.step(rival, dt)

	func wants_lane(rival: RivalSim, now: float) -> float:
		return _blocker.wants_lane(rival, now) if _blocking() else now

	func _blocking() -> bool:
		return fmod(_clock, 9.0) > 5.0
