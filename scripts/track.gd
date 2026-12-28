class_name Track
extends RefCounted
## The strip of dirt: how grippy each spot is, and how dug up it has become.
##
## It is a grid. Rows run along the track and columns run across it. A line of dark,
## tacky dirt winds from side to side, and the dirt beside it is pale and slick.

const CELL := 0.25
const LENGTH := 125.0
## Track positions start behind the start line, so the parked wheels have dirt under them.
const START := -8.0
const ROWS := 500
const COLUMNS := 16
const COLUMN_WIDTH := 0.5
## The left edge of the grid, in metres from the middle of the track.
const LEFT := -4.0
## The line runs straight for this long, so the start needs no steering.
const STRAIGHT_START := 9.0

## Fixed for a given seed. -1 is the driest, palest dirt, +1 the tackiest, darkest.
## The cell at a row and column is number row * COLUMNS + column.
var quality := PackedFloat32Array()
## 0 is packed dirt, 1 is a fully dug hole. Changes during the run.
var dug := PackedFloat32Array()

## Where the good line lies at every bend, in metres right of the middle.
var _bends := PackedFloat32Array()
var _bend_gap: float


func _init(tuning: Tuning) -> void:
	var track_seed := int(tuning.num("dirt", "track_seed"))
	_bend_gap = tuning.num("dirt", "bend_every_m")
	_place_bends(track_seed, tuning.num("dirt", "bend_width_m"))

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.seed = track_seed
	noise.frequency = 0.25
	var half := tuning.num("dirt", "line_width_m") / 2.0
	quality.resize(ROWS * COLUMNS)
	dug.resize(ROWS * COLUMNS)
	for row in ROWS:
		var x := START + row * CELL
		var line := line_at(x)
		for column in COLUMNS:
			var across := LEFT + (column + 0.5) * COLUMN_WIDTH
			var off := smoothstep(half - 0.35, half + 0.75, absf(across - line))
			quality[row * COLUMNS + column] = clampf(
					lerpf(0.9, -0.85, off) + noise.get_noise_2d(x, across) * 0.4, -1.0, 1.0)


## The bends swap sides most of the time, so there is always another one coming.
func _place_bends(track_seed: int, width: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = track_seed
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	_bends.append(0.0)
	for i in ceili(LENGTH / _bend_gap) + 1:
		_bends.append(side * width * rng.randf_range(0.55, 1.0))
		if rng.randf() < 0.8:
			side = -side


## Where the middle of the good line is, in metres right of the middle of the track.
func line_at(x: float) -> float:
	var along := maxf((x - STRAIGHT_START) / _bend_gap, 0.0)
	var i := mini(int(along), _bends.size() - 2)
	return lerpf(_bends[i], _bends[i + 1], smoothstep(0.0, 1.0, along - i))


func row_at(x: float) -> int:
	return clampi(int((x - START) / CELL), 1, ROWS - 2)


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
