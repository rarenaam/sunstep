class_name Soundtrack
extends Node
## The music of the islands. Three layers of one piece run at the same time:
## calm chords, a harp with a flute for the day, and bells for the night. Which
## ones you hear changes all the time, so the loop does not repeat itself.

const LAYERS := [
	preload("res://assets/audio/music_calm.ogg"),
	preload("res://assets/audio/music_day.ogg"),
	preload("res://assets/audio/music_night.ogg")
]
const SILENT := -60.0

## Loudness of the whole piece, before the volume in the settings.
@export var level_db := -9.0
## Seconds it takes one layer to come or go.
@export var fade_seconds := 7.0
## The day and night layers rest now and then.
@export var play_seconds := Vector2(55.0, 95.0)
@export var rest_seconds := Vector2(16.0, 34.0)

var mood: SkyMood
var defense: IslandDefense
## On another world this piece is silent.
var away := false
var _piece := AudioStreamSynchronized.new()
var _player := AudioStreamPlayer.new()
var _shares := PackedFloat32Array([0.0, 0.0, 0.0])
var _resting := false
var _left := 0.0
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	# Menus stop the world, not the music.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_piece.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var layer := LAYERS[i].duplicate() as AudioStreamOggVorbis
		layer.loop = true
		_piece.set_sync_stream(i, layer)
		_piece.set_sync_stream_volume(i, SILENT)
	_player.stream = _piece
	_player.bus = &"Music"
	_player.volume_db = level_db
	add_child(_player)
	_random.randomize()
	_left = _random.randf_range(play_seconds.x, play_seconds.y)
	_player.play()

func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_resting = not _resting
		var range := rest_seconds if _resting else play_seconds
		_left = _random.randf_range(range.x, range.y)
	var wanted := wanted_shares()
	for i in LAYERS.size():
		_shares[i] = move_toward(_shares[i], wanted[i], delta / (2.6 if away else fade_seconds))
		_piece.set_sync_stream_volume(i, maxf(SILENT, linear_to_db(maxf(0.0001, _shares[i] * _shares[i] * (3.0 - 2.0 * _shares[i])))))
	var quiet := 7.0 if get_tree().paused else 0.0
	_player.volume_db = move_toward(_player.volume_db, level_db - quiet, delta * 9.0)

## How loud each layer should be right now, from 0 to 1.
func wanted_shares() -> PackedFloat32Array:
	if away:
		return PackedFloat32Array([0.0, 0.0, 0.0])
	var fight := defense != null and mood != null and mood.gloom > 0.4
	if fight:
		return PackedFloat32Array([0.55, 0.0, 0.0])
	var night := clampf(mood.night_share() * 1.4, 0.0, 1.0) if mood != null else 0.0
	var voice := 0.0 if _resting else 1.0
	return PackedFloat32Array([0.85, voice * (1.0 - night), voice * night])

func is_playing() -> bool:
	return _player.playing
