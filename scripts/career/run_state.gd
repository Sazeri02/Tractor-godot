class_name RunState
extends RefCounted
## One run: eight pulls, the parts bolted on, the money and the damage. No screens and no
## physics, so the pull and the menus can both use it and tests can drive it.

enum Result { NEXT, LOST, WON }

const MAX_DAMAGE := 3
const TUNED_EACH := 0.05
## Each point of damage costs this much pull and heat room.
const DAMAGE_PULL := 0.1
const DAMAGE_HEAT := 8.0
const REPAIR_PRICE := 600
const REROLL_PRICE := 250
const GOLD_PRICE := 1800

var tractor := "rooster"
var parts: Array[String] = []
## Index into RunRivals.ALL of the pull coming up.
var round_index := 0
var cash := 0
## Everything kept in this run, spent or not. This is the score.
var earned := 0
## How far short of the rival's mark the last pull was, in feet. 0 when it got past.
var short_by := 0.0
var damage := 0
## The three free parts on offer, one of which can be taken before this pull.
var offer: Array[String] = []
## The part for sale, or "" once bought or when there is none.
var gold := ""

var _pool: Array[String] = []
var _used_tape := 0
var _rng := RandomNumberGenerator.new()


func _init(chosen: String, pool: Array[String], run_seed: int) -> void:
	tractor = chosen
	_pool = pool.duplicate()
	_rng.seed = run_seed
	_deal()


func rival() -> Dictionary:
	return RunRivals.ALL[round_index]


## The numbers the pull drives with. See Parts.DEFAULTS.
func stats() -> Dictionary:
	var result := Parts.DEFAULTS.duplicate()
	Parts.apply(result, Parts.TRACTORS[tractor])
	for id in parts:
		Parts.apply(result, Parts.ALL[id])
	# The crew gets a little more out of the engine after every rival.
	result.pull *= (1.0 + TUNED_EACH * round_index) * (1.0 - DAMAGE_PULL * damage)
	result.heat_limit -= DAMAGE_HEAT * damage
	return result


func take(index: int) -> void:
	if index < offer.size():
		parts.append(offer[index])
	offer.clear()


func repair_price() -> int:
	return REPAIR_PRICE


func can_repair() -> bool:
	return damage > 0 and cash >= repair_price()


func repair() -> void:
	if can_repair():
		cash -= repair_price()
		damage -= 1


func can_reroll() -> bool:
	return not offer.is_empty() and cash >= REROLL_PRICE


func reroll() -> void:
	if can_reroll():
		cash -= REROLL_PRICE
		offer = _draw(3, false)


func can_buy_gold() -> bool:
	return gold != "" and cash >= GOLD_PRICE


func buy_gold() -> void:
	if can_buy_gold():
		cash -= GOLD_PRICE
		parts.append(gold)
		gold = ""


## Call after a pull with how many blow-ups were survived. Each one uses up a part.
func used_second_winds(count: int) -> void:
	for i in count:
		parts.erase("duct_tape")


## Call once when a pull ends. A blown engine earns nothing and adds damage. Not getting past
## the rival's mark ends the run.
func finish_pull(past_mark: bool, banked: int, blown: bool, feet := -1.0) -> Result:
	short_by = maxf(rival().mark - feet, 0.0) if not past_mark and feet >= 0.0 else 0.0
	if blown:
		damage = mini(damage + 1, MAX_DAMAGE)
	else:
		cash += maxi(banked, 0)
		earned += maxi(banked, 0)
	if not past_mark:
		return Result.LOST
	if round_index == RunRivals.ALL.size() - 1:
		return Result.WON
	round_index += 1
	_deal()
	return Result.NEXT


func _deal() -> void:
	offer = _draw(3, false)
	var golds := _draw(1, true)
	gold = golds[0] if not golds.is_empty() else ""


## Different parts, none already bolted on.
func _draw(count: int, golden: bool) -> Array[String]:
	var left: Array[String] = []
	for id in _pool:
		if Parts.ALL[id].get("gold", false) == golden and not parts.has(id):
			left.append(id)
	var drawn: Array[String] = []
	while drawn.size() < count and not left.is_empty():
		drawn.append(left.pop_at(_rng.randi_range(0, left.size() - 1)))
	return drawn
