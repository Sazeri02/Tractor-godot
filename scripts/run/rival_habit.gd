class_name RivalHabit
extends RefCounted
## What makes one rival play differently from the next. Override what you need and add the
## name to make(). The plain habit drives straight and rams now and then.


static func make(name: String) -> RivalHabit:
	match name:
		"thief":
			return Thief.new()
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


## It rammed the player.
func hit_player(_rival: RivalSim) -> void:
	pass


## Goes for the money bags, so they are gone when the player gets there.
class Thief:
	extends RivalHabit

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
