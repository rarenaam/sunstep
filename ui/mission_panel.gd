class_name MissionPanel
extends Control
## What a runner has to know in a mission: how far it is, what is left to do
## and how the time goes.

const DARK := DefensePanel.DARK
const ESSENCE := DefensePanel.ESSENCE
const NUMBERS := ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]

var _hud: GameHUD
var _runner: SunskipRunner
var _missions: MissionRun
var _card: PanelContainer
var _title: Label
var _time: Label
var _status: Label
var _bar: ProgressBar
var _markers: Array = []

func setup(hud: GameHUD, runner: SunskipRunner, missions: MissionRun) -> void:
	_hud = hud
	_runner = runner
	_missions = missions
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = _hud.make_card(self, GameTheme.GLASS, Color(MarkEmblem.LINE, 0.42), 8, 17, 11)
	_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_card.offset_left = -368
	_card.offset_right = -30
	_card.offset_top = 30
	var lines := _hud.make_stack(5)
	_card.add_child(lines)
	var row := _hud.make_row(11)
	lines.add_child(row)
	_title = _hud.make_text("", 22, GameTheme.IVORY, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_title)
	_time = _hud.make_text("", 22, GameTheme.HONEY, true)
	row.add_child(_time)
	_bar = RunTelemetry.meter(ESSENCE)
	_bar.custom_minimum_size.y = 8.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(_bar)
	_status = _hud.make_text("", 17, MarkEmblem.PALE)
	lines.add_child(_status)
	_card.hide()
	missions.freed.connect(func() -> void:
		if missions.inside:
			hud.attack.announce("The anchor is free", "Light it, and this piece of land is safe.", ESSENCE))
	missions.ended.connect(_on_end)
	missions.carried_across.connect(func() -> void:
		hud.notify("Tharser carried you across this part", MarkEmblem.LINE, 3))

static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

static func count(number: int, one: String, more: String) -> String:
	return "%s %s" % [NUMBERS[number] if number < NUMBERS.size() else str(number), one if number == 1 else more]

func open(plan: MissionPlan) -> void:
	var line: String = {MissionPlan.Goal.CROSSING: "Reach the anchor on the last piece of land and light it.",
		MissionPlan.Goal.CLEANSING: "%s hold the anchor down. Break them." % count(plan.crystals.size(), "dark crystal", "dark crystals"),
		MissionPlan.Goal.HERALD: "A Herald drinks from the anchor. Drive it off."}[plan.goal]
	_hud.attack.announce("Mission %d   ·   %s" % [plan.level, plan.title], line, GameTheme.HONEY, 3.6)

func _on_end(result: MissionRun.Result) -> void:
	var earned := ["Finished"]
	if result.quick:
		earned.append("Fast")
	if result.clean:
		earned.append("Clean")
	_hud.attack.announce("The anchor burns", "%s      %s%s" % ["  ·  ".join(earned), clock(result.seconds), "      +%d Mastery XP" % result.xp if result.xp > 0 else ""], ESSENCE)

func _process(_delta: float) -> void:
	if _missions == null:
		return
	_card.visible = _missions.inside and _missions.plan != null
	_find_markers()
	if not _card.visible:
		return
	var plan := _missions.plan
	var last := plan.isles.size()
	var here := _missions.isle_of(_runner.global_position)
	if here >= 0:
		_bar.value = float(here) / (last - 1)
	_time.modulate = GameTheme.HONEY if _missions.elapsed <= plan.par else GameTheme.MUTED
	var status := "The anchor waits on the last piece of land"
	if _missions.stage == MissionRun.Stage.LIT:
		status = "The rift in the ring leads on"
	elif not _missions.ready():
		var herald := _missions.herald()
		if plan.goal == MissionPlan.Goal.CLEANSING:
			status = "Dark crystals  %d of %d" % [_missions.crystals_left(), plan.crystals.size()]
		elif herald != null:
			status = "The Herald   ·   %d more %s" % [herald.hits, "hit" if herald.hits == 1 else "hits"]
		else:
			status = "A Herald sits on the anchor"
	elif plan.goal != MissionPlan.Goal.CROSSING:
		status = "The anchor is free. Light it"
	_tell(_title, "Mission %d" % plan.level)
	_tell(_time, "%s / %s" % [clock(_missions.elapsed), clock(plan.par)])
	_tell(_status, status)

## Labels only lay themselves out again when the words have changed.
func _tell(label: Label, words: String) -> void:
	if label.text != words:
		label.text = words

func _find_markers() -> void:
	var had := not _markers.is_empty()
	_markers.clear()
	if _missions.inside and _missions.plan != null and _missions.stage == MissionRun.Stage.OPEN:
		var plan := _missions.plan
		if _missions.ready():
			_markers.append([plan.anchor + Vector3.UP * 5.6, ESSENCE])
		elif plan.goal == MissionPlan.Goal.CLEANSING:
			for i in plan.crystals.size():
				if _missions.standing >> i & 1 == 1:
					_markers.append([_missions.perch(i) + Vector3.UP * (NullCrystal.HEIGHT + 0.55), DARK])
		else:
			var herald := _missions.herald()
			_markers.append([herald.place + Vector3.UP * 2.0 if herald != null else plan.anchor + Vector3.UP * 5.6, DARK])
	if had or not _markers.is_empty():
		queue_redraw()

func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for marker: Array in _markers:
		Waymark.draw(self, camera, marker[0], _runner.global_position, marker[1])
