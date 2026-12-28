extends Node
## The whole game: the garage, then a county fair of three pulls, then the prize money.

const PULLS := 3
const GARAGE := preload("res://scenes/garage.tscn")
const TRACK := preload("res://scenes/main.tscn")

var _setup := GarageSetup.new()
## The garage or the track, whichever is on screen.
var _place: Node
var _feet: Array[float] = []
var _results: FairResults
## Money taken for repairs during this fair.
var _repairs := 0
var _round := 1
## The last counted pull blew the engine.
var _blown := false


func _ready() -> void:
	add_child(ScreenFit.new())
	_setup.load_saved()
	show_garage()


func _process(_delta: float) -> void:
	if not _place is GarageView and _place and not _results:
		_show_standing()


## Where you are right now, counting the pull in progress.
func _show_standing() -> void:
	# Once a pull has counted, its round is the one on screen until the next one starts.
	var rounds := _round
	var best: float = _feet.max() if not _feet.is_empty() else 0.0
	if _feet.size() < rounds:
		best = maxf(best, _place.distance_feet())
	var words := Fair.standing_words(best, rounds)
	if _feet.size() == rounds and _blown:
		words += "\nENGINE REPAIR  -$%d" % Fair.REPAIR
	_place.set_standing(words)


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
	_repairs = 0
	_round = 1
	_blown = false
	var track := TRACK.instantiate()
	_setup.apply(track.tuning)
	track.tractor_number = _setup.number
	track.pull_finished.connect(_on_pull_finished)
	track.next_requested.connect(_on_next_requested)
	track.garage_requested.connect(show_garage, CONNECT_DEFERRED)
	track.set_rivals(Fair.marks(_round), _setup.best_feet)
	_place = track
	add_child(track)


func _on_pull_finished(feet: float) -> void:
	_feet.append(feet)
	_setup.best_feet = maxf(_setup.best_feet, feet)
	_blown = _place.ending_name() == "BLOWN"
	if _blown:
		var bill := mini(Fair.REPAIR, _setup.money)
		_setup.money -= bill
		_repairs += bill
	_setup.save()


func _on_next_requested() -> void:
	if _feet.size() < PULLS:
		_round = _feet.size() + 1
		_blown = false
		_place.set_rivals(Fair.marks(_round), _setup.best_feet)
		_place.start_pull(_round, PULLS)
	elif not _results:
		_place.hide_display()
		# Freeze the track behind the results.
		_place.process_mode = Node.PROCESS_MODE_DISABLED
		# The prize is paid once, as the results go up.
		var place := Fair.place_of(_feet.max(), PULLS)
		_setup.money += Fair.PRIZES[place - 1]
		_setup.save()
		_results = FairResults.new()
		add_child(_results)
		_results.show_fair(_setup, _feet, _repairs)
		_results.garage_pressed.connect(show_garage, CONNECT_DEFERRED)
		_results.again_pressed.connect(start_fair, CONNECT_DEFERRED)


func _clear() -> void:
	for node: Node in [_place, _results]:
		if node:
			remove_child(node)
			node.queue_free()
	_place = null
	_results = null
