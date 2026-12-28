class_name Fair
extends RefCounted
## The county fair's contest: who else entered, where you stand and what it pays.

## What each rival pulls in each of the three rounds, in feet. They pull before you do.
const RIVALS := {
	"BIG BERTHA": [268.0, 281.5, 291.4],
	"GREEN MACHINE": [259.3, 276.8, 270.2],
	"OLD SMOKEY": [241.0, 236.4, 254.1],
	"BLUE MULE": [212.8, 231.6, 228.0],
	"RUSTY NAIL": [188.5, 205.3, 197.9],
}
## Prize money, first place first.
const PRIZES: Array[int] = [500, 300, 200, 120, 80, 50]
## What it costs to mend a blown engine.
const REPAIR := 100


## Where each rival's best pull so far ended, nearest first, as [name, feet].
static func marks(rounds: int) -> Array:
	var rows := standings("", 0.0, rounds).filter(func(row: Array) -> bool: return not row[2])
	rows.reverse()
	return rows.map(func(row: Array) -> Array: return [row[0], row[1]])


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
