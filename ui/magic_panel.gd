class_name MagicPanel
extends Control
## Magic on the screen: the chosen ability, the energy, and how far the next
## Mastery level is. While magic is active there is a point to aim with. Next to
## it, once it is there, the Astral Form with its own reserve.

const VIOLET := Color("#b48cff")
const BLUE := Color("#5fd3ff")
const ICON := 58.0
const SIGHT := preload("res://shaders/astral/astral_sight.gdshader")

var _hud: GameHUD
var _caster: MagicCaster
var _icon := Control.new()
var _name: Label
var _hint: Label
var _bar: ProgressBar
var _box: PanelContainer
var _gain: Label
var _gained := 0
var _gain_time := 0.0
var _shown_share := 0.0
## Something else stands right above it, this high.
var lift := 0.0
var _shake := 0.0
var _hit := 0.0
var _picture: Texture2D
var _form: AstralForm
var _form_box: PanelContainer
var _form_icon := Control.new()
var _form_shake := 0.0
var _form_full := 0.0
var _sight := ColorRect.new()
var _sight_finish := ShaderMaterial.new()
## A trace of it at the very start, so the first real time does not falter.
var _sight_strength := 0.02
var _sight_burst := 1.0

func setup(hud: GameHUD, caster: MagicCaster, form: AstralForm) -> void:
	_hud = hud
	_caster = caster
	_form = form
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sight_finish.shader = SIGHT
	_sight.material = _sight_finish
	_sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sight)
	_sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sight.hide()
	_form_box = hud.make_card(self, GameTheme.GLASS, Color(VIOLET, 0.42), 9, 9, 9)
	_form_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_form_box.offset_left = 160
	_form_box.offset_right = 236
	_form_box.offset_top = -102
	_form_box.offset_bottom = -26
	_form_icon.custom_minimum_size = Vector2(ICON, ICON)
	_form_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_form_icon.draw.connect(_draw_form)
	_form_box.add_child(_form_icon)
	_form_box.hide()
	form.short_of_essence.connect(func() -> void: _form_shake = 1.0)
	form.began.connect(func() -> void: _sight_burst = 0.0)
	_box = hud.make_card(self, GameTheme.GLASS, Color(VIOLET, 0.42), 9, 12, 9)
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.offset_left = -150
	_box.offset_right = 150
	_box.offset_top = -102
	_box.offset_bottom = -26
	var row := hud.make_row(13)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_box.add_child(row)
	_icon.custom_minimum_size = Vector2(ICON, ICON)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	row.add_child(_icon)
	var words := hud.make_stack(3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	_name = hud.make_text("", 19, Color("#eee4ff"), true)
	words.add_child(_name)
	_bar = RunTelemetry.meter(BLUE)
	words.add_child(_bar)
	_hint = hud.make_text("", 14, GameTheme.MUTED)
	words.add_child(_hint)
	_gain = hud.make_text("", 21, VIOLET.lightened(0.25), true)
	_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gain.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.13, 0.8))
	_gain.add_theme_constant_override("outline_size", 8)
	add_child(_gain)
	_gain.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gain.offset_left = -200
	_gain.offset_right = 200
	_gain.hide()
	caster.short_of_energy.connect(func() -> void: _shake = 1.0)
	caster.landed_hit.connect(func() -> void: _hit = 1.0)
	_shown_share = caster.mastery.share()

## XP from a fight. A few quick ones add up into one number.
func show_gain(amount: int) -> void:
	_gained = _gained + amount if _gain_time > 0.6 else amount
	_gain_time = 1.9
	_gain.text = "+%d Magic Mastery XP" % _gained
	_gain.show()

func _process(delta: float) -> void:
	if _caster == null:
		return
	_show_form(delta)
	_box.visible = _caster.able()
	if not _box.visible:
		_gain.hide()
		return
	var active := _caster.active
	var ability := _caster.ability()
	_picture = ability.emblem
	_box.modulate.a = lerpf(_box.modulate.a, 1.0 if active or _form.active else 0.58, 1.0 - exp(-8.0 * delta))
	_say(_name, "Astral Form" if _form.active else ability.title)
	if _form.active:
		_say(_hint, "SPACE  Up   CTRL  Down   2  End")
	else:
		_say(_hint, "LEFT MOUSE  Cast     1  Put away" if active else "1  Use magic")
	_bar.value = _caster.energy / _caster.mastery.rules.energy
	_shake = move_toward(_shake, 0.0, delta * 2.8)
	_hit = move_toward(_hit, 0.0, delta * 3.5)
	_bar.modulate = Color.WHITE.lerp(Color("#ff9d86"), _shake)
	_box.offset_left = -150.0 + sin(_shake * 34.0) * 5.0 * _shake
	_box.offset_right = _box.offset_left + 300.0
	_shown_share = lerpf(_shown_share, _caster.mastery.share(), 1.0 - exp(-5.0 * delta))
	if _gain_time > 0.0:
		_gain_time -= delta
		_gain.modulate.a = clampf(_gain_time * 2.2, 0.0, 1.0)
		_gain.offset_top = -142.0 - lift - 10.0 * (1.9 - _gain_time)
		_gain.offset_bottom = _gain.offset_top + 28.0
		_gain.visible = _gain_time > 0.0
	_icon.queue_redraw()
	queue_redraw()

func _show_form(delta: float) -> void:
	_form_box.visible = _form.able()
	_sight_strength = move_toward(_sight_strength, clampf(_form.seconds_left() * 1.6, 0.35, 1.0) if _form.active else 0.0, delta * 3.0)
	_sight_burst = move_toward(_sight_burst, 1.0, delta * 1.9)
	_sight.visible = _sight_strength > 0.0 or _sight_burst < 1.0
	if _sight.visible:
		_sight_finish.set_shader_parameter("strength", _sight_strength)
		_sight_finish.set_shader_parameter("burst", _sight_burst)
	if not _form_box.visible:
		return
	_form_shake = move_toward(_form_shake, 0.0, delta * 2.8)
	# A soft light once the reserve is full again.
	_form_full = move_toward(_form_full, 1.0 if _form.essence >= 1.0 else 0.0, delta * 2.0)
	_form_box.offset_left = 160.0 + sin(_form_shake * 34.0) * 5.0 * _form_shake
	_form_box.offset_right = _form_box.offset_left + 76.0
	_form_box.modulate.a = lerpf(_form_box.modulate.a, 1.0 if _form.active or _form.essence >= _form.rules().least else 0.6, 1.0 - exp(-8.0 * delta))
	_form_icon.queue_redraw()

func _draw_form() -> void:
	var middle := _form_icon.size * 0.5
	var radius := ICON * 0.5
	var ready := _form.essence >= _form.rules().least
	var tone := BLUE if _form.active or _form.essence >= 1.0 else (VIOLET if ready else Color("#8a7fa8"))
	tone = tone.lerp(Color("#ff9d86"), _form_shake)
	if _form.active:
		_form_icon.draw_circle(middle, radius, Color(BLUE, 0.16 + 0.08 * sin(Time.get_ticks_msec() * 0.012)))
	_form_icon.draw_arc(middle, radius - 1.5, 0.0, TAU, 48, Color(tone, 0.22), 3.0, true)
	if _form.essence > 0.005:
		_form_icon.draw_arc(middle, radius - 1.5, -PI * 0.5, -PI * 0.5 + TAU * _form.essence, 48, tone, 3.6, true)
	var side := (radius - 5.0) * 2.0
	_form_icon.draw_texture_rect(_form.rules().emblem, Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color.WHITE if ready or _form.active else Color(0.5, 0.48, 0.62))
	# The key hangs on the rim.
	var seat := middle + Vector2(radius - 7.0, radius - 7.0)
	_form_icon.draw_circle(seat, 10.5, Color("#120b26"))
	_form_icon.draw_arc(seat, 10.5, 0.0, TAU, 24, tone, 1.4, true)
	_form_icon.draw_string(GameTheme.strong_font(), seat + Vector2(-12.0, 5.0), _form.rules().controls, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 14, Color("#efe6ff"))

## Whether it takes up the middle.
func shows() -> bool:
	return _box != null and _caster.able()

func _say(label: Label, words: String) -> void:
	if label.text != words:
		label.text = words

func _draw() -> void:
	if _caster == null or not _caster.able() or not _caster.active:
		return
	# Four small strokes around the point that the magic flies to.
	var middle := size * 0.5
	var wide := 9.0 + 7.0 * clampf(_caster.cooldown / _caster.ability().cooldown, 0.0, 1.0) + 5.0 * _hit
	var tone := Color.WHITE.lerp(BLUE, 0.35).lerp(Color("#ffd29a"), _hit)
	draw_circle(middle, 2.6, Color(0.03, 0.02, 0.09, 0.55))
	draw_circle(middle, 1.7, Color(tone, 0.95))
	for i in 4:
		var way := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
		draw_line(middle + way * wide, middle + way * (wide + 7.0), Color(0.03, 0.02, 0.09, 0.45), 4.0, true)
		draw_line(middle + way * wide, middle + way * (wide + 7.0), Color(tone, 0.9), 1.8, true)

func _draw_icon() -> void:
	var middle := _icon.size * 0.5
	var radius := ICON * 0.5
	var top := _caster.mastery.level >= _caster.mastery.rules.top_level
	_icon.draw_arc(middle, radius - 1.5, 0.0, TAU, 48, Color(VIOLET, 0.24), 3.0, true)
	_icon.draw_arc(middle, radius - 1.5, -PI * 0.5, -PI * 0.5 + TAU * (1.0 if top else _shown_share), 48, VIOLET, 3.0, true)
	if _picture != null:
		var area := Rect2(middle - Vector2.ONE * (radius - 5.0), Vector2.ONE * (radius - 5.0) * 2.0)
		_icon.draw_texture_rect(_picture, area, false)
	var rest := clampf(_caster.cooldown / _caster.ability().cooldown, 0.0, 1.0)
	if rest > 0.01:
		var points := PackedVector2Array([middle])
		for i in 25:
			points.append(middle + Vector2.from_angle(-PI * 0.5 - TAU * rest * i / 24.0) * (radius - 5.0))
		_icon.draw_colored_polygon(points, Color(0.02, 0.02, 0.08, 0.62))
	# The Mastery level hangs on the rim.
	var seat := middle + Vector2(radius - 7.0, radius - 7.0)
	_icon.draw_circle(seat, 10.5, Color("#120b26"))
	_icon.draw_arc(seat, 10.5, 0.0, TAU, 24, VIOLET, 1.4, true)
	var font := GameTheme.strong_font()
	var text := str(_caster.mastery.level)
	_icon.draw_string(font, seat + Vector2(-12.0, 5.0), text, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 14, Color("#efe6ff"))
