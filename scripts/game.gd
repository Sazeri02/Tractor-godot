extends Node
## The whole game: the garage, then a county fair of three pulls, then the results.

const PULLS := 3
const GARAGE := preload("res://scenes/garage.tscn")
const TRACK := preload("res://scenes/main.tscn")

var _setup := GarageSetup.new()
## The garage or the track, whichever is on screen.
var _place: Node
var _feet: Array[float] = []
var _results: FairResults


func _ready() -> void:
	add_child(ScreenFit.new())
	_setup.load_saved()
	show_garage()


func show_garage() -> void:
	_clear()
	var garage: GarageView = GARAGE.instantiate()
	_place = garage
	add_child(garage)
	var menu := GarageMenu.new()
	garage.add_child(menu)
	menu.setup(_setup, garage)
	menu.track_pressed.connect(start_fair)


func start_fair() -> void:
	_setup.save()
	_clear()
	_feet.clear()
	var track := TRACK.instantiate()
	_setup.apply(track.tuning)
	track.tractor_number = _setup.number
	track.pull_finished.connect(_on_pull_finished)
	track.next_requested.connect(_on_next_requested)
	track.garage_requested.connect(show_garage, CONNECT_DEFERRED)
	_place = track
	add_child(track)


func _on_pull_finished(feet: float) -> void:
	_feet.append(feet)
	_setup.best_feet = maxf(_setup.best_feet, feet)
	_setup.save()


func _on_next_requested() -> void:
	if _feet.size() < PULLS:
		_place.start_pull(_feet.size() + 1, PULLS)
	elif not _results:
		_place.hide_display()
		# Freeze the track behind the results.
		_place.process_mode = Node.PROCESS_MODE_DISABLED
		_results = FairResults.new()
		add_child(_results)
		_results.show_fair(_setup, _feet)
		_results.garage_pressed.connect(show_garage, CONNECT_DEFERRED)
		_results.again_pressed.connect(start_fair, CONNECT_DEFERRED)


func _clear() -> void:
	for node: Node in [_place, _results]:
		if node:
			remove_child(node)
			node.queue_free()
	_place = null
	_results = null
