class_name Tuning
extends RefCounted
## Reads settings/tuning.cfg. Every gameplay number lives in that file.

const PATH := "res://settings/tuning.cfg"

var _file := ConfigFile.new()


func _init(path := PATH) -> void:
	var err := _file.load(path)
	if err != OK:
		push_error("Could not read %s (error %d)" % [path, err])


## Returns one number, and complains loudly if the file does not have it.
func num(section: String, key: String) -> float:
	if not _file.has_section_key(section, key):
		push_error("tuning.cfg is missing [%s] %s" % [section, key])
		return 0.0
	return float(_file.get_value(section, key))


## Changes a number in memory only. Used by tests and, later, by upgrades.
func override(section: String, key: String, value: float) -> void:
	_file.set_value(section, key, value)


## Switches to the dirt and sled of one pull of the fair, 1 to 3.
func use_pull(pull: int) -> void:
	var section := "pull_%d" % pull
	for key in _file.get_section_keys(section):
		var parts := key.split("/")
		override(parts[0], parts[1], num(section, key))
