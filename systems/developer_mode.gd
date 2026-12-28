class_name DeveloperMode
extends Node
## Tools for looking around and testing: free flight and jumps between islands.
## While it is on nothing is earned or saved, and turning it off puts the
## runner back where they were.

signal changed(on: bool)

var on: bool:
	get: return _progress.developer_unlock
var _runner: SunskipRunner
var _camera: FollowCamera
var _progress: ParkourProgress
var _journey: TutorialJourney
var _from := Vector3.ZERO
var _heading := 0.0

func setup(runner: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, journey: TutorialJourney) -> void:
	_runner = runner
	_camera = camera
	_progress = progress
	_journey = journey

func turn(enabled: bool) -> void:
	if enabled == on or _journey.travelling:
		return
	if enabled:
		_from = _runner.footing()
		_heading = _runner.local_input.camera_yaw
	else:
		fly(false)
	_progress.set_developer_mode(enabled)
	if not enabled:
		_put(_from, _heading)
	changed.emit(enabled)

func fly(enabled: bool) -> void:
	if enabled != _runner.flying and (on or not enabled) and not _runner.carried:
		_runner.set_flying(enabled)

func go(spot: IslandAtlas.Spot) -> void:
	if not on or _journey.travelling:
		return
	var flying := _runner.flying
	_put(spot.arrival_point(), spot.heading)
	_runner.set_flying(flying)

func _put(at: Vector3, heading: float) -> void:
	_runner.place_at(at, heading)
	_camera.face(Vector3.FORWARD.rotated(Vector3.UP, heading))
	var island := IslandAtlas.island_at(at)
	if not island.is_empty():
		_journey.tracker.set_island(island)

func _unhandled_input(event: InputEvent) -> void:
	if on and not get_tree().paused and _runner.local_input.enabled and event.is_action_pressed("free_flight") and not event.is_echo():
		fly(not _runner.flying)
		get_viewport().set_input_as_handled()
