class_name DriverControls
extends RefCounted
## What the driver is doing at one moment. It packs into one whole number, so a run can
## be recorded, and rounds to the same steps the recording can hold.

## 0 is closed, 1 is wide open.
var throttle := 0.0


## The controls after rounding, which is what a recording will play back.
static func make(gas: float) -> DriverControls:
	return unpack(int(roundf(clampf(gas, 0.0, 1.0) * 255.0)))


static func unpack(packed: int) -> DriverControls:
	var controls := DriverControls.new()
	controls.throttle = packed / 255.0
	return controls


func pack() -> int:
	return int(roundf(throttle * 255.0))
