class_name Fair
extends RefCounted
## The county fair's contest: who else entered, where you stand and what it pays.

## What each rival pulls in each of the three rounds, in feet. The one that pulls beside you
## really drives, so its number is what rival_sim() and rival_driver() end up with.
## tests/test_sim.gd checks that and prints the right numbers after a tuning change.
const RIVALS := {
	"BIG BERTHA": [251.0, 246.5, 267.3],
	"GREEN MACHINE": [219.3, 224.8, 234.2],
	"OLD SMOKEY": [221.0, 206.4, 230.1],
	"BLUE MULE": [192.8, 201.6, 188.0],
	"RUSTY NAIL": [212.5, 185.3, 197.9],
}
## Prize money, first place first.
const PRIZES: Array[int] = [500, 300, 200, 120, 80, 50]
## Who pulls in the next lane in each round, from easy to hard.
const BESIDE: Array[String] = ["RUSTY NAIL", "GREEN MACHINE", "BIG BERTHA"]
## How each of those drives: reaction time in seconds, how high it dares to hold the nose,
## how badly it judges that, and how well it reads the ground ahead.
const SKILLS: Array[Array] = [[0.28, 0.5, 0.1, 0.5], [0.33, 0.45, 0.12, 0.2], [0.26, 0.55, 0.08, 0.6]]


static func rival_tuning(pull: int) -> Tuning:
	var tuning := Tuning.new()
	tuning.use_pull(pull)
	return tuning


static func rival_sim(pull: int) -> PullSim:
	return PullSim.new(rival_tuning(pull))


static func rival_driver(pull: int) -> HumanDriver:
	var skill := SKILLS[pull - 1]
	return HumanDriver.new(rival_tuning(pull), skill[0], skill[1], skill[2], skill[3])


## Names and best distances once `rounds` rounds are in, furthest first.
## Each row is [name, feet, is the player]. On a tie the player goes ahead.
static func standings(player: String, best: float, rounds: int) -> Array[Array]:
	var rows: Array[Array] = [[player, best, true]]
	for rival: String in RIVALS:
		rows.append([rival, (RIVALS[rival] as Array).slice(0, rounds).max(), false])
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		return a[1] > b[1] or (a[1] == b[1] and a[2]))
	return rows


## The player's place, counting from 1.
static func place_of(best: float, rounds: int) -> int:
	var rows := standings("", best, rounds)
	var place := 1
	while not rows[place - 1][2]:
		place += 1
	return place


static func place_name(place: int) -> String:
	return "%d%s" % [place, ["st", "nd", "rd"][place - 1] if place <= 3 else "th"]


## The line under the event sign: your place, and who to beat next.
static func standing_words(best: float, rounds: int) -> String:
	var place := place_of(best, rounds)
	if place == 1:
		return "1ST  -  YOU LEAD"
	var next: Array = standings("", best, rounds)[place - 2]
	return "%s  -  BEAT %s: %.1f FT" % [place_name(place).to_upper(), next[0], next[1]]
