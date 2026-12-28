class_name RunTelemetry
extends Control

const BASE := Color(0.062, 0.145, 0.128, 0.91)
const TEXT := Color("#ebf0ce")

var _runner: SunskipRunner
var _progress: ParkourProgress
var _trials: ChallengeSession
var _preferences: SunskipPreferences
var _heading_font := GameTheme.heading_font()
var _combo: PanelContainer
var _combo_score: Label
var _combo_action: Label
var _combo_clock: ProgressBar
var _trial: PanelContainer
var _trial_title: Label
var _trial_clock: Label
var _trial_progress: Label
var _trial_bar: ProgressBar
var _dash: PanelContainer
var _dash_text: Label
var _suns: Label
var _emblem: MarkEmblem
var _sun_total := 0
var _notice: PanelContainer
var _notice_text: Label
var _notice_time := 0.0
var _notice_priority := 0
var _notice_motion: Tween
var _speed_trace := 0.0
var _shown_score := 0.0
var _visible_clock := ""
var _visible_progress := ""

func setup(runner: SunskipRunner, progress: ParkourProgress, trials: ChallengeSession,
		preferences: SunskipPreferences, total: int) -> void:
	_runner = runner
	_progress = progress
	_trials = trials
	_preferences = preferences
	_sun_total = total
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_combo = _panel(Control.PRESET_TOP_RIGHT, Rect2(-315,220,285,121))
	var combo_stack := _column(_combo, 4)
	_combo_action = _label("PARKOUR", 17, GameTheme.MINT, true)
	combo_stack.add_child(_combo_action)
	_combo_score = _label("", 37, GameTheme.HONEY, true)
	combo_stack.add_child(_combo_score)
	_combo_clock = meter(GameTheme.MINT)
	combo_stack.add_child(_combo_clock)
	_combo.hide()

	_trial = _panel(Control.PRESET_TOP_RIGHT, Rect2(-368,30,338,159))
	var trial_stack := _column(_trial, 4)
	_trial_title = _label("", 21, GameTheme.MINT, true)
	trial_stack.add_child(_trial_title)
	_trial_clock = _label("", 30, GameTheme.HONEY, true)
	trial_stack.add_child(_trial_clock)
	_trial_progress = _label("", 16, TEXT)
	trial_stack.add_child(_trial_progress)
	_trial_bar = meter(GameTheme.MINT)
	trial_stack.add_child(_trial_bar)
	var trial_keys := _label("R  Restart     X  End trial", 14, GameTheme.MUTED)
	trial_stack.add_child(trial_keys)
	_trial.hide()

	_dash = _panel(Control.PRESET_BOTTOM_LEFT, Rect2(31,-146,215,35))
	_dash_text = _label("", 16, GameTheme.MINT, true)
	_dash.add_child(_dash_text)
	_dash.hide()

	var collectible := _panel(Control.PRESET_TOP_LEFT, Rect2(30,106,172,40))
	var pair := HBoxContainer.new()
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_theme_constant_override("separation", 9)
	collectible.add_child(pair)
	_emblem = MarkEmblem.make(26, _progress.phase, 1.9)
	pair.add_child(_emblem)
	_suns = _label("", 15, GameTheme.HONEY, true)
	pair.add_child(_suns)
	update_suns()

	_notice = _panel(Control.PRESET_TOP_LEFT, Rect2(30,155,292,40))
	_notice_text = _label("", 18, TEXT, true)
	_notice.add_child(_notice_text)
	_notice.hide()

## The mark next to the suns shows where their light goes.
func show_mark(pulsing := false) -> void:
	_emblem.show_phase(_progress.phase)
	if pulsing:
		_emblem.pulse(2)

func update_suns() -> void:
	_suns.text = "SUNS   %02d / %02d" % [_progress.collected.size(), _sun_total]

func notify(message: String, tint := GameTheme.MINT, priority := 1) -> void:
	if _notice_time > 0.9 and priority < _notice_priority:
		return
	_notice_priority = priority
	_notice_time = 3.2 if priority > 1 else 2.45
	_notice_text.text = message
	_notice_text.modulate = tint
	_notice.modulate.a = 1.0
	_notice.show()
	if priority >= 2:
		if _notice_motion and _notice_motion.is_valid():
			_notice_motion.kill()
		_notice.scale = Vector2(0.97,0.97)
		_notice_motion = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_notice_motion.tween_property(_notice,"scale",Vector2.ONE,0.26)

func _process(delta: float) -> void:
	if not is_instance_valid(_runner) or not visible:
		return
	if _notice_time > 0.0:
		_notice_time -= delta
		_notice.modulate.a = clampf(_notice_time * 2.5, 0.0, 1.0)
		_notice.visible = _notice_time > 0.0
	_update_combo(delta)
	_update_trial()
	_update_dash()
	var intensity := 0.0
	if _preferences.motion:
		intensity = smoothstep(8.7, 17.0, _runner.ground_speed)
	var previous := _speed_trace
	_speed_trace = lerpf(_speed_trace, intensity, 1.0 - exp(-10.0 * delta))
	if previous > 0.01 or _speed_trace > 0.01:
		queue_redraw()

func _draw() -> void:
	if _speed_trace < 0.012:
		return
	for side in [-1, 1]:
		for i in 4:
			var height := 0.20 + i * 0.185
			var x := 0.5 + float(side) * (0.476 - 0.021 * (i % 2))
			var origin := size * Vector2(x, height)
			var direction := (Vector2(side * 1.0, (height - 0.5) * 1.04)).normalized()
			var length := size.x * (0.014 + i * 0.003) * (0.68 + _speed_trace)
			var tint := Color(0.87, 0.99, 0.94, _speed_trace * (0.13 + (i % 2)*0.07))
			draw_line(origin,origin + direction * length,tint,1.35,true)

func _update_combo(delta: float) -> void:
	_combo.visible = _progress.combo_remaining > 0.0
	if not _combo.visible:
		_shown_score = 0.0
		return
	_shown_score = lerpf(_shown_score,float(_progress.combo_score),1.0-exp(-17.5*delta))
	var line := "%d    ×%.2f" % [roundi(_shown_score), _progress.combo_multiplier]
	if _combo_score.text != line:
		_combo_score.text = line
	_combo_action.text = "%s   ·   %.1fs" % [_progress.last_action.to_upper(), _progress.combo_remaining]
	_combo_clock.value = _progress.combo_remaining / _progress.combo_duration

func _update_trial() -> void:
	var route := _trials.active
	_trial.visible = route != null
	if route == null:
		return
	_trial_title.text = route.title
	var time_left := maxf(0.0, route.duration - _trials.elapsed)
	var line := "%05.1fs left" % time_left if route.kind == ChallengeRoute.Kind.FREESTYLE else "%05.1fs" % _trials.elapsed
	if _visible_clock != line:
		_visible_clock = line
		_trial_clock.text = line
	var status: String
	if route.kind == ChallengeRoute.Kind.FREESTYLE:
		if not _trials.combo_inside:
			status = "Return to Trail School"
		elif _trials.best_chain >= route.score_targets.x:
			status = "%d points   •   X to finish" % _trials.best_chain
		else:
			status = "%d points   •   %d for Bronze" % [_trials.best_chain,route.score_targets.x]
		_trial_bar.value = time_left/route.duration
	else:
		var action := "Land on platform" if route.kind == ChallengeRoute.Kind.PRECISION else "Pass gate"
		status = "%s %d of %d" % [action,_trials.index+1,route.checkpoints.size()]
		_trial_bar.value = float(_trials.index)/route.checkpoints.size()
	if _visible_progress != status:
		_visible_progress = status
		_trial_progress.text = status

func _update_dash() -> void:
	_dash.visible = _progress.has_skill("ground_dash")
	if not _dash.visible:
		return
	var recovery := _runner.dash_cooldown_left
	_dash_text.text = "Q    DASH READY" if recovery <= 0.0 else "Q    DASH    %.1fs" % recovery
	_dash_text.modulate = GameTheme.MINT if recovery <= 0.0 else GameTheme.MUTED

func _panel(anchor: int, region: Rect2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_preset(anchor)
	panel.offset_left = region.position.x
	panel.offset_top = region.position.y
	panel.offset_right = region.end.x
	panel.offset_bottom = region.end.y
	panel.add_theme_stylebox_override("panel",GameTheme.card(BASE,GameTheme.EDGE,14,15,8))
	return panel

func _column(parent: Control, spacing: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation",spacing)
	parent.add_child(box)
	return box

func _label(text: String, points: int, color: Color, prominent := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	if prominent:
		label.add_theme_font_override("font",_heading_font)
	return label

static func meter(tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.custom_minimum_size.y = 7.0
	bar.add_theme_stylebox_override("background",GameTheme.card(Color("#293f36"),Color.TRANSPARENT,4,0,0))
	bar.add_theme_stylebox_override("fill",GameTheme.card(tint,Color.TRANSPARENT,4,0,0))
	return bar
