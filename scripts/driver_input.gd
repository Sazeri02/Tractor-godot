class_name DriverInput
extends Node
## Reads the keys, the screen and a gamepad.
##
## The game has one control: gas. It is the up arrow, W, Space, or pressing anywhere on the
## screen. Hold it to lift the nose and let go to drop it. W is checked by position and by
## letter, so it works on every keyboard layout. A gamepad trigger can hold any amount.

signal restart_pressed
signal camera_pressed
signal retake_pressed

## 0 is closed, 1 is wide open.
var throttle := 0.0

var _open_rate: float
var _close_rate: float
## Whether pressing anywhere on the screen counts as gas.
var screen_is_gas := true
var _pressing_screen := false


func setup(tuning: Tuning) -> void:
	_open_rate = 1.0 / tuning.num("controls", "gas_open_seconds")
	_close_rate = 1.0 / tuning.num("controls", "gas_close_seconds")


func gas_held() -> bool:
	return _pressed() or _trigger() > 0.05


func controls() -> DriverControls:
	return DriverControls.make(throttle)


## Call once per physics tick.
func update(delta: float) -> void:
	# The trigger asks for an exact amount. A key asks for everything.
	var wanted := 1.0 if _pressed() else _trigger()
	var rate := _open_rate if wanted > throttle else _close_rate
	throttle = move_toward(throttle, wanted, rate * delta)


## Buttons on screen take their own clicks first, so only presses elsewhere count as gas.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_pressing_screen = screen_is_gas
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R, KEY_ENTER:
				restart_pressed.emit()
			KEY_T:
				retake_pressed.emit()
			KEY_C:
				camera_pressed.emit()
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_START:
				restart_pressed.emit()
			JOY_BUTTON_X:
				retake_pressed.emit()
			JOY_BUTTON_Y:
				camera_pressed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pressing_screen = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pressing_screen = false


func _pressed() -> bool:
	return _pressing_screen or _key(KEY_UP) or _key(KEY_W) or _key(KEY_SPACE) \
			or Input.is_joy_button_pressed(0, JOY_BUTTON_A)


func _key(key: Key) -> bool:
	return Input.is_physical_key_pressed(key) or Input.is_key_pressed(key)


func _trigger() -> float:
	return Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
