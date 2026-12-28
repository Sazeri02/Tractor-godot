class_name Music
extends Node
## A country rock loop. As the money at risk grows, drums come in over it and it all speeds
## up. Add it to the scene and call set_tension() whenever the risk changes.

var _song := AudioStreamPlayer.new()
var _drive := AudioStreamPlayer.new()
var _wanted := 0.0
var _now := 0.0
## Overall loudness, 0 to 1.
var volume := 0.4


func _ready() -> void:
	for pair: Array in [[_song, "music"], [_drive, "music_drive"]]:
		var stream := (load(Sound.FOLDER + pair[1] + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		var player: AudioStreamPlayer = pair[0]
		player.stream = stream
		add_child(player)
	_drive.volume_db = -80.0
	_song.volume_db = linear_to_db(volume)
	# Started together, so they stay in step.
	_song.play()
	_drive.play()


## 0 is calm, 1 is everything on the line.
func set_tension(amount: float) -> void:
	_wanted = clampf(amount, 0.0, 1.0)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_now = lerpf(_now, _wanted, 1.0 - exp(-4.0 * real))
	_song.volume_db = linear_to_db(volume * (1.0 - 0.15 * _now))
	_drive.volume_db = linear_to_db(maxf(volume * smoothstep(0.15, 0.75, _now) * 1.6, 0.0001))
	var speed := 1.0 + 0.18 * _now
	_song.pitch_scale = speed
	_drive.pitch_scale = speed
