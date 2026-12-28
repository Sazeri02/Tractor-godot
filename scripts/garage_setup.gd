class_name GarageSetup
extends RefCounted
## What the player chose in the garage. It is saved on their own device.

const PATH := "user://garage.cfg"
const PAINTS: Array[Color] = [Color("c4271c"), Color("e2a312"), Color("22b8b0"), Color("1c5ea8"), Color("ecdfbf")]
const NAME_LENGTH := 16
## Each upgrade: [property, name in the shop, what it does, name in tuning.cfg, price per level].
## Tires gain the most distance, so they cost the most. The engine gains the least.
const UPGRADES: Array[Array] = [
	["engine", "ENGINE", "More pull from the engine.", "engine_power", [100, 200, 350]],
	["grip", "TIRES", "Pulls harder at every height.", "tire_grip", [200, 400, 650]],
	["bars", "WHEELIE BARS", "A slam costs you less speed.", "wheelie_bars", [150, 300, 500]],
]
const MAX_LEVEL := 3
## How much each level adds.
const STEP := 0.05

var name := "RED ROOSTER"
var paint := 0
var number := 17
var psi := 12.0
var ballast := 200.0
## The furthest pull that has counted, in feet.
var best_feet := 0.0
var money := 0
## Upgrade levels bought, 0 to MAX_LEVEL.
var engine := 0
var grip := 0
var bars := 0


## Puts the garage choices into the numbers the physics reads.
func apply(tuning: Tuning) -> void:
	tuning.override("setup", "tire_pressure_psi", psi)
	tuning.override("setup", "front_ballast_lb", ballast)
	for upgrade in UPGRADES:
		tuning.override("upgrades", upgrade[3], 1.0 + STEP * int(get(upgrade[0])))


## What the next level costs, or 0 when there is none left.
func price(upgrade: String) -> int:
	var level: int = get(upgrade)
	for row in UPGRADES:
		if row[0] == upgrade and level < MAX_LEVEL:
			return row[4][level]
	return 0


func buy(upgrade: String) -> bool:
	var cost := price(upgrade)
	if cost == 0 or money < cost:
		return false
	money -= cost
	set(upgrade, int(get(upgrade)) + 1)
	return true


func save(path := PATH) -> void:
	var file := ConfigFile.new()
	for key: String in ["name", "paint", "number", "psi", "ballast", "best_feet", "money",
			"engine", "grip", "bars"]:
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
	money = maxi(file.get_value("garage", "money", money), 0)
	for upgrade in UPGRADES:
		set(upgrade[0], clampi(file.get_value("garage", upgrade[0], 0), 0, MAX_LEVEL))
	# Cooling is gone. Whoever bought it gets the same level of wheelie bars.
	if not file.has_section_key("garage", "bars"):
		bars = clampi(file.get_value("garage", "cooling", 0), 0, MAX_LEVEL)
