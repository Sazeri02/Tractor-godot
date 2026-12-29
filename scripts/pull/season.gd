class_name Season
extends RefCounted
## Money, the one engine, and the score against Walt. Saved between visits.

const PATH := "user://season.cfg"
const START_CASH := 500
const FEES: Array[int] = [100, 150, 200, 250, 300]
const PURSES: Array[int] = [300, 450, 600, 800, 1500]
const WINS_NEEDED := 5
## A new engine costs this much, so one percent of wear costs a hundredth of it.
const ENGINE_PRICE := 700.0
## How much harder a pull is on the engine than RealPull.wear says.
const WEAR_COUNTS := 3.0
const KEPT: PackedStringArray = ["cash", "engine", "wins", "pulls", "number", "best", "usual", "gear", "pressure", "weight"]

## Tests play without touching the saved game.
var saving := true
var cash := START_CASH
## 0 is fresh, 1 is seized.
var engine := 0.0
var wins := 0
var pulls := 0
## Which season this is, from 1.
var number := 1
var best := 0.0
## About how far the player gets, so Walt is worth pulling against.
var usual := 215.0
var gear := 1
var pressure := 1
var weight := 1


func fee() -> int:
	return FEES[mini(wins, FEES.size() - 1)]


func purse() -> int:
	return PURSES[mini(wins, PURSES.size() - 1)]


func champion() -> bool:
	return wins >= WINS_NEEDED


func broke() -> bool:
	return cash < fee()


## Share of its power the engine has lost.
func power_lost() -> float:
	return engine * 0.3


func repair_cost() -> int:
	return ceili(engine * ENGINE_PRICE / 10.0) * 10


## Repairs as much as the money allows, but keeps the next entry fee back.
func repair() -> void:
	var paid := mini(repair_cost(), maxi(cash - fee(), 0))
	if paid <= 0:
		return
	cash -= paid
	engine = maxf(engine - paid / ENGINE_PRICE, 0.0)


func enter() -> void:
	cash -= fee()


## Counts a pull. 0 feet means it was thrown out. Returns the prize money.
func finish(feet: float, walt: float, wear: float) -> int:
	var won := feet > walt or feet >= 300.0
	var prize := purse() if won else 0
	cash += prize
	engine = minf(engine + wear * WEAR_COUNTS, 1.0)
	wins += 1 if won else 0
	pulls += 1
	best = maxf(best, feet)
	if feet > 0.0:
		usual = lerpf(usual, feet, 0.5)
	save()
	return prize


func start_over() -> void:
	number += 1
	cash = START_CASH
	engine = 0.0
	wins = 0
	save()


func setup() -> PullSetup:
	return PullSetup.make(gear, pressure, weight)


func save(path := PATH) -> void:
	if not saving:
		return
	var file := ConfigFile.new()
	for key in KEPT:
		file.set_value("season", key, get(key))
	file.save(path)


func load_saved(path := PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key in KEPT:
		set(key, file.get_value("season", key, get(key)))
