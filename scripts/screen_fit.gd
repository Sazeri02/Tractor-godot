class_name ScreenFit
extends Node
## Keeps text readable on phones, and lowers the 3D sharpness if the game runs slowly.

## The 3D picture never needs more pixels than this, however sharp the screen is.
const MAX_PIXELS := 1920.0 * 1080.0
const LOWEST_SCALE := 0.45
const TOO_SLOW := 48.0

var _scale_limit := 1.0
var _clock := 0.0
var _frames := 0


func _ready() -> void:
	get_window().size_changed.connect(_fit)
	_fit()


func _process(delta: float) -> void:
	_clock += delta
	_frames += 1
	if _clock < 1.0:
		return
	# The first second includes loading, and a hidden tab barely draws. Skip both.
	var fps := _frames / _clock
	if fps < TOO_SLOW and fps > 3.0 and Engine.get_process_frames() > 90 and _scale_limit > LOWEST_SCALE:
		_scale_limit = maxf(_scale_limit * 0.8, LOWEST_SCALE)
		if _scale_limit < 0.7:
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		_fit()
	_clock = 0.0
	_frames = 0


func _fit() -> void:
	var window := get_window()
	var pixels := Vector2(window.size)
	if pixels.x < 1.0 or pixels.y < 1.0:
		return
	# Words are laid out for this size and stretched to the window.
	window.content_scale_size = Vector2i(720, 1100) if pixels.x < pixels.y else Vector2i(1120, 630)
	var sharpness := minf(1.0, sqrt(MAX_PIXELS / (pixels.x * pixels.y)))
	get_viewport().scaling_3d_scale = minf(sharpness, 1.0) * _scale_limit
