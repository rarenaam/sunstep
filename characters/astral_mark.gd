class_name AstralMark
extends MeshInstance3D
## The blue light in a runner's neck. It grows with its runner and lights up
## with every move that takes Astral Essence.

const LIGHT := preload("res://shaders/astral_mark.gdshader")
const BONE := "Head"
const SPOT := Vector3(0.0, 1.457, 0.104)
const SMALLEST := 0.034
const LARGEST := 0.054
const WAVE_SECONDS := 0.6

var phase := 1
## Essence gathered so far, from 0 to 1.
var essence := 0.0
## True while a move keeps drawing Essence, such as a wall run.
var drawing := false
## How strongly something nearby answers the mark: Tharser, an old anchor.
var resonance := 0.0

static var _patches := {}

var _finish := ShaderMaterial.new()
var _light := 0.0
var _flare := 0.0
var _hold := 0.0
var _waves := Vector2.ONE
var _waves_left := 0
var _time := 0.0

## Puts a mark on the character that this animator moves.
static func wear(visual: RunnerAnimator) -> AstralMark:
	var mark := AstralMark.new()
	mark.name = "AstralMark"
	visual.add_child(mark)
	for node in visual.model.find_children("*", "MeshInstance3D", true, false):
		var body := node as MeshInstance3D
		if body.skin != null:
			# Bound to the same bones as the body, so it moves exactly along.
			mark.mesh = _patch(body.skin)
			mark.skin = body.skin
			mark.skeleton = mark.get_path_to(visual.skeleton)
	return mark

func _init() -> void:
	_finish.shader = LIGHT
	material_override = _finish
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1.2, -0.4, -1.2), Vector3(2.4, 2.8, 2.4))
	AstralPath.paint(_finish, phase)

## Shows how far the runner has come. A new phase does not go unnoticed.
func grow(new_phase: int, new_essence: float, announce := true) -> void:
	new_phase = clampi(new_phase, 1, AstralPath.PHASES.size())
	if new_phase != phase:
		AstralPath.paint(_finish, new_phase)
		if announce and new_phase > phase:
			awaken()
	elif announce and new_essence > essence + 0.02:
		flare(0.6)
	phase = new_phase
	essence = clampf(new_essence, 0.0, 1.0)

func flare(strength := 1.0) -> void:
	_flare = maxf(_flare, strength)
	if strength > 0.5:
		_send_wave()

func awaken() -> void:
	_flare = 1.6
	_hold = 1.8
	_waves_left = 5
	_send_wave()

func brightness() -> float:
	return _light

func _send_wave() -> void:
	if _waves.x <= _waves.y:
		_waves.y = 0.0
	else:
		_waves.x = 0.0

func _process(delta: float) -> void:
	_time += delta
	_hold = maxf(0.0, _hold - delta)
	if _hold <= 0.0:
		_flare *= exp(-3.6 * delta)
	var wanted := maxf(_flare, 0.62 + 0.1 * sin(_time * 17.0) if drawing else 0.0)
	_light = lerpf(_light, wanted, 1.0 - exp(-(30.0 if wanted > _light else 8.0) * delta))
	_waves = (_waves + Vector2.ONE * delta / WAVE_SECONDS).min(Vector2.ONE)
	if _waves_left > 0 and maxf(minf(_waves.x, _waves.y), 0.0) >= 0.5:
		_waves_left -= 1
		_send_wave()
	# Two quick beats and a rest, like a heart.
	var pulse := fposmod(_time * 0.62, 1.0)
	var beat := resonance * (exp(-pow((pulse - 0.12) * 14.0, 2.0)) + 0.7 * exp(-pow((pulse - 0.34) * 12.0, 2.0)))
	var size := lerpf(SMALLEST, LARGEST, essence) * (1.0 + 0.06 * (phase - 1)) * (1.0 + 0.45 * _light + 0.15 * beat)
	_finish.set_shader_parameter("size", size)
	_finish.set_shader_parameter("glow", 0.55 + 0.25 * essence)
	_finish.set_shader_parameter("bloom", _light + 0.4 * beat)
	_finish.set_shader_parameter("waves", _waves)

static func _patch(skin: Skin) -> ArrayMesh:
	if _patches.has(skin):
		return _patches[skin]
	var bone := 0
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == BONE:
			bone = i
	var outward := Vector3(0.0, 0.12, 1.0).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([SPOT, SPOT, SPOT, SPOT])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([outward, outward, outward, outward])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array([bone, 0, 0, 0, bone, 0, 0, 0, bone, 0, 0, 0, bone, 0, 0, 0])
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 2, 1, 3])
	var patch := ArrayMesh.new()
	patch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_patches[skin] = patch
	return patch
