class_name IslandTracker
extends Node
## Knows on which island the runner is, however they got there.

signal changed(island: String)

## Seconds between two looks, and how long somebody has to be on an island
## before it counts. A jump along the edge then changes nothing.
@export var interval := 0.15
@export var settle_seconds := 0.45

var current := IslandAtlas.HOME
var _runner: SunskipRunner
var _wait := 0.0
var _candidate := ""
var _since := 0.0

func setup(runner: SunskipRunner) -> void:
	_runner = runner

## For arrivals through a rift, where there is nothing to wait for.
func set_island(id: String) -> void:
	_candidate = ""
	if id != current:
		current = id
		changed.emit(id)

func _physics_process(delta: float) -> void:
	_wait -= delta
	_since += delta
	if _wait > 0.0 or not is_instance_valid(_runner) or _runner.carried:
		return
	_wait = interval
	var here := IslandAtlas.island_at(_runner.global_position)
	if here.is_empty() or here == current:
		_candidate = ""
	elif here != _candidate:
		_candidate = here
		_since = 0.0
	elif _since >= settle_seconds:
		set_island(here)
