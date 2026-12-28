class_name ChallengeSession
extends Node3D

signal completed(result: Dictionary)
signal began(route: ChallengeRoute)
signal checkpoint_reached(number: int, total: int)

const BEACON := preload("res://scenes/interaction_target.tscn")
const LABEL := preload("res://scenes/trail_marker.tscn")

var routes: Array[ChallengeRoute] = []
var active: ChallengeRoute
var last_trial: ChallengeRoute
var elapsed := 0.0
var index := 0
var best_chain := 0
var combo_inside := true
var _runner: SunskipRunner
var _progress: ParkourProgress
var _gate := ChallengeGate.new()

func setup(player: SunskipRunner, progress: ParkourProgress, definitions: Array[ChallengeRoute]) -> void:
	_runner = player
	_progress = progress
	routes = definitions
	add_child(_gate)
	for route in routes:
		_place_beacon(route)

func lookup(id: String) -> ChallengeRoute:
	for route in routes:
		if route.id == id:
			return route
	return null

func start(route: ChallengeRoute) -> void:
	if route == null:
		return
	active = route
	last_trial = route
	elapsed = 0.0
	index = 0
	best_chain = 0
	combo_inside = true
	_progress.clear_combo()
	_update_gate()
	began.emit(route)

func restart() -> void:
	start(active if active != null else last_trial)

func stop() -> void:
	if active == null:
		return
	if active.kind == ChallengeRoute.Kind.FREESTYLE:
		_finish(active.medal(best_chain))
	else:
		_finish("")

func clear() -> void:
	active = null
	_gate.hide()
	_progress.clear_combo()

func _physics_process(delta: float) -> void:
	if active == null:
		return
	elapsed += delta
	var at := _runner.global_position
	if active.kind == ChallengeRoute.Kind.FREESTYLE:
		var in_area := active.field_bounds.has_point(Vector2(at.x, at.z))
		if combo_inside and not in_area:
			_progress.clear_combo()
		combo_inside = in_area
		if in_area:
			best_chain = maxi(best_chain, _progress.combo_score)
		if best_chain >= active.score_targets.z or elapsed >= active.duration:
			_finish(active.medal(best_chain))
		return
	if elapsed > active.duration:
		_finish("")
		return
	var current := active.checkpoints[index]
	if Vector2(current.x - at.x, current.z - at.z).length() > active.checkpoint_radius:
		return
	if absf(current.y - at.y) > active.vertical_tolerance:
		return
	if active.kind == ChallengeRoute.Kind.PRECISION and not _runner.is_on_floor():
		return
	index += 1
	checkpoint_reached.emit(index, active.checkpoints.size())
	if index == active.checkpoints.size():
		_finish(active.medal(elapsed))
	else:
		_update_gate()

func _update_gate() -> void:
	if active.checkpoints.is_empty():
		_gate.hide()
		return
	var point := active.checkpoints[index]
	var previous := active.start if index == 0 else active.checkpoints[index - 1]
	var heading := point - previous
	heading.y = 0.0
	_gate.point_at(point, heading, "%d" % (index + 1), active.kind == ChallengeRoute.Kind.PRECISION)

func _finish(rating: String) -> void:
	var score_mode := active.kind == ChallengeRoute.Kind.FREESTYLE
	var value := float(best_chain) if score_mode else elapsed
	var saved := {"best": false, "xp": 0}
	if not rating.is_empty():
		saved = _progress.finish_challenge(active.id, value, rating, score_mode)
	var result := {
		"title": active.title, "id": active.id, "rating": rating, "elapsed": elapsed,
		"value": value, "style": score_mode, "record": saved.best, "xp": saved.xp,
		"practice": _progress.developer_unlock, "checkpoints": index, "total": active.checkpoints.size(),
		"target": active.score_targets.x
	}
	active = null
	_gate.hide()
	completed.emit(result)

func _place_beacon(route: ChallengeRoute) -> void:
	var side := route.start_direction.cross(Vector3.UP).normalized()
	var location := route.start + side * 0.80
	location.y = ValleyGround.height(location.x, location.z)
	var station := Node3D.new()
	station.position = location
	station.rotation.y = atan2(-route.start_direction.x, -route.start_direction.z)
	add_child(station)
	var target := BEACON.instantiate() as InteractionTarget
	target.title = route.title
	target.set_meta(&"trial", route.id)
	target.reach = 1.45
	station.add_child(target)
	var marker := LABEL.instantiate() as TrailMarker
	marker.title = ["SPEED RUN","SIX STONE STEPS","FREESTYLE"][route.kind]
	marker.subtitle = "E   START TRIAL"
	marker.width = 2.11
	marker.accent = Color("#8be3cd")
	# Place the sign off the center line so it leaves the first jump clear.
	marker.position.x = 0.75
	station.add_child(marker)
