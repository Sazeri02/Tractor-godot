class_name Track
extends RefCounted
## The strip of dirt: its ridges and holes, how much each spot grips, and how dug up it is.
##
## Ridges and holes kick the nose of the tractor, and soft patches make it sag. They come
## about once a second, closer together as the tractor slows down late in the pull.
##
## Grip and digging are kept in a grid. Rows run along the track and columns run across it.

const CELL := 0.25
const LENGTH := 125.0
const LONG := 290.0
## Track positions start behind the start line, so the parked wheels have dirt under them.
const START := -8.0
const COLUMNS := 16
const COLUMN_WIDTH := 0.5
## The left edge of the grid, in metres from the middle of the lane.
const LEFT := -4.0
## The first metres are flat, so the player can find the balance.
const FLAT_START := 9.0
## The shape of the ground is stored this finely, in metres.
const FINE := 0.1

## [x, height, half the length] of every bump. Negative heights are holes.
var bumps: Array[Vector3] = []
## Fixed for a given seed. -1 is soft and slick, +1 is firm and tacky.
## The cell at a row and column is number row * COLUMNS + column.
var quality := PackedFloat32Array()
## 0 is packed dirt, 1 is a fully dug hole. Changes during the run.
var dug := PackedFloat32Array()

var length := LENGTH
var rows := 500

var _heights := PackedFloat32Array()


## The run needs a longer strip than the county fair, with no ridges or holes of its own.
func _init(tuning: Tuning, long := false) -> void:
	if long:
		length = LONG
		rows = int(LONG / CELL)
		quality.resize(rows * COLUMNS)
		dug.resize(rows * COLUMNS)
		_heights.resize(int((length - START) / FINE) + 2)
		quality.fill(0.2)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tuning.num("dirt", "track_seed"))
	_place_bumps(rng, tuning)
	_place_patches(rng, tuning)


func _place_bumps(rng: RandomNumberGenerator, tuning: Tuning) -> void:
	var height := tuning.num("dirt", "bump_height_m")
	var holes := tuning.num("dirt", "share_of_holes")
	var x := FLAT_START
	while x < length + START:
		var tall := height * rng.randf_range(0.7, 1.15)
		var half := rng.randf_range(0.7, 1.0)
		if rng.randf() < holes:
			tall *= -0.8
		bumps.append(Vector3(x, tall, half))
		x += lerpf(tuning.num("dirt", "first_bump_gap_m"), tuning.num("dirt", "last_bump_gap_m"),
				clampf(x / 90.0, 0.0, 1.0)) * rng.randf_range(0.75, 1.3)
	_heights.resize(int((length - START) / FINE) + 2)
	for bump in bumps:
		var from := int((bump.x - bump.z - START) / FINE)
		for i in range(maxi(from, 0), mini(int((bump.x + bump.z - START) / FINE) + 1, _heights.size())):
			var away := (START + i * FINE - bump.x) / bump.z
			if absf(away) < 1.0:
				_heights[i] += bump.y * (0.5 + 0.5 * cos(PI * away))


## Stretches of soft and firm dirt, each a few metres long.
func _place_patches(rng: RandomNumberGenerator, tuning: Tuning) -> void:
	var soft := tuning.num("dirt", "softness")
	var uneven := tuning.num("dirt", "unevenness")
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.seed = int(tuning.num("dirt", "track_seed"))
	noise.frequency = 0.25
	quality.resize(rows * COLUMNS)
	dug.resize(rows * COLUMNS)
	var now := 0.5 - soft
	var next := now
	var ends := FLAT_START
	for row in rows:
		var x := START + row * CELL
		if x > ends:
			next = 0.5 - soft + uneven * (1.0 if next < 0.5 - soft else -1.0) * rng.randf_range(0.6, 1.0)
			ends = x + rng.randf_range(4.0, 8.0)
		now = move_toward(now, next, 0.35)
		for column in COLUMNS:
			quality[row * COLUMNS + column] = clampf(now + noise.get_noise_2d(x, column * COLUMN_WIDTH) * 0.15, -1.0, 1.0)


## How high the ground is, in metres.
func height_at(x: float) -> float:
	var at := clampf((x - START) / FINE, 0.0, _heights.size() - 2.0)
	var i := int(at)
	return lerpf(_heights[i], _heights[i + 1], at - i)


## How steeply the ground climbs. 0.1 is ten centimetres in a metre.
func slope_at(x: float) -> float:
	return (height_at(x + FINE) - height_at(x - FINE)) / (2.0 * FINE)


func row_at(x: float) -> int:
	return clampi(int((x - START) / CELL), 1, rows - 2)


func quality_at(x: float, across: float) -> float:
	return _read(quality, x, across)


func dug_at(x: float, across: float) -> float:
	return _read(dug, x, across)


## A tire is about as wide as a column, so it always rests on parts of two of them.
func _read(cells: PackedFloat32Array, x: float, across: float) -> float:
	var at := clampf((across - LEFT) / COLUMN_WIDTH - 0.5, 0.0, COLUMNS - 1.001)
	var column := int(at)
	var i := row_at(x) * COLUMNS + column
	return lerpf(cells[i], cells[i + 1], at - column)


func dig(x: float, across: float, amount: float) -> void:
	var at := clampf((across - LEFT) / COLUMN_WIDTH - 0.5, 0.0, COLUMNS - 1.001)
	var column := int(at)
	var row := row_at(x)
	for r in range(row - 1, row + 2):
		var i := r * COLUMNS + column
		dug[i] = minf(dug[i] + amount * (1.0 - at + column), 1.0)
		dug[i + 1] = minf(dug[i + 1] + amount * (at - column), 1.0)
