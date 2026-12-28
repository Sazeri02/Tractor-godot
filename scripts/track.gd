class_name Track
extends RefCounted
## The strip of dirt: how grippy each spot is, and how dug up it has become.

const CELL := 0.25
const LENGTH := 125.0
## Track positions start behind the start line, so the parked wheels have dirt under them.
const START := -8.0
const START_PAD := 14.0
const START_QUALITY := 0.4

## Fixed for a given seed. -1 is the driest, palest dirt, +1 the tackiest, darkest.
var quality := PackedFloat32Array()
## 0 is packed dirt, 1 is a fully dug hole. Changes during the run.
var dug := PackedFloat32Array()


func _init(tuning: Tuning) -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.seed = int(tuning.num("dirt", "track_seed"))
	noise.frequency = 0.5 / tuning.num("dirt", "patch_length_m")
	var count := int(LENGTH / CELL)
	quality.resize(count)
	dug.resize(count)
	for i in count:
		var x := START + i * CELL
		var natural := clampf(noise.get_noise_1d(x) * 1.7, -1.0, 1.0)
		# The crew packs the start line, so every pull begins on fair dirt.
		quality[i] = lerpf(START_QUALITY, natural, smoothstep(START_PAD * 0.4, START_PAD, x))


func cell_at(x: float) -> int:
	return clampi(int((x - START) / CELL), 1, quality.size() - 2)


## The tire touches three cells at once.
func quality_at(x: float) -> float:
	var i := cell_at(x)
	return (quality[i - 1] + quality[i] + quality[i + 1]) / 3.0


func dug_at(x: float) -> float:
	var i := cell_at(x)
	return (dug[i - 1] + dug[i] + dug[i + 1]) / 3.0


func dig(x: float, amount: float) -> void:
	var i := cell_at(x)
	for c in range(i - 1, i + 2):
		dug[c] = minf(dug[c] + amount, 1.0)
