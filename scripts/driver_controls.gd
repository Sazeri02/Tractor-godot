class_name DriverControls
extends RefCounted
## What the driver is doing at one moment. It packs into one whole number, so a run can
## be recorded, and rounds to the same steps the recording can hold.

const BOOST_BIT := 0x10000
const GAS_BIT := 0x20000

## 0 is closed, 1 is wide open.
var throttle := 0.0
## -1 is full left, 1 is full right.
var steer := 0.0
var boost := false
## Whether any gas control is being held. The throttle opens and closes gradually, but the
## launch has to react the instant the player lets go.
var gas := false


## The controls after rounding, which is what a recording will play back.
static func make(gas: float, turn := 0.0, use_boost := false, holding := true) -> DriverControls:
	var controls := DriverControls.new()
	controls.throttle = roundf(clampf(gas, 0.0, 1.0) * 255.0) / 255.0
	controls.steer = roundf(clampf(turn, -1.0, 1.0) * 127.0) / 127.0
	controls.boost = use_boost
	controls.gas = holding
	return controls


static func unpack(packed: int) -> DriverControls:
	var controls := DriverControls.new()
	controls.throttle = (packed & 0xFF) / 255.0
	controls.steer = (((packed >> 8) & 0xFF) - 127) / 127.0
	controls.boost = (packed & BOOST_BIT) != 0
	controls.gas = (packed & GAS_BIT) != 0
	return controls


func pack() -> int:
	return int(roundf(throttle * 255.0)) | ((int(roundf(steer * 127.0)) + 127) << 8) \
			| (BOOST_BIT if boost else 0) | (GAS_BIT if gas else 0)
