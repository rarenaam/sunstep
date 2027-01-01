class_name PictureQuality
extends Node
## How much work the picture is. On Automatic it steps down by itself when the
## game does not run smoothly, and remembers what fits this computer. With a lot
## of room to spare it tries one step up, once per session.

signal changed(level: int)
## The picture is drawn like this from now on, whoever decided it.
signal shown(level: int)

enum { LOW, MEDIUM, HIGH }

const NAMES := ["Low", "Medium", "High"]
const AUTOMATIC := -1
## Smooth enough. Below this for a while means one step down.
const WANTED_FPS := 55.0
const PATIENCE := 4.0
## Far above what is needed.
const ROOMY_FPS := 110.0
const ROOMY_FOR := 12.0
const LEVELS := [
	{"scale": 0.80, "smooth_edges": Viewport.MSAA_DISABLED, "corners": false, "glow": true, "shadow": 42.0, "splits": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "shadow_map": 2048, "grass": 0.45, "shafts": 0, "mirror": 0.0, "drops": 0.4, "mist": false, "sprigs": Vector2(14.0, 24.0), "lamps": false, "clear_water": false, "water_mirror": 0},
	{"scale": 1.0, "smooth_edges": Viewport.MSAA_2X, "corners": false, "glow": true, "shadow": 58.0, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "shadow_map": 4096, "grass": 0.72, "shafts": 12, "mirror": 0.4, "drops": 0.7, "mist": true, "sprigs": Vector2(24.0, 38.0), "lamps": true, "clear_water": true, "water_mirror": 0},
	{"scale": 1.0, "smooth_edges": Viewport.MSAA_4X, "corners": true, "glow": true, "shadow": 72.0, "splits": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"shadow_filter": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "shadow_map": 4096, "grass": 1.0, "shafts": 24, "mirror": 0.6, "drops": 1.0, "mist": true, "sprigs": Vector2(34.0, 52.0), "lamps": true, "clear_water": true, "water_mirror": 10}
]

var level := HIGH
var automatic := true
## What Automatic settled on so far.
var fitting := HIGH
var _valley: WillowRun
var _slow_for := 0.0
var _roomy_for := 0.0
var _moved := false
var _settling := 6.0
var _shown := false

func setup(valley: WillowRun) -> void:
	_valley = valley

## The choice from the settings: a level, or AUTOMATIC with the level it had
## found before.
func choose(choice: int, found: int) -> void:
	automatic = choice == AUTOMATIC
	fitting = clampi(found, LOW, HIGH)
	_show(fitting if automatic else clampi(choice, LOW, HIGH))

func _show(next: int) -> void:
	if next == level and _shown:
		return
	level = next
	_shown = true
	_slow_for = 0.0
	_roomy_for = 0.0
	_settling = 3.0
	var traits: Dictionary = LEVELS[level]
	var view := get_viewport()
	view.scaling_3d_scale = traits.scale
	view.msaa_3d = traits.smooth_edges
	var air := (_valley.get_node("WorldEnvironment") as WorldEnvironment).environment
	air.ssao_enabled = traits.corners
	air.glow_enabled = traits.glow
	var sun := _valley.get_node("Sun") as DirectionalLight3D
	sun.directional_shadow_max_distance = traits.shadow
	sun.directional_shadow_mode = traits.splits
	RenderingServer.directional_soft_shadow_filter_set_quality(traits.shadow_filter)
	RenderingServer.directional_shadow_atlas_set_size(traits.shadow_map, true)
	RenderingServer.global_shader_parameter_set(&"sprig_range", traits.sprigs)
	_valley.meadow.set_reach(traits.grass)
	_valley.shafts.set_steps(traits.shafts)
	_valley.clouds.show_mist(traits.mist)
	_valley.clouds.set_detail(level)
	_valley.beyond.set_detail(traits.mirror, traits.drops)
	_valley.center.set_detail(level)
	_valley.brook.set_detail(traits.clear_water, traits.water_mirror)
	get_tree().call_group(Lamplight.GROUP, &"shine", traits.lamps)
	shown.emit(level)

func _process(delta: float) -> void:
	if not automatic or not DisplayServer.window_is_focused():
		_slow_for = 0.0
		return
	# Loading and a change of settings take a moment to settle.
	if _settling > 0.0:
		_settling -= minf(delta, 0.1)
		return
	watch(Engine.get_frames_per_second(), delta)

## Weighs how smooth the game runs and changes the level if that helps.
func watch(rate: float, delta: float) -> void:
	_slow_for = _slow_for + delta if rate < WANTED_FPS else maxf(0.0, _slow_for - delta * 0.5)
	_roomy_for = _roomy_for + delta if rate > ROOMY_FPS else 0.0
	if _slow_for > PATIENCE and level > LOW:
		_move(level - 1)
	elif _roomy_for > ROOMY_FOR and level < HIGH and not _moved:
		_move(level + 1)

func _move(next: int) -> void:
	# After one move only down is left, so the picture never goes back and forth.
	_moved = true
	fitting = next
	_show(next)
	changed.emit(next)
