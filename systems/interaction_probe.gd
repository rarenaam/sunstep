class_name InteractionProbe
extends Area3D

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
	var best_distance := INF
	for area in get_overlapping_areas():
		var target := area as InteractionTarget
		if target == null or not target.enabled:
			continue
		var distance := global_position.distance_squared_to(target.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = target
	if nearest != current:
		current = nearest
		target_changed.emit(current)
