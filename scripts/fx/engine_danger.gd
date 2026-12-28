class_name EngineDanger
extends Node3D
## The engine getting closer to letting go, so that holding on is scary: a knock that gets
## louder and faster, the nose shaking, grey then black smoke, fire licking out and a red
## glow that pulses. Add it to TractorView.body() and call show_level() every frame.

## Where the engine sits on the tractor.
const ENGINE := Vector3(0, 1.0, -1.7)

var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _sparks: CPUParticles3D
var _glow := OmniLight3D.new()
var _knock := AudioStreamPlayer.new()
var _bang_in := 0.5
var _bang := AudioStreamPlayer.new()
var _clock := 0.0


func _ready() -> void:
	_smoke = Puffs.stream(self, ENGINE + Vector3(0, 0.2, 0), 0.6, 44, 1.3,
			Puffs.ramp([Color(0.75, 0.75, 0.75, 0.7), Color(0.6, 0.6, 0.6, 0.4), Color(0.6, 0.6, 0.6, 0.0)]))
	_smoke.local_coords = false
	_fire = Puffs.stream(self, ENGINE, 0.45, 40, 0.4, Puffs.fire(), Vector3.UP, 2.6)
	_fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fire.emission_box_extents = Vector3(0.35, 0.05, 0.6)
	_sparks = Puffs.stream(self, ENGINE, 0.09, 24, 0.5,
			Puffs.ramp([Color(1, 0.95, 0.7), Color(1, 0.6, 0.1), Color(1, 0.3, 0, 0)]), Vector3.UP, 5.0, true)
	_sparks.spread = 70.0
	_sparks.gravity = Vector3(0, -9.0, 0)
	_glow.light_color = Color("ff3d14")
	_glow.omni_range = 6.0
	_glow.light_energy = 0.0
	_glow.position = ENGINE + Vector3(0, 0.6, 0)
	add_child(_glow)
	var stream := (load(Sound.FOLDER + "knock.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	_knock.stream = stream
	add_child(_knock)
	_bang.stream = load(Sound.FOLDER + "crash.wav")
	add_child(_bang)


## `level` runs from 0, cold, to 1, about to blow. Returns how far to shake the tractor's body.
func show_level(level: float, running: bool, delta: float) -> Vector3:
	_clock += delta
	var danger := clampf((level - 0.35) / 0.65, 0.0, 1.0) if running else 0.0
	_smoke.emitting = danger > 0.05
	_smoke.color = Color.WHITE.lerp(Color(0.12, 0.1, 0.1), clampf(danger * 1.5 - 0.4, 0.0, 1.0))
	_smoke.scale_amount_max = 0.8 + danger * 1.6
	_fire.emitting = danger > 0.6
	_fire.initial_velocity_max = 1.5 + danger * 3.0
	_sparks.emitting = danger > 0.8
	var pulse := 0.5 + 0.5 * sin(_clock * lerpf(5.0, 22.0, danger))
	_glow.light_energy = danger * danger * (0.6 + 2.6 * pulse)

	if danger > 0.0 and not Sound.muted:
		_knock.volume_db = linear_to_db(clampf(danger * 1.3, 0.05, 1.0))
		_knock.pitch_scale = 0.85 + danger * 0.9
		if not _knock.playing:
			_knock.play()
	else:
		_knock.stop()
	# Sharp bangs out of the exhaust, coming closer together at the very end.
	_bang_in -= delta
	if danger > 0.65 and _bang_in <= 0.0:
		if not Sound.muted:
			_bang.volume_db = linear_to_db(0.35 + 0.5 * danger)
			_bang.pitch_scale = randf_range(1.6, 2.0)
			_bang.play()
		Puffs.burst(self, ENGINE + Vector3(0.4, 0.7, 0), 0.4, 8, 3.0, 0.25, Puffs.fire(), 0.0)
		_bang_in = lerpf(0.9, 0.14, clampf((danger - 0.65) / 0.35, 0.0, 1.0))
	var shake := 0.05 * danger * danger
	return Vector3(sin(_clock * 67.0), sin(_clock * 89.0), 0.0) * shake
