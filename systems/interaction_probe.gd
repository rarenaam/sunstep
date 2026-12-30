class_name InteractionProbe
extends Area3D

## How many meters closer something counts when the runner faces it.
const AHEAD := 0.8

signal target_changed(target: InteractionTarget)
signal interaction_requested(target: InteractionTarget)

var current: InteractionTarget

func _physics_process(_delta: float) -> void:
	_refresh()

func request() -> bool:
	_refresh()
	if not is_instance_valid(current):
		return false
	current.interact(get_parent() as Node3D)
	interaction_requested.emit(current)
	return true

func _refresh() -> void:
	var nearest: InteractionTarget
	var best := INF
	var runner := get_parent() as RunnerMotor
	var heading := runner.travel_heading if runner != null else Vector3.ZERO
	for area in get_overlapping_areas():
		var target := area as InteractionTarget
		if target == null or not target.enabled:
			continue
		# What lies ahead counts as closer. A villager who comes by does not push
		# in front of a rift.
		var way := target.global_position - global_position
		var distance := way.length() - AHEAD * way.normalized().dot(heading) + target.passing
		if distance < best:
			best = distance
			nearest = target
	if nearest != current:
		current = nearest
		target_changed.emit(current)
