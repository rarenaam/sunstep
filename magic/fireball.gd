class_name Fireball
extends MagicBolt
## The first ability: a burning ball with a trail, and what is left of it when
## it bursts.

const FLAMES := preload("res://shaders/beyond/fireball.gdshader")
const HIT_SOUND := preload("res://assets/audio/fire_hit.wav")
const FLY_SOUND := preload("res://assets/audio/fire_fly.wav")
const FIRE := Color("#ff8a3c")
const BURST_SECONDS := 0.62
const TRAIL := 2.6

static var _cards := {}
static var _ember: Mesh

var _ball: MeshInstance3D
var _trail: MeshInstance3D
var _burst: MeshInstance3D
var _embers := CPUParticles3D.new()
var _scraps := CPUParticles3D.new()
var _lamp: Lamplight
var _rush := AudioStreamPlayer3D.new()
var _bang := AudioStreamPlayer3D.new()
var _age := 0.0
var _burning := -1.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ball = _card(0.0, Rect2(-1.0, -1.0, 2.0, 2.0))
	_trail = _card(0.25, Rect2(-1.0, 0.0, 2.0, TRAIL))
	_burst = _card(0.5, Rect2(-1.0, -1.0, 2.0, 2.0))
	_glowing_dust(_embers, 26, 0.55, false)
	_embers.gravity = Vector3(0.0, 1.2, 0.0)
	_embers.initial_velocity_max = 1.6
	_glowing_dust(_scraps, 34, 0.7, true)
	_scraps.gravity = Vector3(0.0, -7.0, 0.0)
	_scraps.initial_velocity_min = 2.0
	_scraps.initial_velocity_max = 7.5
	_scraps.damping_min = 1.0
	_scraps.damping_max = 4.0
	_lamp = Lamplight.hang(self, Vector3.ZERO, 2.6, 8.0, 0.0, FIRE)
	_lamp.by_day = true
	for voice: AudioStreamPlayer3D in [_rush, _bang]:
		voice.bus = &"Effects"
		voice.max_distance = 70.0
		add_child(voice)
	_rush.stream = WorldAmbience.loop(FLY_SOUND)
	_rush.unit_size = 4.0
	_rush.volume_db = -8.0
	_bang.stream = HIT_SOUND
	_bang.unit_size = 9.0
	_rest()

func _begin() -> void:
	_age = 0.0
	_burning = -1.0
	set_process(true)
	var size := ability.size
	for card: MeshInstance3D in [_ball, _trail]:
		var finish := card.material_override as ShaderMaterial
		finish.set_shader_parameter("seed", randf() * 30.0)
		finish.set_shader_parameter("way", heading)
		card.show()
	_ball.scale = Vector3.ONE * size * 2.1
	_trail.scale = Vector3.ONE * size * 1.9
	_burst.hide()
	_embers.direction = -heading
	_embers.restart()
	_embers.emitting = true
	_lamp.show()
	_rush.pitch_scale = randf_range(0.92, 1.1)
	_rush.play()

func _end(struck: bool) -> void:
	_burning = 0.0
	_ball.hide()
	_trail.hide()
	_embers.emitting = false
	_rush.stop()
	var finish := _burst.material_override as ShaderMaterial
	finish.set_shader_parameter("seed", randf() * 30.0)
	_burst.scale = Vector3.ONE * (1.75 if struck else 0.7)
	_burst.show()
	if struck:
		_scraps.direction = -heading
		_scraps.restart()
		_scraps.emitting = true
		_bang.pitch_scale = randf_range(0.9, 1.12)
		_bang.play()

func _process(delta: float) -> void:
	_age += delta
	if _burning < 0.0:
		var grown := smoothstep(0.0, 0.09, _age)
		(_ball.material_override as ShaderMaterial).set_shader_parameter("power", grown)
		(_trail.material_override as ShaderMaterial).set_shader_parameter("power", smoothstep(0.02, 0.16, _age))
		_lamp.light_energy = _lamp.strength * grown * randf_range(0.85, 1.1)
		return
	_burning += delta
	var part := _burning / BURST_SECONDS
	(_burst.material_override as ShaderMaterial).set_shader_parameter("age", minf(part, 1.0))
	_lamp.light_energy = _lamp.strength * 2.4 * pow(maxf(0.0, 1.0 - part), 2.0)
	if part >= 1.0:
		_burst.hide()
		_lamp.hide()
	if _burning > 1.4:
		_rest()

func _rest() -> void:
	hide()
	set_process(false)
	_embers.emitting = false
	_scraps.emitting = false

## Whether the last sparks are out, so the ball can be thrown again.
func idle() -> bool:
	return not flying and not visible

func _card(part: float, area: Rect2) -> MeshInstance3D:
	if not _cards.has(part):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_color(Color(part, 0.0, 0.0))
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			surface.set_uv(corner)
			surface.add_vertex(Vector3(area.position.x + area.size.x * corner.x, area.position.y + area.size.y * corner.y, 0.0))
		_cards[part] = surface.commit()
	var card := MeshInstance3D.new()
	card.mesh = _cards[part]
	var finish := ShaderMaterial.new()
	finish.shader = FLAMES
	card.material_override = finish
	card.extra_cull_margin = TRAIL
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(card)
	return card

func _glowing_dust(dust: CPUParticles3D, amount: int, seconds: float, once: bool) -> void:
	if _ember == null:
		var chip := SphereMesh.new()
		chip.radial_segments = 4
		chip.rings = 1
		chip.radius = 0.035
		chip.height = 0.09
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.vertex_color_use_as_albedo = true
		chip.material = glow
		_ember = chip
	dust.mesh = _ember
	dust.amount = amount
	dust.lifetime = seconds
	dust.one_shot = once
	dust.explosiveness = 0.95 if once else 0.0
	dust.local_coords = false
	dust.emitting = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.12
	dust.spread = 80.0 if once else 28.0
	dust.particle_flag_align_y = true
	var cooling := Gradient.new()
	cooling.set_color(0, Color(2.4, 1.5, 0.6))
	cooling.set_color(1, Color(0.7, 0.08, 0.02))
	dust.color_ramp = cooling
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	dust.scale_amount_curve = shrink
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
