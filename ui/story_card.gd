class_name StoryCard
extends Control
## The thread of the story, always in sight: the chapter, what comes next and
## how far away that is. A small golden sign hangs in the world above it.

const TOP := 206.0
const WIDE := 292.0
## Closer than this nobody needs a sign anymore.
const NEAR := 7.0
const DONE_SOUND := preload("res://assets/audio/hint_done.wav")
## What the settings call it.
const NAMES := ["Off", "Text only", "Text and sign"]

var guide: StoryGuide
var _hud: GameHUD
var _runner: SunskipRunner
var _settings: SunskipPreferences
var _card: PanelContainer
var _lines: VBoxContainer
var _chapter: Label
var _count: Label
var _words: Label
var _tip: Label
var _shown := 0.0
var _sign := 0.0
var _spot := Vector3.INF
var _turn: Tween
var _voice := AudioStreamPlayer.new()
## Moments that leave no room for a story, such as a fight.
var quiet := func() -> bool: return false

func setup(hud: GameHUD, runner: SunskipRunner, settings: SunskipPreferences, story: StoryGuide) -> void:
	_hud = hud
	_runner = runner
	_settings = settings
	guide = story
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = hud.make_card(self, GameTheme.GLASS, GameTheme.EDGE, 9, 15, 9)
	_card.position = Vector2(30.0, TOP)
	_card.custom_minimum_size.x = WIDE
	_lines = hud.make_stack(1)
	_card.add_child(_lines)
	var row := hud.make_row(8)
	_lines.add_child(row)
	_chapter = hud.make_text("", 13, GameTheme.HONEY, true)
	_chapter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_chapter)
	_count = hud.make_text("", 15, GameTheme.MINT, true)
	row.add_child(_count)
	_words = hud.make_text("", 18, GameTheme.IVORY, true)
	_tip = hud.make_text("", 15, GameTheme.MUTED)
	for label: Label in [_words, _tip]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = WIDE - 30.0
		_lines.add_child(label)
	_voice.stream = DONE_SOUND
	_voice.bus = &"Effects"
	_voice.volume_db = -15.0
	add_child(_voice)
	_card.modulate.a = 0.0
	story.moved_on.connect(_move_on)
	story.chapter_began.connect(func(chapter: Storyline.Chapter) -> void:
		hud.attack.announce("Chapter %s   ·   %s" % [chapter.numeral(), chapter.title], chapter.line, GameTheme.HONEY, 5.0)
		hud.play_sound(GameHUD.WAKE_SOUND))

func is_shown() -> bool:
	return _card.visible

func words() -> String:
	return _words.text

## The step is done: its words go, and the next ones come.
func _move_on() -> void:
	if not _card.visible:
		_write()
		return
	_voice.play()
	if _turn and _turn.is_valid():
		_turn.kill()
	_turn = create_tween().set_trans(Tween.TRANS_SINE)
	_turn.tween_property(_words, "modulate", Color(GameTheme.MINT, 1.0), 0.15)
	_turn.tween_interval(0.55)
	_turn.tween_property(_lines, "modulate:a", 0.0, 0.25)
	_turn.tween_callback(_write)
	_turn.tween_property(_lines, "modulate:a", 1.0, 0.35)

func _write() -> void:
	_words.modulate = Color.WHITE
	if guide.chapter == null:
		return
	_tell(_chapter, "CHAPTER %s" % guide.chapter.numeral())
	_tell(_words, guide.words)
	_tell(_tip, guide.tip)
	var amount := guide.step.amount() if guide.step != null else Vector2i.ZERO
	_tell(_count, "%d / %d" % [amount.x, amount.y] if amount.y > 0 else "")

## Labels only lay themselves out again when the words have changed.
func _tell(label: Label, value: String) -> void:
	if label.text != value:
		label.text = value
		_card.reset_size.call_deferred()

func _process(delta: float) -> void:
	if guide == null or guide.chapter == null:
		return
	if _turn == null or not _turn.is_valid():
		_write()
	var wanted: bool = _settings.guidance > 0 and not quiet.call()
	_shown = move_toward(_shown, 1.0 if wanted else 0.0, delta * 4.0)
	_card.visible = _shown > 0.0
	_card.modulate.a = _shown
	_follow_sign(delta, wanted)

func _follow_sign(delta: float, wanted: bool) -> void:
	var there := guide.goal
	var showing := wanted and _settings.guidance > 1 and there.is_finite() and there.distance_to(_runner.global_position) > NEAR
	if showing:
		# From one place to the next it goes out and comes back.
		if _spot.is_finite() and _spot.distance_to(there) > 4.0:
			showing = false
			if _sign <= 0.0:
				_spot = there
		else:
			_spot = there
	var before := _sign
	_sign = move_toward(_sign, 1.0 if showing else 0.0, delta * 3.0)
	if _sign <= 0.0 and not showing and not there.is_finite():
		_spot = Vector3.INF
	if _sign > 0.0 or before > 0.0:
		queue_redraw()

func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _sign <= 0.0 or not _spot.is_finite():
		return
	Waymark.draw(self, camera, _spot, _runner.global_position, GameTheme.HONEY, _sign * 0.88)
