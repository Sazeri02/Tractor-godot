class_name RunState
extends RefCounted
## One run: which pull it is, the parts on the tractor, the money and the engine damage.
## It has no pictures. The run is lost by missing a mark and won by beating the champion.

const OFFERED := 3
## A tuned engine for each rival beaten.
const TUNED_EACH := 0.07

var number := 0
var pull := 0
var parts: Array[Part] = []
var offers: Array[Part] = []
var money := 0
## Everything kept in this run, spent or not. This is the score.
var earned := 0
var damage := 0
var over := false
var won := false

var _shelf: Array[Part] = []
var _rng := RandomNumberGenerator.new()


## `shelf` is every part that can turn up in this run.
func _init(run_number: int, shelf: Array[Part] = Parts.all()) -> void:
	number = run_number
	_rng.seed = run_number * 104729 + 17
	_shelf = shelf


func rival() -> Dictionary:
	return Rivals.LADDER[pull]


func new_sim(tuning: Tuning) -> RunSim:
	return RunSim.new(tuning, number * 31 + pull, rival(), parts, damage, 1.0 + TUNED_EACH * pull)


## Counts a finished pull and says whether the run goes on.
func settle(sim: RunSim) -> void:
	var kept := roundi(sim.pot)
	money += kept
	earned += kept
	if sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED]:
		damage += 1
	if not sim.past_mark:
		over = true
	elif pull == Rivals.LADDER.size() - 1:
		over = true
		won = true
	else:
		pull += 1
		deal()


## Three different parts that are not on the tractor yet.
func deal() -> void:
	offers.clear()
	var left := _shelf.filter(func(part: Part) -> bool: return not part in parts)
	while offers.size() < OFFERED and not left.is_empty():
		var total := 0.0
		for part: Part in left:
			total += part.weight
		var pick := _rng.randf() * total
		for part: Part in left:
			pick -= part.weight
			if pick <= 0.0:
				offers.append(part)
				left.erase(part)
				break


func take(part: Part) -> void:
	parts.append(part)
	offers.erase(part)


func price_of_repair() -> int:
	return 150 + 100 * pull


func price_of_second_part() -> int:
	return 400 + 250 * pull


func price_of_new_offers() -> int:
	return 60 + 40 * pull


func repair() -> bool:
	if damage == 0 or not _pay(price_of_repair()):
		return false
	damage -= 1
	return true


## A new set of three, for money.
func redeal() -> bool:
	if not _pay(price_of_new_offers()):
		return false
	deal()
	return true


## A second part from the same three.
func buy(part: Part) -> bool:
	if not _pay(price_of_second_part()):
		return false
	take(part)
	return true


func _pay(price: int) -> bool:
	if money < price:
		return false
	money -= price
	return true
