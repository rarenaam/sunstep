class_name Fireball
extends MagicBolt
## The first ability: a burning ball with a trail, and what is left of it when
## it bursts.

const FLAMES := preload("res://shaders/beyond/fireball.gdshader")
const HIT_SOUND := preload("res://assets/audio/fire_hit.wav")
const BLAST_SOUND := preload("res://assets/audio/fire_blast.wav")
const FLY_SOUND := preload("res://assets/audio/fire_fly.wav")
const FIRE := Color("#ff8a3c")
const BURST_SECONDS := 0.62
const TRAIL := 2.6
const LIGHT := Color("#4fb8ff")
## The part of its card that the ring of a burst reaches.
const RING := 0.89
## How large the effects of the library are, compared to the ball that hits.
const FLIGHT_SIZE := 2.35
const WIDE_SIZE := 2.35
## The outer flames of its ring of fire, in meters.
const RING_REACH := 2.05

static var _cards := {}
static var _ember: Mesh
static var _ramps := {}

var _ball: MeshInstance3D
var _trail: MeshInstance3D
var _burst: MeshInstance3D
var _wave: MeshInstance3D
var _embers := CPUParticles3D.new()
var _scraps := CPUParticles3D.new()
var _lamp: Lamplight
var _rush := AudioStreamPlayer3D.new()
var _bang := AudioStreamPlayer3D.new()
var _age := 0.0
var _burning := -1.0
## The flying fire of the Arcane library, while it flies.
var _flight: Node3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ball = _card(0.0, Rect2(-1.0, -1.0, 2.0, 2.0))
	_trail = _card(0.25, Rect2(-1.0, 0.0, 2.0, TRAIL))
	_burst = _card(0.5, Rect2(-1.0, -1.0, 2.0, 2.0))
	# A ring that runs over the ground, for a blast that hits all around.
	_wave = _card(1.0, Rect2(-1.0, -1.0, 2.0, 2.0))
	_glowing_dust(_embers, 12, 0.45, false)
	_embers.gravity = Vector3(0.0, 1.2, 0.0)
	_embers.initial_velocity_max = 1.6
	_glowing_dust(_scraps, 14, 0.55, true)
	_scraps.gravity = Vector3(0.0, -7.0, 0.0)
	_scraps.initial_velocity_min = 2.0
	_scraps.initial_velocity_max = 5.0
	_scraps.damping_min = 1.0
	_scraps.damping_max = 4.0
	_lamp = Lamplight.hang(self, Vector3.ZERO, 1.7, 6.5, 0.0, FIRE)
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
	var size := ability.size * (1.35 if astral else 1.0)
	_lamp.light_color = LIGHT if astral else FIRE
	for card: MeshInstance3D in [_ball, _trail, _burst, _wave]:
		(card.material_override as ShaderMaterial).set_shader_parameter("astral", 1.0 if astral else 0.0)
	for dust: CPUParticles3D in [_embers, _scraps]:
		dust.color_ramp = _cooling(astral)
	for card: MeshInstance3D in [_ball, _trail]:
		var finish := card.material_override as ShaderMaterial
		finish.set_shader_parameter("seed", randf() * 30.0)
		finish.set_shader_parameter("way", heading)
		card.show()
	ArcaneShow.give_back(_flight)
	_flight = ArcaneShow.borrow("fire_flight_wide" if astral else "fire_flight", self, _colors())
	_steer()
	if _flight != null:
		_ball.hide()
		_trail.hide()
	_ball.scale = Vector3.ONE * size * 2.1
	_trail.scale = Vector3.ONE * size * 1.9
	_burst.hide()
	_wave.hide()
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
	ArcaneShow.give_back(_flight)
	_flight = null
	_embers.emitting = false
	_rush.stop()
	var finish := _burst.material_override as ShaderMaterial
	finish.set_shader_parameter("seed", randf() * 30.0)
	finish.set_shader_parameter("hoop", 1.0 if ArcaneShow.stage == null else 0.0)
	_burst.scale = Vector3.ONE * ((maxf(1.05, area * 0.45 / RING) if astral else 0.9) if struck else 0.7)
	# The great ring of fire belongs to the Astral Form.
	_wave.visible = struck and astral and area > 0.0 and not _spread()
	_wave.scale = Vector3.ONE * area / RING
	_burst.show()
	if struck:
		ArcaneShow.play("fire_hit", global_position, 0.55 + area * (0.18 if astral else 0.06), -heading, _colors())
		_scraps.direction = -heading
		_scraps.initial_velocity_max = 5.0 + (area if astral else 0.0)
		_scraps.restart()
		_scraps.emitting = true
		_bang.stream = BLAST_SOUND if astral else HIT_SOUND
		_bang.pitch_scale = randf_range(0.9, 1.12) * (0.86 if astral else 1.0)
		_bang.play()

func _process(delta: float) -> void:
	_age += delta
	if _burning < 0.0:
		var grown := smoothstep(0.0, 0.09, _age)
		_steer()
		ArcaneShow.shine(_flight, grown)
		(_ball.material_override as ShaderMaterial).set_shader_parameter("power", grown)
		(_trail.material_override as ShaderMaterial).set_shader_parameter("power", smoothstep(0.02, 0.16, _age))
		_lamp.light_energy = _lamp.strength * grown * randf_range(0.85, 1.1)
		return
	_burning += delta
	var part := _burning / BURST_SECONDS
	for card: MeshInstance3D in [_burst, _wave]:
		(card.material_override as ShaderMaterial).set_shader_parameter("age", minf(part, 1.0))
	_lamp.light_energy = _lamp.strength * 1.7 * pow(maxf(0.0, 1.0 - part), 2.0)
	if part >= 1.0:
		_burst.hide()
		_wave.hide()
		_lamp.hide()
	if _burning > 1.4:
		_rest()

## The flying fire looks where the ball goes, also when that changes.
func _steer() -> void:
	if _flight != null:
		_flight.basis = ArcaneShow.basis_along(heading).scaled(Vector3.ONE * ability.size * (WIDE_SIZE if astral else FLIGHT_SIZE * 0.85) * (1.2 if astral else 1.0))

func _colors() -> String:
	return "astral" if astral else ""

## A ring of flames over the ground, as far as the blast reaches. Returns false
## when there is no ground close enough.
func _spread() -> bool:
	var spot := ArcaneShow.ground(global_position, 1.7)
	if spot.is_empty():
		return false
	ArcaneShow.play("fire_ring", spot[0] + spot[1] * 0.04, area / RING_REACH, heading, _colors(), spot[1])
	return true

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
	dust.color_ramp = _cooling(false)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	dust.scale_amount_curve = shrink
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)

## Sparks go from yellow to red, or from white to violet.
static func _cooling(blue: bool) -> Gradient:
	if not _ramps.has(blue):
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.2, 2.2, 2.8) if blue else Color(2.4, 1.5, 0.6))
		ramp.set_color(1, Color(0.22, 0.08, 0.9) if blue else Color(0.7, 0.08, 0.02))
		_ramps[blue] = ramp
	return _ramps[blue]
