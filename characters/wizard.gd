class_name BeyondWizard
extends Node3D
## The wizard in the middle of the circle. He floats above the stones with his
## eyes closed, wakes up when somebody speaks to him and goes back to his rest.
## The model is made by tools/wizard_game.py.

const MODEL := preload("res://assets/characters/wizard.glb")
const FINISH := preload("res://shaders/beyond/wizard.gdshader")
const TARGET := preload("res://scenes/interaction_target.tscn")
const SIZE := 1.55
## How high he floats, asleep and awake.
const FLOAT := Vector2(0.52, 0.66)
const LIDS_OPEN := -1.35

enum Mood { MEDITATING, TALKING, CASTING }

var mood := Mood.MEDITATING
var watcher: Node3D
var target: InteractionTarget
var _body := Node3D.new()
var _head: Node3D
var _lids: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
var _staff: Node3D
var _finish: ShaderMaterial
var _clock := 0.0
## From 0, asleep, to 1, awake.
var _awake := 0.0
var _speech := 0.0
var _raise := 0.0
var _look := Vector2.ZERO
var _staff_rest := Vector3.ZERO
var _head_rest := Vector3.ZERO

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	_body.scale = Vector3.ONE * SIZE
	var model := MODEL.instantiate()
	_body.add_child(model)
	_finish = Surfaces.finish(FINISH)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.material_override = _finish
		part.layers = 1 | BeyondWater.MIRROR_LAYER
		part.extra_cull_margin = 0.2
	_head = model.find_child("Head")
	_lids = model.find_child("Lids")
	_arm_left = model.find_child("ArmL")
	_arm_right = model.find_child("ArmR")
	_staff = model.find_child("Staff")
	_staff_rest = _staff.position
	_head_rest = _head.position
	target = TARGET.instantiate() as InteractionTarget
	target.title = "The Wizard"
	target.speaker = "The Wizard"
	target.prompt = "Speak"
	target.accent = Color("#a779f0")
	target.reach = 4.6
	target.position = Vector3(0.0, 1.2, 0.0)
	add_child(target)
	var shape := CylinderShape3D.new()
	shape.radius = 0.95
	shape.height = 2.2
	WorldKit.collider(self, shape, Vector3.UP * 1.1)

func talk() -> void:
	mood = Mood.TALKING

func cast() -> void:
	mood = Mood.CASTING

func rest() -> void:
	mood = Mood.MEDITATING

## Where his eyes are, for the camera.
func face() -> Vector3:
	return _head.global_position + Vector3.UP * 0.18 * SIZE

func awake() -> float:
	return _awake

func _process(delta: float) -> void:
	_clock += delta
	var wanted := 0.0 if mood == Mood.MEDITATING else 1.0
	_awake = move_toward(_awake, wanted, delta * (0.55 if wanted > 0.0 else 0.35))
	_speech = move_toward(_speech, 1.0 if mood == Mood.TALKING else 0.0, delta * 0.8)
	_raise = move_toward(_raise, 1.0 if mood == Mood.CASTING else 0.0, delta * 0.6)
	var awake := smoothstep(0.0, 1.0, _awake)
	var talk := smoothstep(0.0, 1.0, _speech)
	var raise := smoothstep(0.0, 1.0, _raise)
	var breath := sin(_clock * 1.15)
	_body.position.y = lerpf(FLOAT.x, FLOAT.y, awake) + 0.45 * raise + sin(_clock * 0.72) * 0.05
	_body.rotation = Vector3(0.0, 0.0, sin(_clock * 0.41) * 0.012)
	_body.scale = Vector3(1.0 + breath * 0.004, 1.0 + breath * 0.007, 1.0 + breath * 0.008) * SIZE
	# He bows his head while he rests and follows the visitor once awake.
	var look := Vector2.ZERO
	if watcher != null:
		var way := to_local(watcher.global_position + Vector3.UP * 1.5) - _body.position - _head.position * SIZE
		look = Vector2(clampf(atan2(way.x, way.z), -0.95, 0.95), clampf(-atan2(way.y, Vector2(way.x, way.z).length()), -0.35, 0.45))
	_look = _look.lerp(look * awake, 1.0 - exp(-delta * 3.0))
	_head.position = _head_rest + Vector3(0.0, breath * 0.003, 0.0)
	_head.rotation = Vector3(lerpf(0.24, 0.0, awake) + _look.y - raise * 0.25 + breath * 0.010 + talk * sin(_clock * 2.3) * 0.022,
		_look.x, talk * sin(_clock * 1.7) * 0.02)
	# A blink now and then.
	var blink := smoothstep(0.045, 0.0, absf(fposmod(_clock, 4.3) - 0.1)) * awake
	_lids.rotation.x = LIDS_OPEN * smoothstep(0.25, 0.9, _awake) * (1.0 - blink)
	# The right hand explains, both rise for the ritual.
	var gesture := talk * (0.5 + 0.5 * sin(_clock * 1.3)) * 0.22 + talk * 0.30
	_arm_right.rotation = Vector3(-gesture - raise * 0.95, -talk * 0.12 + breath * 0.006, -raise * 0.35)
	_arm_left.rotation = Vector3(-talk * 0.05 - raise * 0.95 + breath * 0.008, -breath * 0.006, raise * 0.35)
	_staff.position = _staff_rest + Vector3(0.0, sin(_clock * 0.9 + 1.0) * 0.05 + raise * 0.25, 0.0)
	_staff.rotation = Vector3(sin(_clock * 0.5) * 0.03, _clock * 0.22, sin(_clock * 0.63) * 0.035)
	_finish.set_shader_parameter("power", 0.45 + 0.55 * awake + 0.9 * raise)
