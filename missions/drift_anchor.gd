class_name DriftAnchor
extends Node3D
## The ring at the end of a mission. Once it burns, a rift leads out of it.

const HEIGHT := 2.25

var target: InteractionTarget
var lit := false
var _rift := SkyRift.new()
var _crystal := StandardMaterial3D.new()
var _light: Lamplight
var _sound := AudioStreamPlayer3D.new()
var _glow := 0.0

func build(masonry: DriftMasonry) -> void:
	masonry.ring(self)
	_crystal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_crystal.albedo_color = OldRoute.DULL
	var middle := Vector3(0.0, DriftMasonry.RING - 0.10, 0.0)
	for side in 4:
		var out := Vector3(cos(side * PI * 0.5), sin(side * PI * 0.5), 0.0)
		var stone := MeshInstance3D.new()
		stone.mesh = DriftMasonry.gem(Vector3(0.19, 0.50, 0.19))
		stone.material_override = _crystal
		stone.position = middle + out * (DriftMasonry.RING + (0.80 if side != 3 else -0.42))
		stone.rotation.z = side * PI * 0.5 - PI * 0.5
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stone)
	for side: float in [-1.0, 1.0]:
		var stone := MeshInstance3D.new()
		stone.mesh = DriftMasonry.gem(Vector3(0.17, 0.42, 0.17))
		stone.material_override = _crystal
		stone.position = Vector3(side * 3.35, 1.72, 0.9)
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(stone)
	_rift.position.y = 0.1
	add_child(_rift)
	_rift.set_width(0.0, 0.0)
	_rift.hide()
	_light = Lamplight.hang(self, Vector3(0.0, 2.3, 0.6), 2.6, 11.0, 0.0, Color("#5fb8ff"))
	_light.by_day = true
	_light.light_energy = 0.0
	_sound.stream = preload("res://assets/audio/anchor_echo.wav")
	_sound.bus = &"Effects"
	_sound.volume_db = 5.0
	_sound.unit_size = 14.0
	_sound.position.y = 2.0
	add_child(_sound)
	target = preload("res://scenes/interaction_target.tscn").instantiate() as InteractionTarget
	target.title = "Sleeping anchor"
	target.speaker = "The anchor"
	target.prompt = "Light the anchor"
	target.accent = MarkEmblem.LINE
	target.reach = 2.7
	target.position = Vector3(0.0, 1.0, 1.35)
	target.set_meta(&"anchor", true)
	add_child(target)

func light(at_once := false) -> void:
	target.prompt = "Go on"
	if lit:
		return
	lit = true
	_rift.show()
	_rift.set_width(1.0, 0.0 if at_once else 1.1)
	if not at_once:
		_rift.surge()
		ArcaneShow.play("anchor_lit", to_global(Vector3(0.0, DriftMasonry.RING, 0.15)), 1.75, global_basis.x)
		_sound.play()

func _process(delta: float) -> void:
	var beat := 0.12 + 0.10 * sin(Time.get_ticks_msec() * 0.0021)
	_glow = lerpf(_glow, 1.0 if lit else beat, 1.0 - exp(-2.4 * delta))
	_crystal.albedo_color = OldRoute.DULL.lerp(OldRoute.LIVING, _glow)
	_light.light_energy = _light.strength * maxf(0.0, _glow * 1.2 - 0.2)

## Where to stand to touch it.
func threshold() -> Vector3:
	return to_global(Vector3(0.0, 0.18, 2.1))
