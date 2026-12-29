class_name BeyondAmbience
extends Node3D
## What The Beyond sounds like: a deep drone, a choir far away, rain and
## falling water, thunder, and something that whispers around the wizard. The
## closer to the circle, the more of it there is.

const DRONE := preload("res://assets/audio/beyond_drone.ogg")
const CHOIR := preload("res://assets/audio/beyond_choir.ogg")
const RAIN := preload("res://assets/audio/beyond_rain.ogg")
const ALTAR := preload("res://assets/audio/beyond_altar.ogg")
const THUNDER := [preload("res://assets/audio/thunder_far_1.wav"), preload("res://assets/audio/thunder_far_2.wav")]
const SILENT := -60.0

var beyond: TheBeyond
## Somebody is there.
var here := false
## 0 lets everything be heard, 1 holds the breath of the whole island.
var hush := 0.0
var _share := 0.0
var _drone := AudioStreamPlayer.new()
var _choir := AudioStreamPlayer.new()
var _rain := AudioStreamPlayer.new()
var _thunder := AudioStreamPlayer.new()
var _altar := AudioStreamPlayer3D.new()

func setup(island: TheBeyond) -> void:
	beyond = island
	# Menus stop the world, not its sound.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for part: Array in [[_drone, DRONE, &"Music"], [_choir, CHOIR, &"Music"], [_rain, RAIN, &"Ambience"], [_altar, ALTAR, &"Ambience"]]:
		var layer := (part[1] as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		layer.loop = true
		part[0].stream = layer
		part[0].bus = part[2]
		part[0].volume_db = SILENT
		add_child(part[0])
	_altar.position = BeyondLayout.platform_center() + Vector3.UP * 2.2
	_altar.unit_size = 7.0
	_altar.max_distance = 60.0
	_thunder.bus = &"Ambience"
	add_child(_thunder)
	beyond.thundered.connect(func(delay: float) -> void:
		get_tree().create_timer(delay, true).timeout.connect(_roll))

func _roll() -> void:
	if not here or hush > 0.5:
		return
	_thunder.stream = THUNDER[randi() % THUNDER.size()]
	_thunder.pitch_scale = randf_range(0.82, 1.08)
	_thunder.volume_db = randf_range(-14.0, -7.0)
	_thunder.play()

func _process(delta: float) -> void:
	_share = move_toward(_share, 1.0 if here else 0.0, delta / 2.4)
	var loud := _share * (1.0 - hush)
	var near := beyond.presence
	_level(_drone, loud * 0.42)
	_level(_choir, loud * (0.14 + 0.36 * near))
	_level(_rain, loud * 0.30 * beyond.flow)
	_level(_altar, loud * (0.35 + 0.75 * near))

func _level(player: Node, amount: float) -> void:
	var heard := amount > 0.001
	player.set("volume_db", linear_to_db(maxf(0.001, amount)))
	if heard != player.get("playing"):
		player.set("playing", heard)

func is_playing() -> bool:
	return _drone.playing
