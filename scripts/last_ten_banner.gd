class_name LastTenBanner
extends Control
## The picture for the last ten feet: the edges of the screen darken to red, and big words
## beat faster the closer the end is.

var _tension := 0.0
var _beat := 0.0
var _words := "LAST TEN FEET"
var _edge := TextureRect.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	gradient.colors = PackedColorArray([Color(0.5, 0.05, 0.0, 0.0), Color(0.5, 0.05, 0.0, 0.0), Color(0.32, 0.02, 0.0, 0.85)])
	var picture := GradientTexture2D.new()
	picture.gradient = gradient
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 1.0)
	_edge.texture = picture
	_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge.show_behind_parent = true
	add_child(_edge)
	hide()


## real_delta is in real seconds, not slowed down.
func show_moment(on: bool, tension: float, real_delta: float) -> void:
	visible = on
	if not on:
		_beat = 0.0
		return
	_tension = tension
	_beat += real_delta * lerpf(1.6, 4.5, tension)
	_edge.modulate.a = lerpf(0.45, 1.0, tension) * (0.85 + 0.15 * cos(_beat * TAU))
	queue_redraw()


func _draw() -> void:
	var pop := exp(-4.0 * fposmod(_beat, 1.0))
	var tall := int(64.0 + 12.0 * pop)
	var at := Vector2(0, 236.0 + tall * 0.3)
	var color := HudStyle.ACCENT.lerp(HudStyle.BAD.lightened(0.15), _tension)
	draw_string_outline(HudStyle.font(), at, _words, HORIZONTAL_ALIGNMENT_CENTER, size.x, tall, 18, Color(0.08, 0.03, 0.02, 0.95))
	draw_string(HudStyle.font(), at, _words, HORIZONTAL_ALIGNMENT_CENTER, size.x, tall, color)
