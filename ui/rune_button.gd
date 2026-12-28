class_name RuneButton
extends Button
## A button that lights up softly and shows two small stones when it is chosen.

const HOVER_SOUND := preload("res://assets/audio/ui_hover.wav")

static var _voice: AudioStreamPlayer
var _heat := 0.0

func _ready() -> void:
	mouse_entered.connect(func() -> void:
		if not disabled:
			_tick())

func _process(delta: float) -> void:
	var wanted := 1.0 if (is_hovered() or has_focus()) and not disabled else 0.0
	if is_equal_approx(_heat, wanted):
		return
	_heat = move_toward(_heat, wanted, delta * 7.0)
	queue_redraw()

func _draw() -> void:
	if _heat <= 0.01:
		return
	var middle := size.y * 0.5
	var glow := Color(GameTheme.HONEY, 0.10 * _heat)
	draw_rect(Rect2(8, size.y - 3.0, size.x - 16.0, 2.0), Color(GameTheme.HONEY, 0.55 * _heat))
	draw_rect(Rect2(1, 1, size.x - 2, size.y - 2), glow)
	for side: float in [-1.0, 1.0]:
		var at := Vector2(13.0 if side < 0.0 else size.x - 13.0, middle) - Vector2(side * 4.0 * (1.0 - _heat), 0.0)
		var reach := 4.5 * _heat
		draw_colored_polygon([at + Vector2(0, -reach), at + Vector2(reach, 0), at + Vector2(0, reach), at + Vector2(-reach, 0)], GameTheme.HONEY)

func _tick() -> void:
	if not is_instance_valid(_voice):
		_voice = AudioStreamPlayer.new()
		_voice.stream = HOVER_SOUND
		_voice.bus = &"Effects"
		_voice.volume_db = -17.0
		_voice.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child(_voice)
	_voice.pitch_scale = randf_range(0.96, 1.05)
	_voice.play()
