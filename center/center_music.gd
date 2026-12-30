class_name CenterMusic
extends Node
## What The Center sounds like: one deep layer that is always there, and drums
## that come up as soon as something comes through the rifts.

const DEEP := preload("res://assets/audio/center_deep.ogg")
const DRUMS := preload("res://assets/audio/center_drums.ogg")
const SILENT := -60.0

var war: CenterWar
## This runner is there.
var here := func() -> bool: return false
var _piece := AudioStreamSynchronized.new()
var _player := AudioStreamPlayer.new()
var _shares := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_piece.stream_count = 2
	for i in 2:
		var layer: AudioStreamOggVorbis = [DEEP, DRUMS][i].duplicate()
		layer.loop = true
		_piece.set_sync_stream(i, layer)
		_piece.set_sync_stream_volume(i, SILENT)
	_player.stream = _piece
	_player.bus = &"Music"
	_player.volume_db = -11.0
	add_child(_player)

func wanted() -> Vector2:
	if war == null or not here.call():
		return Vector2.ZERO
	return Vector2(0.8, {CenterWar.Stage.COMING: 0.7, CenterWar.Stage.FIGHT: 0.85, CenterWar.Stage.BREAK: 0.35}.get(war.stage, 0.0))

func _process(delta: float) -> void:
	var goal := wanted()
	if goal == Vector2.ZERO and _shares == Vector2.ZERO:
		if _player.playing:
			_player.stop()
		return
	if not _player.playing:
		_player.play()
	_shares = Vector2(move_toward(_shares.x, goal.x, delta / 3.0), move_toward(_shares.y, goal.y, delta / 1.6))
	for i in 2:
		_piece.set_sync_stream_volume(i, maxf(SILENT, linear_to_db(maxf(0.0001, _shares[i]))))
	_player.volume_db = move_toward(_player.volume_db, -18.0 if get_tree().paused else -11.0, delta * 9.0)
