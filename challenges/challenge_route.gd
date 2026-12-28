class_name ChallengeRoute
extends Resource

enum Kind { SPEED, PRECISION, FREESTYLE }

@export var id := ""
@export var title := ""
@export var description := ""
@export var location := ""
@export var kind := Kind.SPEED
@export var start := Vector3.ZERO
@export var start_direction := Vector3.FORWARD
@export var checkpoints := PackedVector3Array()
@export var checkpoint_radius := 2.0
@export var vertical_tolerance := 1.65
@export var field_bounds := Rect2(-23.5, -31.5, 25.0, 32.6)
@export var duration := 55.0
@export var silver_time := 25.0
@export var gold_time := 15.0
@export var score_targets := Vector3i(165, 295, 440)

func medal(value: float) -> String:
	if kind == Kind.FREESTYLE:
		if value >= score_targets.z:
			return "gold"
		if value >= score_targets.y:
			return "silver"
		return "bronze" if value >= score_targets.x else ""
	if value <= gold_time:
		return "gold"
	if value <= silver_time:
		return "silver"
	return "bronze" if value <= duration else ""
