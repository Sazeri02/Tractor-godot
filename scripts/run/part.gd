class_name Part
extends RefCounted
## One wild part on the tractor. A part changes the numbers in RunSim's "What parts change"
## when it is fitted, and may act during the pull. The parts themselves are in Parts.
##
## The same Part object stays on the tractor for the whole run, so it can remember things
## between pulls. fit() runs at the start of every pull: reset anything that lasts one pull.

var id := ""
var title := ""
## What it does, and what it costs, as the player reads them. One short line each.
var gives := ""
var costs := ""
## What EngineKit bolts onto the tractor for it. "" shows nothing.
var look := ""
## How often it is offered, compared with 1.
var weight := 1.0


func fit(_sim: RunSim) -> void:
	pass


## Every tick while pulling.
func step(_sim: RunSim, _dt: float) -> void:
	pass


## Anything told by the sim: see the list in Impact. `event` can be changed.
func happened(_sim: RunSim, _what: String, _event: Dictionary) -> void:
	pass


## The engine is about to blow. Bring the heat down and return true to stop it.
func saves(_sim: RunSim) -> bool:
	return false
