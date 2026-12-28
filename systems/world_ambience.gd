class_name WorldAmbience
extends Node3D

const WIND := preload("res://assets/audio/meadow_breeze.wav")
const CURRENT := preload("res://assets/audio/brook_current.wav")

var listener: Node3D
## Wind and river of the valley stay behind on another world.
var away := false
var _river := AudioStreamPlayer3D.new()
var _air := AudioStreamPlayer.new()
var _wait := 0.0

func _ready() -> void:
	_air.bus = &"Ambience"
	_air.volume_db = -15.0
	_air.stream = loop(WIND)
	add_child(_air)
	_air.play()
	_river.bus = &"Ambience"
	_river.volume_db = -10.0
	_river.unit_size = 5.2
	_river.max_distance = 31.0
	_river.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_river.stream = loop(CURRENT)
	add_child(_river)
	_river.play()

func _physics_process(delta: float) -> void:
	_air.volume_db = move_toward(_air.volume_db, -60.0 if away else -15.0, delta * 22.0)
	_wait -= delta
	if _wait > 0.0 or not is_instance_valid(listener):
		return
	_wait = 0.14
	_river.global_position = ValleyBrook.nearest_water(listener.global_position)

static func loop(source: AudioStreamWAV) -> AudioStreamWAV:
	var stream := source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(source.get_length() * source.mix_rate)
	return stream
