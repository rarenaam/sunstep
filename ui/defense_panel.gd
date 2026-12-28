class_name DefensePanel
extends Control
## Everything a runner has to know on Wellspring: how much Essence is left,
## where the dark crystals are and how to fight without a weapon.

const Stage := IslandDefense.Stage
const ESSENCE := Color("#5fd3ff")
const DARK := Color("#c9a2ff")
const DANGER := Color("#ff9d86")
const SECONDS := 3.4
const MOVES := [["SPACE", "Land on top of them"], ["Q", "Dash through them"], ["SHIFT CTRL", "Slide into the small ones"]]
const EDGE := Vector2(54, 92)

var _hud: GameHUD
var _runner: SunskipRunner
var _defense: IslandDefense
var _card: PanelContainer
var _title: Label
var _status: Label
var _bar: ProgressBar
var _moves: PanelContainer
var _fire: HBoxContainer
var _banner := CenterContainer.new()
var _banner_title: Label
var _banner_line: Label
var _motion: Tween
var _clock := 0.0
var _reward := ""
var _markers: Array[Vector3] = []

func setup(hud: GameHUD, runner: SunskipRunner, defense: IslandDefense) -> void:
	_hud = hud
	_runner = runner
	_defense = defense
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_card()
	_build_moves()
	_build_banner()
	defense.stage_changed.connect(_on_stage)
	defense.wave_began.connect(_on_wave)
	defense.herald_came.connect(func() -> void:
		announce("The Herald", "It drinks straight from the well. Dash through it!", DARK))

func is_busy() -> bool:
	return _banner.visible

## What this runner earned by staying until the end.
func reward(xp: int) -> void:
	_reward = "+%d Mastery XP" % xp if xp > 0 else ""

func announce(title: String, line: String, tint: Color, seconds := SECONDS) -> void:
	_banner_title.text = title
	_banner_title.modulate = tint
	_banner_line.text = line
	_banner.show()
	_banner.modulate.a = 0.0
	if _motion and _motion.is_valid():
		_motion.kill()
	_motion = create_tween()
	_motion.tween_property(_banner, "modulate:a", 1.0, 0.25)
	_motion.tween_interval(seconds)
	_motion.tween_property(_banner, "modulate:a", 0.0, 0.5)
	_motion.tween_callback(_banner.hide)

func _on_stage(stage: Stage) -> void:
	if not _here():
		return
	match stage:
		Stage.WAKING:
			announce("They are coming", "Keep them away from the well.", ESSENCE)
		Stage.BREATHER:
			announce("Wave held", "Catch your breath.", GameTheme.MINT)
		Stage.SAVED:
			announce("Wellspring lives", ("The color comes back.   " + _reward).strip_edges(), ESSENCE)
		Stage.LOST:
			announce("The well ran dry", "Touch it again when you are ready.", DANGER)

func _on_wave(number: int) -> void:
	if _here():
		announce("Wave %d" % number, ["They come out of a dark crystal. Climb up and break it.",
			"More crystals this time. The well cannot wait for long.",
			"One of the crystals floats beyond the edge."][number - 1], GameTheme.HONEY)

func _here() -> bool:
	return _defense.on_island(_runner.global_position)

func _process(delta: float) -> void:
	if _defense == null:
		return
	_clock += delta
	var calm := _defense.stage == Stage.QUIET and _defense.healed
	_card.visible = _here() and not calm
	_moves.visible = _card.visible and _hud.progress.defended == 0
	_fire.visible = _hud.progress.magic.has("fireball")
	_find_markers()
	if not _card.visible:
		return
	_bar.value = _defense.life
	var low := _defense.fighting() and _defense.life < 0.25
	_bar.modulate = DANGER.lerp(Color.WHITE, 0.5 + 0.5 * sin(_clock * 9.0)) if low else Color.WHITE
	var title := ""
	var status := ""
	match _defense.stage:
		Stage.QUIET:
			title = "The well is dying"
			status = "Touch it to wake it up"
		Stage.WAKING:
			title = "They are coming"
			status = "The dark crystals show where"
		Stage.WAVE:
			title = "Wave %d of %d" % [_defense.wave, IslandDefense.WAVES.size()]
			var herald := _defense.herald()
			if herald != null:
				title = "The Herald"
				status = "%d more %s" % [herald.hits, "hit" if herald.hits == 1 else "hits"]
				if herald.mood in [HollowCreature.Mood.FLEEING, HollowCreature.Mood.CALLING]:
					status += "   ·   It fled to a stone"
			elif _defense.crystals_left() == 0:
				status = "Drive off the last ones      Hollow  %d" % _defense.foes.size()
			else:
				status = "Dark crystals  %d      Hollow  %d" % [_defense.crystals_left(), _defense.foes.size()]
		Stage.BREATHER:
			title = "Wave %d held" % _defense.wave
			status = "The well recovers"
		Stage.SAVED:
			title = "Wellspring lives"
			status = "The color comes back"
		Stage.LOST:
			title = "The well ran dry"
			status = "Tharser brings you back to the rift"
	# Labels only lay themselves out again when the words have changed.
	if _title.text != title:
		_title.text = title
	if _status.text != status:
		_status.text = status

## Crystals and the Herald, wherever they are on the island.
func _find_markers() -> void:
	var had := not _markers.is_empty()
	_markers.clear()
	if _here() and _defense.stage == Stage.WAVE:
		for i in Wellspring.PERCHES.size():
			if _defense.standing >> i & 1 == 1:
				_markers.append(Wellspring.perch(i) + Vector3.UP * (NullCrystal.HEIGHT + 0.55))
		var herald := _defense.herald()
		if herald != null:
			_markers.append(herald.place + Vector3.UP * 2.6)
	if had or not _markers.is_empty():
		queue_redraw()

func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var middle := size * 0.5
	for at in _markers:
		var point := camera.unproject_position(at)
		var way := point - middle
		var behind := camera.is_position_behind(at)
		if behind:
			way = -way if way.length() > 1.0 else Vector2.DOWN
		var out := maxf(absf(way.x) / (middle.x - EDGE.x), absf(way.y) / (middle.y - EDGE.y))
		var beyond := behind or out > 1.0
		if beyond:
			point = middle + way / out
		_diamond(point, 11.0, Color(0.10, 0.06, 0.18, 0.9))
		_diamond(point, 7.0, DARK)
		if beyond:
			var forward := way.normalized()
			var side := forward.orthogonal() * 6.0
			draw_colored_polygon([point + forward * 24.0, point + forward * 15.0 + side, point + forward * 15.0 - side], DARK)
		var steps := "%d m" % roundi(_runner.global_position.distance_to(at))
		draw_string_outline(_font(), point + Vector2(-40, 30), steps, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, 5, Color(0.10, 0.06, 0.18, 0.8))
		draw_string(_font(), point + Vector2(-40, 30), steps, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color.WHITE)

func _diamond(at: Vector2, reach: float, tint: Color) -> void:
	draw_colored_polygon([at + Vector2(0, -reach * 1.3), at + Vector2(reach, 0), at + Vector2(0, reach * 1.3), at + Vector2(-reach, 0)], tint)

func _font() -> Font:
	return get_theme_default_font()

# --- Parts ---

func _build_card() -> void:
	_card = _hud.make_card(self, GameTheme.GLASS, Color(MarkEmblem.LINE, 0.42), 8, 17, 11)
	_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_card.offset_left = -368
	_card.offset_right = -30
	_card.offset_top = 30
	var lines := _hud.make_stack(5)
	_card.add_child(lines)
	_title = _hud.make_text("", 24, GameTheme.IVORY, true)
	lines.add_child(_title)
	var row := _hud.make_row(11)
	lines.add_child(row)
	row.add_child(_hud.make_text("ESSENCE", 13, ESSENCE, true))
	_bar = RunTelemetry.meter(ESSENCE)
	_bar.custom_minimum_size.y = 12.0
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_bar)
	_status = _hud.make_text("", 17, MarkEmblem.PALE)
	lines.add_child(_status)
	_card.hide()

func _build_moves() -> void:
	_moves = _hud.make_card(self, GameTheme.GLASS, Color(MarkEmblem.LINE, 0.32), 8, 15, 10)
	_moves.position = Vector2(30, 206)
	var lines := _hud.make_stack(7)
	_moves.add_child(lines)
	lines.add_child(_hud.make_text("YOUR MARK BURNS THEM", 13, ESSENCE, true))
	for move: Array in MOVES:
		var row := _hud.make_row(9)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		lines.add_child(row)
		row.add_child(_hud.make_key(move[0], Color("#26476b"), Color.WHITE))
		row.add_child(_hud.make_text(move[1], 16, MarkEmblem.PALE))
	_fire = _hud.make_row(9)
	_fire.alignment = BoxContainer.ALIGNMENT_BEGIN
	lines.add_child(_fire)
	_fire.add_child(_hud.make_key("LEFT MOUSE", Color("#3d2a6e"), Color.WHITE))
	_fire.add_child(_hud.make_text("Throw a Fireball", 16, MarkEmblem.PALE))
	lines.add_child(_hud.make_text("Walk into a dark crystal to break it.", 16, DARK))
	_moves.hide()

func _build_banner() -> void:
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_top = 112
	add_child(_banner)
	var lines := _hud.make_stack(0)
	_banner.add_child(lines)
	_banner_title = _hud.make_text("", 52, Color.WHITE, true)
	_banner_line = _hud.make_text("", 21, Color.WHITE)
	for label: Label in [_banner_title, _banner_line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.13, 0.72))
		label.add_theme_constant_override("outline_size", 9)
		lines.add_child(label)
	_banner.hide()
