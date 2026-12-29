class_name PullSetup
extends RefCounted
## What the driver decides before a pull. Each choice is 0, 1 or 2.

const GEARS: Array[String] = ["2ND", "3RD", "4TH"]
const PRESSURES: Array[int] = [8, 12, 17]
const WEIGHTS: Array[String] = ["REAR", "MIDDLE", "FRONT"]

var gear := 1
var pressure := 1
var weight := 1


static func make(gear_now: int, pressure_now: int, weight_now: int) -> PullSetup:
	var made := PullSetup.new()
	made.gear = gear_now
	made.pressure = pressure_now
	made.weight = weight_now
	return made
