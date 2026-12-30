class_name CenterPanel
extends Control
## The war on the screen: how you are doing, which wave it is and how much of
## it is left, and what every hit was worth. Next to the magic stands the
## weapon that this runner carries, everywhere.

const Stage := CenterWar.Stage
const DANGER := DefensePanel.DANGER
const LIFE := Color("#7fe0a4")
const HOLLOW := Color("#c9a2ff")
const ASH := Color("#ffb070")
const STEEL := Color("#f0c987")
const MOVES := [["LEFT MOUSE", "Swing, and swing on"], ["RIGHT MOUSE", "Heavy blow, costs stamina"], ["SPACE, then LEFT MOUSE", "Come down on them"], ["Q", "Dash, right through them"]]
const NUMBER_SECONDS := 0.75
const ICON := 58.0

var war: CenterWar
var blade: BladeFighter
var _hud: GameHUD
var _runner: SunskipRunner
var _card: PanelContainer
var _title: Label
var _time: Label
var _bar: ProgressBar
var _status: Label
var _health := Control.new()
var _boss := Control.new()
var _boss_names: Array[String] = []
var _moves: PanelContainer
var _weapon_box: PanelContainer
var _weapon_icon := Control.new()
var _numbers: Array = []
var _shown_health := 1.0
var _trail_health := 1.0
var _shake := 0.0
var _clock := 0.0
var _tired := 0.0
var _hit := 0.0
var _busy := false

func setup(hud: GameHUD, runner: SunskipRunner, center: CenterWar, fighter: BladeFighter) -> void:
	_hud = hud
	_runner = runner
	war = center
	blade = fighter
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_card()
	_build_moves()
	_build_weapon()
	for part: Array in [[_health, Control.PRESET_CENTER_BOTTOM, Rect2(-190, -140, 380, 30), _draw_health], [_boss, Control.PRESET_CENTER_TOP, Rect2(-300, 30, 600, 104), _draw_boss]]:
		var control: Control = part[0]
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(control)
		control.set_anchors_preset(part[1])
		var area: Rect2 = part[2]
		control.offset_left = area.position.x
		control.offset_top = area.position.y
		control.offset_right = area.end.x
		control.offset_bottom = area.end.y
		control.draw.connect(part[3])
	war.struck.connect(func(at: Vector3, amount: int, strong: bool) -> void:
		_numbers.append([at + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.3), randf_range(-0.25, 0.25)), str(amount), 0.0, strong])
		if _numbers.size() > 40:
			_numbers.pop_front())
	war.runner_hurt.connect(func() -> void: _shake = 1.0)
	war.stage_changed.connect(_on_stage)
	war.wave_cleared.connect(func(wave: int) -> void:
		_hud.attack.announce("Wave %d cleared" % wave, "The rifts take a breath. The crystal has something for you.", GameTheme.MINT, 1.6))
	blade.too_tired.connect(func() -> void: _tired = 1.0)
	blade.hit_landed.connect(func(_count: int, _heavy: bool) -> void: _hit = 1.0)

func _build_card() -> void:
	_card = _hud.make_card(self, GameTheme.GLASS, Color(MarkEmblem.LINE, 0.42), 8, 17, 11)
	_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_card.offset_left = -338
	_card.offset_right = -30
	_card.offset_top = 30
	var lines := _hud.make_stack(5)
	_card.add_child(lines)
	var row := _hud.make_row(11)
	lines.add_child(row)
	_title = _hud.make_text("", 24, GameTheme.IVORY, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_title)
	_time = _hud.make_text("", 20, GameTheme.HONEY, true)
	row.add_child(_time)
	_bar = RunTelemetry.meter(HOLLOW)
	_bar.custom_minimum_size.y = 8.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(_bar)
	_status = _hud.make_text("", 17, MarkEmblem.PALE)
	lines.add_child(_status)
	_card.hide()

func _build_moves() -> void:
	_moves = _hud.make_card(self, Color(GameTheme.GLASS, 0.6), Color(GameTheme.EDGE, 0.2), 8, 14, 9)
	_moves.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_moves.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_moves.offset_left = -30
	_moves.offset_right = -30
	_moves.offset_top = 142
	var lines := _hud.make_stack(6)
	_moves.add_child(lines)
	for pair: Array in MOVES:
		lines.add_child(_hud.add_key_line(pair[0], pair[1]))
	_moves.hide()

func _build_weapon() -> void:
	_weapon_box = _hud.make_card(self, GameTheme.GLASS, Color(STEEL, 0.42), 9, 9, 9)
	_weapon_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_weapon_box.offset_top = -102
	_weapon_box.offset_bottom = -26
	_weapon_icon.custom_minimum_size = Vector2(ICON, ICON)
	_weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_icon.draw.connect(_draw_weapon)
	_weapon_box.add_child(_weapon_icon)
	_weapon_box.hide()

func _on_stage(stage: Stage) -> void:
	if not war.here():
		return
	if stage == Stage.COMING:
		_hud.attack.announce("Wave %d   ·   %s" % [war.wave, WarPlan.title(war.wave)], WarPlan.line(war.wave), _tone(), 2.2)
	elif stage == Stage.IDLE:
		_numbers.clear()

func _tone() -> Color:
	return [HOLLOW, ASH, GameTheme.HONEY][WarPlan.side_of(maxi(1, war.wave))]

func _process(delta: float) -> void:
	if war == null:
		return
	_clock += delta
	_shake = move_toward(_shake, 0.0, delta * 2.6)
	_tired = move_toward(_tired, 0.0, delta * 2.0)
	_hit = move_toward(_hit, 0.0, delta * 3.5)
	_show_weapon(delta)
	var open := war.here() and war.fighting()
	_card.visible = open
	_health.visible = open or war.here() and war.stage == Stage.OVER
	_boss.visible = open and war.stage == Stage.FIGHT and (war.boss_shares().x >= 0.0 or war.boss_shares().y >= 0.0)
	_moves.visible = open and war.wave <= 2 and _hud.progress.best_wave() < 3
	if open != _busy:
		_busy = open
		_hud.lift_prompt(34.0 if open else 0.0)
		_hud.magic.lift = 34.0 if open else 0.0
	if _boss.visible:
		_boss.queue_redraw()
	if _health.visible:
		var share := war.health / war.full_health()
		_shown_health = lerpf(_shown_health, share, 1.0 - exp(-16.0 * delta))
		_trail_health = maxf(_shown_health, move_toward(_trail_health, _shown_health, delta * 0.35))
		_health.queue_redraw()
	for number: Array in _numbers:
		number[2] += delta
	while not _numbers.is_empty() and _numbers[0][2] > NUMBER_SECONDS:
		_numbers.pop_front()
	queue_redraw()
	if not open:
		return
	_tell(_title, "Wave %d" % war.wave)
	_tell(_time, MissionPanel.clock(war.seconds))
	var status := ""
	match war.stage:
		Stage.COMING:
			status = "%s   ·   %d of them" % [WarPlan.title(war.wave), war.total()] if war.total() > 0 else WarPlan.title(war.wave)
			_bar.value = 1.0
		Stage.FIGHT:
			status = "%d left      Yours  %d" % [war.left(), war.kills]
			_bar.value = clampf(war.left() / maxf(1.0, war.total()), 0.0, 1.0)
		Stage.BREAK:
			status = "Quiet, for now      Yours  %d" % war.kills
			_bar.value = 0.0
	if war.down:
		status = "You are down   ·   Back in the next wave"
	_tell(_status, status)

func _tell(label: Label, words: String) -> void:
	if label.text != words:
		label.text = words

func _show_weapon(delta: float) -> void:
	_weapon_box.visible = blade.able()
	if not _weapon_box.visible:
		return
	# Without magic there is nothing in the middle, so the weapon goes there.
	var left := -236.0 if _hud.magic.shows() else -38.0
	left += sin(_tired * 34.0) * 5.0 * _tired
	_weapon_box.offset_left = left
	_weapon_box.offset_right = left + 76.0
	_weapon_box.modulate.a = lerpf(_weapon_box.modulate.a, 1.0 if blade.drawn else 0.58, 1.0 - exp(-8.0 * delta))
	_weapon_icon.queue_redraw()

func _draw_weapon() -> void:
	var middle := _weapon_icon.size * 0.5
	var radius := ICON * 0.5
	var tone := STEEL.lerp(Color("#ff9d86"), _tired)
	_weapon_icon.draw_arc(middle, radius - 1.5, 0.0, TAU, 48, Color(tone, 0.9 if blade.drawn else 0.35), 2.6, true)
	var side := (radius - 4.0) * 2.0
	_weapon_icon.draw_texture_rect(Armory.icon(blade.weapon), Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	var seat := middle + Vector2(radius - 7.0, radius - 7.0)
	_weapon_icon.draw_circle(seat, 10.5, Color("#1c1408"))
	_weapon_icon.draw_arc(seat, 10.5, 0.0, TAU, 24, tone, 1.4, true)
	_weapon_icon.draw_string(GameTheme.strong_font(), seat + Vector2(-12.0, 5.0), "3", HORIZONTAL_ALIGNMENT_CENTER, 24.0, 14, Color("#fff1d8"))

func _draw_health() -> void:
	var area := Rect2(Vector2(0, 6), Vector2(_health.size.x, 15))
	area.position.x += sin(_shake * 40.0) * 5.0 * _shake
	var low := _shown_health < 0.34
	var tone := DANGER if low else LIFE
	if low:
		tone = tone.lerp(Color("#ff5f4a"), 0.5 + 0.5 * sin(_clock * 8.0))
	_slab(_health, area.grow(3.0), Color(0.02, 0.03, 0.07, 0.72))
	_slab(_health, area, Color(0.10, 0.12, 0.17, 0.9))
	_slab(_health, Rect2(area.position, Vector2(area.size.x * _trail_health, area.size.y)), Color(1.0, 0.86, 0.72, 0.75))
	_slab(_health, Rect2(area.position, Vector2(area.size.x * _shown_health, area.size.y)), tone)
	var words := "%d" % ceili(war.health)
	var font := GameTheme.strong_font()
	var at := area.position + Vector2(0, 12.5)
	_health.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 14, 5, Color(0.02, 0.03, 0.07, 0.8))
	_health.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 14, Color.WHITE)

func _slab(canvas: Control, area: Rect2, tone: Color) -> void:
	if area.size.x < 1.0:
		return
	var cut := minf(area.size.y * 0.5, area.size.x * 0.5)
	canvas.draw_colored_polygon([area.position + Vector2(cut, 0), Vector2(area.end.x, area.position.y), Vector2(area.end.x - cut, area.end.y), Vector2(area.position.x, area.end.y)], tone)

func _draw_boss() -> void:
	var shares := war.boss_shares()
	var top := 0.0
	for i in 2:
		if shares[i] < 0.0:
			continue
		var words := ["THE HERALD OF THE HOLLOW", "THE WARLORD OF THE ASHBORN"][i] as String
		var tone := [HOLLOW, ASH][i] as Color
		_boss.draw_string_outline(GameTheme.strong_font(), Vector2(0, top + 15), words, HORIZONTAL_ALIGNMENT_CENTER, _boss.size.x, 15, 6, Color(0.02, 0.02, 0.06, 0.75))
		_boss.draw_string(GameTheme.strong_font(), Vector2(0, top + 15), words, HORIZONTAL_ALIGNMENT_CENTER, _boss.size.x, 15, tone.lightened(0.35))
		var area := Rect2(40, top + 24, _boss.size.x - 80, 11)
		_slab(_boss, area.grow(3.0), Color(0.02, 0.03, 0.07, 0.72))
		_slab(_boss, Rect2(area.position, Vector2(area.size.x * shares[i], area.size.y)), tone)
		top += 48.0

func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or war == null:
		return
	_draw_sight()
	if not war.here():
		return
	if war.stage == Stage.FIGHT:
		_draw_lives(camera)
	var font := GameTheme.strong_font()
	for number: Array in _numbers:
		var at: Vector3 = number[0]
		if camera.is_position_behind(at):
			continue
		var part: float = number[2] / NUMBER_SECONDS
		var big: bool = number[3]
		var side := (25 if big else 18) + int(5.0 * (1.0 - minf(1.0, part * 5.0)))
		var point := camera.unproject_position(at) + Vector2(-50, -34.0 * ease(part, 0.4))
		var fade := 1.0 - smoothstep(0.55, 1.0, part)
		draw_string_outline(font, point, number[1], HORIZONTAL_ALIGNMENT_CENTER, 100, side, 6, Color(0.05, 0.03, 0.08, 0.75 * fade))
		draw_string(font, point, number[1], HORIZONTAL_ALIGNMENT_CENTER, 100, side, Color(GameTheme.HONEY if big else Color.WHITE, fade))

## Whoever was hit shows how much is left, and the last ones show where they are.
func _draw_lives(camera: Camera3D) -> void:
	var few := war.left() <= 4 and war.left() > 0
	for foe: CenterWar.Fighter in war.foes.values():
		if foe.doomed > 0.0 or foe.kind == HollowCreature.Kind.EMBER:
			continue
		var tone := ASH if HollowCreature.is_ash(foe.kind) else HOLLOW
		var top: Vector3 = foe.middle() + Vector3.UP * (HollowCreature.RADIUS[foe.kind] + 0.55)
		if few and foe.place.distance_to(_runner.global_position) > 7.0:
			Waymark.draw(self, camera, top + Vector3.UP * 0.4, _runner.global_position, tone)
		if war.seconds - foe.hurt_at > 3.0 or foe.share() >= 1.0 or foe.kind in [HollowCreature.Kind.HERALD, HollowCreature.Kind.WARLORD] or camera.is_position_behind(top):
			continue
		var point := camera.unproject_position(top)
		var wide := clampf(520.0 / camera.global_position.distance_to(top), 26.0, 74.0)
		var area := Rect2(point - Vector2(wide * 0.5, 3.0), Vector2(wide, 5.0))
		draw_rect(area.grow(1.5), Color(0.03, 0.02, 0.07, 0.7))
		draw_rect(Rect2(area.position, Vector2(wide * foe.shown_life, 5.0)), tone)

## A small point in the middle, so a swing goes where you look.
func _draw_sight() -> void:
	if not blade.drawn:
		return
	var middle := size * 0.5
	var tone := Color.WHITE.lerp(STEEL, 0.4 + 0.6 * _hit)
	draw_circle(middle, 2.8 + 1.4 * _hit, Color(0.05, 0.03, 0.02, 0.45))
	draw_circle(middle, 1.7 + 1.0 * _hit, Color(tone, 0.9))
