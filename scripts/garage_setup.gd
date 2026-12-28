class_name GarageSetup
extends RefCounted
## What the player chose in the garage. It is saved on their own device.

const PATH := "user://garage.cfg"
const PAINTS: Array[Color] = [Color("c4271c"), Color("e2a312"), Color("22b8b0"), Color("1c5ea8"), Color("ecdfbf")]
const NAME_LENGTH := 16

var name := "RED ROOSTER"
var paint := 0
var number := 17
var psi := 12.0
var ballast := 200.0
## The furthest pull that has counted, in feet.
var best_feet := 0.0


## Puts the tire pressure and ballast into the numbers the physics reads.
func apply(tuning: Tuning) -> void:
	tuning.override("setup", "tire_pressure_psi", psi)
	tuning.override("setup", "front_ballast_lb", ballast)


func save(path := PATH) -> void:
	var file := ConfigFile.new()
	for key: String in ["name", "paint", "number", "psi", "ballast", "best_feet"]:
		file.set_value("garage", key, get(key))
	file.save(path)


func load_saved(path := PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	name = str(file.get_value("garage", "name", name)).left(NAME_LENGTH)
	paint = clampi(file.get_value("garage", "paint", paint), 0, PAINTS.size() - 1)
	number = clampi(file.get_value("garage", "number", number), 1, 99)
	psi = clampf(file.get_value("garage", "psi", psi), 6.0, 24.0)
	ballast = clampf(file.get_value("garage", "ballast", ballast), 0.0, 400.0)
	best_feet = file.get_value("garage", "best_feet", best_feet)
