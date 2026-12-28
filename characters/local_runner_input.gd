class_name LocalRunnerInput
extends Node

var camera_yaw := 0.0
var camera_pitch := 0.0
var enabled := true

func sample() -> MoveCommand:
	var command := MoveCommand.new()
	if not enabled:
		return command

	var axes := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	command.direction = Vector3(axes.x, 0.0, axes.y).rotated(Vector3.UP, camera_yaw)
	command.flight = Basis.from_euler(Vector3(camera_pitch, camera_yaw, 0.0)) * Vector3(axes.x, 0.0, axes.y)
	command.holding_slide = Input.is_action_pressed("slide")
	command.jump = Input.is_action_just_pressed("jump")
	command.holding_jump = Input.is_action_pressed("jump")
	command.dash = Input.is_action_just_pressed("dash")
	command.sprint = Input.is_action_pressed("sprint")
	command.slide = Input.is_action_just_pressed("slide")
	command.toggle_crouch = Input.is_action_just_pressed("crouch")
	command.walk = Input.is_action_pressed("precision_walk")
	return command
