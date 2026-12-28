class_name WillowTrials
extends RefCounted

static func build() -> Array[ChallengeRoute]:
	var speed := ChallengeRoute.new()
	speed.id = "speed"
	speed.title = "Stonebridge Speed Run"
	speed.location = "West of Stonebridge"
	speed.description = "Follow the blue gates across Stonebridge and up the East Meadow trail."
	speed.start = _ground(-1.7, 1.15)
	speed.start_direction = Vector3(0.81, 0.0, -0.59)
	speed.checkpoints = PackedVector3Array([
		_ground(4.0, -2.25), Vector3(8.15, 0.40, -3.4), Vector3(15.15, 1.89, -3.4),
		Vector3(22.7, 0.70, -3.4), _ground(30.4, -3.3), _ground(38.1, -7.0), _ground(47.0, -16.6)
	])
	speed.duration = 38.0
	speed.gold_time = 6.70
	speed.silver_time = 8.90
	speed.checkpoint_radius = 2.05

	var precision := ChallengeRoute.new()
	precision.id = "precision"
	precision.kind = ChallengeRoute.Kind.PRECISION
	precision.title = "Six Stone Steps"
	precision.location = "Dawn Isle, Trail School entrance"
	precision.description = "Land on the six marked stone platforms in order. A steady approach makes the last two gaps easier."
	precision.start = _school(-10.2, -1.65)
	precision.checkpoints = PackedVector3Array([
		_school(-10.20,-4.7,0.46), _school(-10.34,-8.1,0.83), _school(-10.07,-11.9,1.19),
		_school(-10.58,-16.0,1.60), _school(-10.21,-20.3,1.45), _school(-10.38,-24.2,1.02)
	])
	precision.checkpoint_radius = 0.98
	precision.vertical_tolerance = 0.23
	precision.duration = 60.0
	precision.silver_time = 13.00
	precision.gold_time = 8.00

	var freestyle := ChallengeRoute.new()
	freestyle.id = "freestyle"
	freestyle.kind = ChallengeRoute.Kind.FREESTYLE
	freestyle.title = "Trail School Freestyle"
	freestyle.location = "Dawn Isle, beside the slide lane"
	freestyle.description = "Chain varied moves inside Trail School. Try a sprint jump onto the steps, then slide or vault."
	freestyle.start = _school(-3.85, -6.75)
	freestyle.field_bounds.position += Vector2(ValleyGround.DAWN_ORIGIN.x, ValleyGround.DAWN_ORIGIN.z)
	freestyle.duration = 46.0
	return [speed, precision, freestyle]

static func _ground(x: float, z: float, offset := 0.0) -> Vector3:
	return Vector3(x, ValleyGround.height(x, z) + offset, z)

static func _school(x: float, z: float, offset := 0.0) -> Vector3:
	return ExpansionLayout.school(Vector2(x, z), offset)
