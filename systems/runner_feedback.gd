class_name RunnerFeedback
extends Node3D

@onready var runner := get_parent() as SunskipRunner

const SOUNDS := {
	"grass": preload("res://assets/audio/step_grass.wav"),
	"trail": preload("res://assets/audio/step_trail.wav"),
	"stone": preload("res://assets/audio/step_stone.wav"),
	"jump": preload("res://assets/audio/jump.wav"),
	"land": preload("res://assets/audio/land.wav"),
	"slide": preload("res://assets/audio/slide.wav"),
	"dash": preload("res://assets/audio/dash.wav"),
	"air_pop": preload("res://assets/audio/air_pop.wav"),
	"hop": preload("res://assets/audio/hop.wav"),
	"vault": preload("res://assets/audio/vault.wav")
}

var _steps := AudioStreamPlayer3D.new()
var _action := AudioStreamPlayer3D.new()
var _slide := AudioStreamPlayer3D.new()
var _puff := CPUParticles3D.new()
var _trail := CPUParticles3D.new()
var _streak := CPUParticles3D.new()
var _air_burst := CPUParticles3D.new()
var _clock := 0.0
var _heard_step := 0
var _seed := RandomNumberGenerator.new()

func _ready() -> void:
	_seed.seed = 187500
	for player in [_steps, _action, _slide]:
		player.bus = &"Effects"
		player.position.y = 0.20
		player.unit_size = 3.0
		player.max_distance = 15.0
		add_child(player)
	_prepare_particles(_puff, 11, 0.34)
	_prepare_particles(_trail, 15, 0.42)
	_trail.one_shot = false
	_trail.initial_velocity_min = 0.65
	_trail.initial_velocity_max = 1.80
	_prepare_particles(_streak, 8, 0.30)
	_streak.position.y = 0.76
	_streak.scale_amount_min = 0.24
	_streak.scale_amount_max = 0.50
	_streak.one_shot = false
	_streak.spread = 27.0
	_streak.gravity = Vector3.ZERO
	_streak.initial_velocity_min = 1.1
	_streak.initial_velocity_max = 3.8
	_streak.color = Color(1.0, 1.0, 1.0, 0.45)
	_prepare_particles(_air_burst, 6, 0.26)
	_air_burst.color = Color(1.0, 1.0, 1.0, 0.55)
	_air_burst.explosiveness = 0.95
	_air_burst.position.y = 0.23
	_air_burst.spread = 83.0
	_air_burst.gravity = Vector3(0,-1.7,0)
	_air_burst.scale_amount_max = 0.35
	runner.jumped.connect(_on_jump)
	runner.landed.connect(_on_land)
	runner.hopped.connect(_on_hop)
	runner.slide_started.connect(_on_slide)
	runner.traversal_started.connect(_on_traversal)

func _physics_process(delta: float) -> void:
	var grounded := runner.is_on_floor()
	var speed := runner.ground_speed
	_trail.direction = (runner.visual.basis * Vector3.BACK + Vector3.UP * 0.38).normalized()
	_trail.emitting = grounded and runner.submerged <= 0.0 and runner.mode == RunnerMotor.Mode.SLIDE
	_streak.direction = -runner.dash_direction()
	_streak.emitting = runner.mode == RunnerMotor.Mode.DASH
	if not grounded or speed < 0.55 or runner.mode == RunnerMotor.Mode.SLIDE:
		_clock = 0.10
		_heard_step = runner.visual.footfalls
		return

	# Sound each step when the animated foot reaches the ground.
	_clock = maxf(0.0, _clock - delta)
	if _heard_step == runner.visual.footfalls:
		return
	_heard_step = runner.visual.footfalls
	if _clock > 0.0:
		return
	var quiet := runner.mode in [RunnerMotor.Mode.CROUCH, RunnerMotor.Mode.LOW_CLEARANCE]
	_clock = 0.10
	if runner.submerged > 0.0:
		# WaterWake has the sound of wet steps.
		return
	var surface := _surface()
	var volume := -16.0 if quiet else lerpf(-11.0, -4.5, clampf(speed / 10.0, 0.0, 1.0))
	_play(_steps, surface, volume, 0.93 if quiet else 1.03)
	if (surface == "trail" or runner.sprinting) and not quiet:
		_dust(0.34)

func _surface() -> String:
	return ArcaneMoves.surface_at(runner.global_position)

func _on_jump() -> void:
	_play(_action, "jump", -6.8, 1.0)
	ArcaneMoves.jump(runner.global_position)

## Every hop in a row sounds a little higher, up to a point.
func _on_hop(chain: int) -> void:
	_play(_slide, "hop", -8.5, 1.0 + 0.045 * mini(chain, 7))
	_dust(0.30)

func _on_land(impact: float) -> void:
	if runner.submerged > 0.3:
		return
	_play(_action, "land", lerpf(-11.0, -4.0, clampf(impact / 11.0, 0.0, 1.0)), 1.0)
	_dust(clampf(impact * 0.10, 0.36, 1.0))
	ArcaneMoves.landing(runner.global_position, impact)

func _on_slide() -> void:
	_play(_slide, "slide", -5.0, 0.98)
	match _surface():
		"grass":
			_trail.color = Color("#afc582")
		"stone":
			_trail.color = Color("#dedbd0")
		_:
			_trail.color = Color("#eed1a3")

func _on_traversal(id: String) -> void:
	match id:
		"dash":
			_play(_action, "dash", -5.2, 1.0)
			ArcaneMoves.dash(runner.global_position, runner.dash_direction())
		"double_jump", "wall_jump":
			_play(_action, "air_pop", -6.5, 1.13 if id == "double_jump" else 0.87)
			_air_burst.restart()
			_air_burst.emitting = true
			ArcaneMoves.air_jump(runner.global_position)
		"vault", "mantle":
			_play(_action, "vault", -7.5, 1.08 if id == "vault" else 0.90)

func _play(player: AudioStreamPlayer3D, sound: String, volume: float, pitch: float) -> void:
	player.stream = SOUNDS[sound]
	player.pitch_scale = pitch * _seed.randf_range(0.92, 1.09)
	player.volume_db = volume
	player.play()

func _dust(strength: float) -> void:
	if runner.submerged > 0.0:
		return
	_puff.scale_amount_min = 0.16 * strength
	_puff.scale_amount_max = 0.59 * strength
	_puff.restart()
	_puff.emitting = true

func _prepare_particles(particles: CPUParticles3D, amount: int, duration: float) -> void:
	var dust_ramp := Gradient.new()
	dust_ramp.offsets = PackedFloat32Array([0.0, 0.40, 1.0])
	dust_ramp.colors = PackedColorArray([Color(1.0,0.93,0.69,0.62),Color(1.0,0.87,0.61,0.38),Color(1,0.83,0.57,0)])
	var quad := QuadMesh.new()
	quad.size = Vector2(0.56,0.56)
	quad.material = Surfaces.finish(preload("res://shaders/dust.gdshader"))
	particles.mesh = quad
	particles.position.y = 0.09
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = duration
	particles.one_shot = true
	particles.explosiveness = 0.89 if particles == _puff else 0.0
	particles.local_coords = false
	particles.color_ramp = dust_ramp
	particles.spread = 47.0
	particles.gravity = Vector3(0, -0.75, 0)
	particles.direction = Vector3(0, 0.52, 0)
	particles.initial_velocity_min = 0.43
	particles.initial_velocity_max = 1.85
	particles.scale_amount_min = 0.25
	particles.scale_amount_max = 0.56
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
