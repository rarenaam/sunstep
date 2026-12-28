class_name RunnerStance
extends Node

enum Kind { STAND, CROUCH, SLIDE }

var kind := Kind.STAND
var requested_crouch := false
var _capsule: CapsuleShape3D
var _collider: CollisionShape3D
var _clearance := CapsuleShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _body: CharacterBody3D
var _tuning: MovementTuning

func configure(body: CharacterBody3D, collider: CollisionShape3D, tuning: MovementTuning) -> void:
	_body = body
	_collider = collider
	_tuning = tuning
	_capsule = CapsuleShape3D.new()
	_capsule.radius = tuning.radius
	_collider.shape = _capsule
	_query.shape = _clearance
	_query.collision_mask = body.collision_mask
	_query.exclude = [body.get_rid()]
	apply(Kind.STAND)

func height_for(stance: Kind) -> float:
	match stance:
		Kind.CROUCH:
			return maxf(_tuning.crouch_height, _tuning.radius * 2.0)
		Kind.SLIDE:
			return maxf(_tuning.slide_height, _tuning.radius * 2.0)
	return maxf(_tuning.standing_height, _tuning.radius * 2.0)

func current_height() -> float:
	return _capsule.height

func can_fit(stance: Kind) -> bool:
	var target := height_for(stance)
	if target <= _capsule.height + 0.001:
		return true

	# Expanding a capsule adds a vertical sweep to its top hemisphere.
	# Insetting this query slightly avoids detecting the current floor contact.
	var radius := maxf(0.01, _capsule.radius - 0.015)
	_clearance.radius = radius
	_clearance.height = target - _capsule.height + radius * 2.0
	var center_y := (target + _capsule.height) * 0.5 - _capsule.radius + 0.015
	_query.transform = Transform3D(Basis.IDENTITY, _body.global_position + Vector3.UP * center_y)
	return _body.get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()

func apply(stance: Kind) -> void:
	kind = stance
	var height := height_for(stance)
	_capsule.height = height
	_collider.position.y = height * 0.5

func settle() -> void:
	if not requested_crouch and can_fit(Kind.STAND):
		if kind != Kind.STAND:
			apply(Kind.STAND)
	elif kind != Kind.CROUCH and can_fit(Kind.CROUCH):
		apply(Kind.CROUCH)
