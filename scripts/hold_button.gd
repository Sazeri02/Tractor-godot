class_name HoldButton
extends Control
## An on-screen button that counts for as long as a finger rests on it. Each one keeps
## track of its own finger, so steering, throttle and boost can be held together.

signal held(down: bool)

var words := ""
var color := HudStyle.INK
var _finger := -1
var _down := false


func _init(button_words: String, button_color := HudStyle.INK) -> void:
	words = button_words
	color = button_color


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var at := (make_input_local(event) as InputEventScreenTouch).position
		if event.pressed and _finger < 0 and Rect2(Vector2.ZERO, size).has_point(at):
			_finger = event.index
			_set_down(true)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			_set_down(false)


## For a mouse on a touch screen device. Clicks that Godot makes up from touches are skipped.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_set_down(event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_finger = -1
		_set_down(false)


func _set_down(down: bool) -> void:
	if down == _down:
		return
	_down = down
	held.emit(down)
	queue_redraw()


func _draw() -> void:
	draw_style_box(HudStyle.panel(color if _down else HudStyle.DARK), Rect2(Vector2.ZERO, size))
	var tall := 46 if words.length() < 3 else 26
	draw_string(HudStyle.font(), Vector2(0, size.y / 2.0 + tall * 0.36), words, HORIZONTAL_ALIGNMENT_CENTER,
			size.x, tall, HudStyle.DARK if _down else color)
