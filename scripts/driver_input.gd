class_name DriverInput
extends Node
## Reads the keys, the screen and a gamepad.
##
## Gas is the up arrow, W, or pressing anywhere on the screen: hold it to open the
## throttle, let go to ease off. Left and right, or A and D, steer. Space boosts while the
## gas is held, and is plain gas on its own. Letters are checked by position and by
## letter, so they work on every keyboard layout.
## The on-screen throttle and a gamepad trigger can hold any amount in between.

signal restart_pressed
signal camera_pressed
signal retake_pressed

const STICK_DEAD_ZONE := 0.15

## 0 is closed, 1 is wide open.
var throttle := 0.0

var _open_rate: float
var _close_rate: float
## Whether pressing anywhere on the screen counts as gas.
var screen_is_gas := true
var _pressing_screen := false
## Where the on-screen throttle is being held, or -1 when nobody is touching it.
var _slider := -1.0
## Held on-screen buttons.
var _button_steer := 0.0
var _button_boost := false


func setup(tuning: Tuning) -> void:
	_open_rate = 1.0 / tuning.num("controls", "gas_open_seconds")
	_close_rate = 1.0 / tuning.num("controls", "gas_close_seconds")


## The on-screen throttle calls this with 0 to 1 while it is held, and -1 when let go.
func hold_slider(value: float) -> void:
	_slider = value


## The on-screen steering buttons: -1 left, 1 right, 0 when let go.
func hold_steer(value: float) -> void:
	_button_steer = value


## The on-screen boost button. It opens the throttle too, so one thumb is enough.
func hold_boost(held: bool) -> void:
	_button_boost = held


func gas_held() -> bool:
	return _gas_without_space() or _space()


func boost_held() -> bool:
	return _button_boost or (_space() and _gas_without_space()) \
			or Input.is_joy_button_pressed(0, JOY_BUTTON_A) \
			or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)


## -1 is left, 1 is right.
func steer() -> float:
	var stick := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(stick) > STICK_DEAD_ZONE:
		return stick
	var turn := _button_steer
	if _key(KEY_LEFT) or _key(KEY_A):
		turn -= 1.0
	if _key(KEY_RIGHT) or _key(KEY_D):
		turn += 1.0
	return clampf(turn, -1.0, 1.0)


func controls() -> DriverControls:
	# The first touch of the gas starts the pull. The clutch looks after itself.
	return DriverControls.make(throttle, steer(), boost_held(), throttle > 0.0)


## Call once per physics tick.
func update(delta: float) -> void:
	# The slider and the trigger ask for an exact amount. A key asks for everything.
	var wanted := 1.0 if gas_held() else 0.0
	if _button_boost:
		wanted = 1.0
	elif _slider >= 0.0:
		wanted = _slider
	elif _trigger() > 0.05:
		wanted = _trigger()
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
		_slider = -1.0
		_button_steer = 0.0
		_button_boost = false


func _gas_without_space() -> bool:
	return _pressing_screen or _button_boost or _slider > 0.05 or _trigger() > 0.05 \
			or _key(KEY_UP) or _key(KEY_W)


func _space() -> bool:
	return Input.is_physical_key_pressed(KEY_SPACE)


func _key(key: Key) -> bool:
	return Input.is_physical_key_pressed(key) or Input.is_key_pressed(key)


func _trigger() -> float:
	return Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
