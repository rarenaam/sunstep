class_name MagicPrimer
extends VBoxContainer
## How magic works, in seven moving drawings. It goes on by itself, and every
## one of them can be passed over. Nothing depends on having seen it.

signal over

const VIOLET := Color("#b48cff")
const BLUE := Color("#5fd3ff")
const FIRE := Color("#ffb060")
const INK := Color("#0c0719")
const RUNES := preload("res://assets/textures/runes_ink.png")
const WIDE := 860.0
const TALL := 372.0
## Seconds before the next one comes up.
const STAY := 7.0
const WIDE_BLAST := 5
const STEPS := [
	["It has always been there", "A quiet magic sleeps behind the mark in your neck. You were born with it."],
	["The wizard wakes it", "What was violet and still turns blue, and answers to you."],
	["Throw a Fireball", "Press the LEFT MOUSE BUTTON while magic is active. The 1 key puts it away."],
	["Magic learns in a fight", "Every one of the Hollow that your magic brings down gives Mastery XP. Casting at nothing gives none."],
	["Experience becomes Mastery", "Enough XP, and your Magic Mastery goes up a level. It is apart from your Parkour Mastery."],
	["Mastery opens doors", "Every level makes your fire stronger. From level 5 on, whoever stands close to the burst feels it too."],
	["At level 10: Astral Form", "Press 2 to leave your body behind for a few seconds. You fly, nothing can touch you, and your fire burns blue."]
]

var step := 0
var clock := 0.0
var _hud: GameHUD
var _canvas := Control.new()
var _title: Label
var _words: Label
var _next: Button
var _dots := Control.new()
var _emblem: MarkEmblem
var _icons: Array[Texture2D] = []

func setup(hud: GameHUD, progress: ParkourProgress) -> void:
	_hud = hud
	add_theme_constant_override("separation", 8)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", GameTheme.card(INK, Color(VIOLET, 0.35), 9, 2, 2))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(frame)
	_canvas.custom_minimum_size = Vector2(WIDE, TALL)
	_canvas.clip_contents = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_scene)
	frame.add_child(_canvas)
	_emblem = MarkEmblem.make(84.0, maxi(2, progress.phase))
	_canvas.add_child(_emblem)
	for ability in progress.magic.rules.abilities:
		_icons.append(ability.emblem)
	_title = hud.make_text("", 27, Color("#eee4ff"), true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	_words = hud.make_text("", 19, GameTheme.IVORY)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(WIDE, 54)
	add_child(_words)
	var row := hud.make_row(14)
	add_child(row)
	var skip := hud.add_button("Skip", row, over.emit)
	skip.custom_minimum_size.x = 150.0
	_dots.custom_minimum_size = Vector2(330.0, 30.0)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	row.add_child(_dots)
	_next = hud.add_button("Next", row, advance)
	_next.custom_minimum_size.x = 150.0
	_next.grab_focus()
	show_step(0)

func show_step(number: int) -> void:
	step = clampi(number, 0, STEPS.size() - 1)
	clock = 0.0
	_title.text = STEPS[step][0]
	_words.text = STEPS[step][1]
	_next.text = "Done" if step == STEPS.size() - 1 else "Next"
	_canvas.modulate.a = 0.0
	create_tween().bind_node(self).tween_property(_canvas, "modulate:a", 1.0, 0.35)

func advance() -> void:
	if step >= STEPS.size() - 1:
		over.emit()
	else:
		show_step(step + 1)

## Keys that belong to the explanation. Returns true when it used one.
func take(event: InputEvent) -> bool:
	if event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("move_right"):
		_hud.play_ui()
		advance()
	elif event.is_action_pressed("move_left") and step > 0:
		_hud.play_ui()
		show_step(step - 1)
	else:
		return false
	return true

func _process(delta: float) -> void:
	clock += delta
	if clock > STAY and step < STEPS.size() - 1:
		show_step(step + 1)
	_canvas.queue_redraw()
	_dots.queue_redraw()

func _draw_dots() -> void:
	var count := STEPS.size()
	for i in count:
		var at := Vector2(_dots.size.x * 0.5 + (i - (count - 1) * 0.5) * 34.0, _dots.size.y * 0.5)
		OrnateFrame.stone(_dots, at, 6.5 if i == step else 4.5, VIOLET if i <= step else Color("#3b3358"))
		if i == step and step < count - 1:
			_dots.draw_arc(at, 11.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(clock / STAY, 0.0, 1.0), 24, Color(VIOLET, 0.7), 1.6, true)

# --- Drawings ---

func _draw_scene() -> void:
	var t := clock
	_night(t)
	_emblem.visible = step < 2
	match step:
		0: _dormant(t)
		1: _waking(t)
		2: _throwing(t)
		3: _fighting(t)
		4: _growing(t)
		5: _unlocking(t)
		6: _astral(t)

func _ease(from: float, to: float, t: float) -> float:
	return smoothstep(from, to, t)

func _night(t: float) -> void:
	var c := _canvas
	var top := Color("#130a2c")
	var low := Color("#2c1650")
	c.draw_polygon([Vector2.ZERO, Vector2(WIDE, 0), Vector2(WIDE, TALL), Vector2(0, TALL)], [top, top, low, low])
	for i in 70:
		var luck := fposmod(i * 0.61803, 1.0)
		var at := Vector2(fposmod(i * 137.5, WIDE), fposmod(i * 71.3, TALL * 0.86))
		c.draw_circle(at, 0.7 + luck, Color(0.86, 0.8, 1.0, (0.2 + 0.35 * luck) * (0.6 + 0.4 * sin(t * (1.0 + luck) + i))))
	for i in 26:
		var luck := fposmod(i * 0.754877, 1.0)
		var rise := fposmod(t * (0.05 + 0.05 * luck) + luck * 3.0, 1.0)
		var at := Vector2(fposmod(i * 91.7 + sin(t * 0.6 + i) * 14.0, WIDE), TALL * (1.05 - rise * 1.1))
		c.draw_circle(at, 1.2 + luck * 1.4, Color(VIOLET, 0.5 * sin(rise * PI)))
	var ground := PackedVector2Array([Vector2(0, TALL)])
	for i in 45:
		var x := WIDE * i / 44.0
		ground.append(Vector2(x, TALL - 34.0 + 5.0 * sin(x * 0.031) + 3.0 * sin(x * 0.083 + 1.0)))
	ground.append(Vector2(WIDE, TALL))
	c.draw_colored_polygon(ground, INK)

func _glow(at: Vector2, radius: float, tint: Color) -> void:
	for i in 9:
		var part := 1.0 - i / 9.0
		_canvas.draw_circle(at, radius * part, Color(tint, tint.a * 0.10))

func _rune(index: int, at: Vector2, side: float, tint: Color) -> void:
	var cell := RUNES.get_size() * 0.25
	_canvas.draw_texture_rect_region(RUNES, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), Rect2(Vector2(index % 4, (index / 4) % 4) * cell, cell), tint)

func _rune_ring(at: Vector2, radius: float, spin: float, tint: Color, count := 16, side := 26.0) -> void:
	for i in count:
		_rune(i * 5 + 3, at + Vector2.from_angle(TAU * i / count + spin) * radius, side, tint)
	_canvas.draw_arc(at, radius - side * 0.72, 0.0, TAU, 72, Color(tint, tint.a * 0.5), 1.4, true)
	_canvas.draw_arc(at, radius + side * 0.72, 0.0, TAU, 72, Color(tint, tint.a * 0.5), 1.4, true)

func _limb(points: Array, wide: float, tint: Color) -> void:
	for i in range(1, points.size()):
		_canvas.draw_line(points[i - 1], points[i], tint, wide, true)
	for point: Vector2 in points:
		_canvas.draw_circle(point, wide * 0.5, tint)

## Somebody in a hoodie, with the light of the ring behind them along the edge.
func _runner_shape(foot: Vector2, size: float, arm := Vector2.ZERO) -> void:
	for way: Vector2 in [Vector2(-2.2, -1.2), Vector2(2.2, -1.2), Vector2(0, -2.4)]:
		_runner_cut(foot + way, size, Color("#8d7be0"), arm)
	_runner_cut(foot, size, Color("#2b2360"), arm)

func _wizard_shape(at: Vector2, size: float) -> void:
	for way: Vector2 in [Vector2(-2.2, -1.2), Vector2(2.2, -1.2), Vector2(0, -2.4)]:
		_wizard_cut(at + way, size, Color("#9a74e0"))
	_wizard_cut(at, size, Color("#251443"))

## Seen from behind. Scale 1 is 150 high.
func _runner_cut(foot: Vector2, size: float, tint: Color, arm := Vector2.ZERO) -> void:
	var at := func(x: float, y: float) -> Vector2: return foot + Vector2(x, y) * size
	_limb([at.call(-10, -72), at.call(-14, -38), at.call(-15, -3)], 15.0 * size, tint)
	_limb([at.call(10, -72), at.call(14, -38), at.call(16, -3)], 15.0 * size, tint)
	_canvas.draw_colored_polygon([at.call(-20, -68), at.call(-25, -112), at.call(-13, -123), at.call(13, -123), at.call(25, -112), at.call(20, -68)], tint)
	_limb([at.call(-22, -112), at.call(-31, -88), at.call(-29, -66)], 11.0 * size, tint)
	if arm == Vector2.ZERO:
		_limb([at.call(22, -112), at.call(31, -88), at.call(29, -66)], 11.0 * size, tint)
	else:
		_limb([at.call(22, -112), at.call(22, -112) + arm * 0.5 * size, at.call(22, -112) + arm * size], 11.0 * size, tint)
	_canvas.draw_circle(at.call(0, -137), 14.5 * size, tint)
	_canvas.draw_colored_polygon([at.call(-15, -142), at.call(-9, -156), at.call(1, -152), at.call(8, -158), at.call(16, -141)], tint)

## The wizard, afloat with crossed legs.
func _wizard_cut(at: Vector2, size: float, tint: Color) -> void:
	var p := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * size
	_canvas.draw_colored_polygon([p.call(-58, 40), p.call(-40, 14), p.call(-30, -38), p.call(-14, -58), p.call(14, -58), p.call(30, -38), p.call(40, 14), p.call(58, 40), p.call(34, 54), p.call(0, 60), p.call(-34, 54)], tint)
	_canvas.draw_circle(p.call(0, -70), 15.0 * size, tint)
	_canvas.draw_colored_polygon([p.call(-31, -74), p.call(-17, -84), p.call(-10, -108), p.call(9, -137), p.call(11, -106), p.call(18, -84), p.call(31, -74)], tint)
	_canvas.draw_colored_polygon([p.call(-11, -64), p.call(11, -64), p.call(7, -22), p.call(0, 2), p.call(-7, -22)], tint.lerp(Color("#d9cdf5"), 0.55))

func _gazer_shape(at: Vector2, size: float, t: float, fade := 1.0) -> void:
	var dark := Color(0.09, 0.05, 0.17, fade)
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0 + sin(t * 1.4 + i) * 0.14)
		_canvas.draw_colored_polygon([at + way.orthogonal() * 8.0 * size, at + way * 36.0 * size, at - way.orthogonal() * 8.0 * size], dark)
	_canvas.draw_circle(at, 21.0 * size, dark)
	_canvas.draw_arc(at, 21.0 * size, 0, TAU, 32, Color(VIOLET, 0.55 * fade), 1.6, true)
	_canvas.draw_circle(at, 10.0 * size, Color(0.78, 0.5, 1.0, fade))
	_canvas.draw_circle(at + Vector2(-3, 0) * size, 4.4 * size, Color(0.05, 0.02, 0.1, fade))

func _fireball_shape(at: Vector2, size: float, t: float) -> void:
	_glow(at, 52.0 * size, Color(1.0, 0.45, 0.12, 0.9))
	for i in 12:
		var part := i / 12.0
		var back := Vector2(-part * 74.0 * size, sin(t * 21.0 - part * 9.0) * 7.0 * part * size)
		_canvas.draw_circle(at + back, (15.0 - 13.0 * part) * size, Color("#ff6a1e").lerp(Color("#ffd27a"), 1.0 - part) * Color(1, 1, 1, 0.75 * (1.0 - part)))
	_canvas.draw_circle(at, 13.0 * size, Color("#ffb347"))
	_canvas.draw_circle(at, 8.5 * size, Color("#7fdcff"))
	_canvas.draw_circle(at, 4.5 * size, Color.WHITE)

func _burst_shape(at: Vector2, t: float, size := 1.0) -> void:
	if t < 0.0 or t > 1.0:
		return
	_glow(at, 90.0 * size * (0.4 + 0.6 * t), Color(1.0, 0.55, 0.2, (1.0 - t) * 1.2))
	_canvas.draw_arc(at, 78.0 * size * sqrt(t), 0, TAU, 48, Color(BLUE, 1.0 - t), 3.0, true)
	for i in 16:
		var way := Vector2.from_angle(i * 2.39996)
		var far := (30.0 + 50.0 * fposmod(i * 0.618, 1.0)) * sqrt(t) * size
		_canvas.draw_circle(at + way * far + Vector2(0, 26.0 * t * t), 3.4 * (1.0 - t), Color(FIRE, 1.0 - t))

func _dormant(t: float) -> void:
	var middle := Vector2(WIDE * 0.5, TALL * 0.46)
	_rune_ring(middle, 138.0, t * 0.04, Color(0.45, 0.38, 0.62, 0.55 * _ease(0.0, 1.2, t)))
	_glow(middle, 120.0, Color(VIOLET, 0.5))
	_runner_shape(Vector2(middle.x, TALL - 32.0), 1.72)
	var beat := 0.5 + 0.5 * sin(t * 2.0)
	var neck := Vector2(middle.x, TALL - 32.0 - 124.0 * 1.72)
	_glow(neck, 26.0 + 14.0 * beat, Color(BLUE, 0.55 + 0.4 * beat))
	_seat_emblem(neck, 44.0, 0.35 + 0.35 * beat)

func _seat_emblem(at: Vector2, side: float, shade: float) -> void:
	_emblem.size = Vector2.ONE * side
	_emblem.position = at - Vector2.ONE * side * 0.5
	_emblem.dim(shade)

func _waking(t: float) -> void:
	var wizard := Vector2(WIDE * 0.29, TALL * 0.60 + sin(t * 1.2) * 5.0)
	var foot := Vector2(WIDE * 0.71, TALL - 32.0)
	var neck := foot + Vector2(0, -124.0 * 1.45)
	var flow := _ease(0.8, 2.6, t)
	var tone := VIOLET.lerp(BLUE, _ease(2.0, 4.0, t))
	_rune_ring(wizard, 122.0, t * 0.12, Color(VIOLET.lerp(tone, 0.5), 0.75), 14, 24.0)
	_glow(wizard, 128.0, Color(VIOLET, 0.8))
	_rune_ring(foot + Vector2(0, -88.0 * 1.45), 128.0, -t * 0.16, Color(tone, 0.85 * flow), 14, 24.0)
	_glow(neck, 120.0 * flow, Color(tone, 0.8))
	for line in 4:
		var points := PackedVector2Array()
		for i in 41:
			var part := i / 40.0
			if part > flow:
				break
			var at := (wizard + Vector2(20, -20)).lerp(neck, part)
			at.y += -46.0 * sin(part * PI) + sin(part * 11.0 - t * 5.0 + line * 1.7) * 11.0 * sin(part * PI)
			points.append(at)
		if points.size() > 1:
			_canvas.draw_polyline(points, Color(tone.lightened(0.25), 0.55), 2.4, true)
	_wizard_shape(wizard, 1.25)
	_canvas.draw_circle(wizard + Vector2(-6, -88), 1.8, BLUE.lightened(0.4))
	_canvas.draw_circle(wizard + Vector2(6, -88), 1.8, BLUE.lightened(0.4))
	_runner_shape(foot, 1.45)
	_seat_emblem(neck, lerpf(34.0, 78.0, _ease(2.0, 3.6, t)), lerpf(0.3, 1.0, _ease(1.8, 3.4, t)))
	var wave := fposmod(t - 3.4, 2.2) / 1.6
	if t > 3.4 and wave < 1.0:
		_canvas.draw_arc(neck, 40.0 + 260.0 * wave, 0, TAU, 72, Color(BLUE, 0.7 * (1.0 - wave)), 3.0, true)

func _throwing(t: float) -> void:
	var turn := fposmod(t, 2.4)
	var foot := Vector2(WIDE * 0.24, TALL - 32.0)
	var push := _ease(0.42, 0.58, turn) * (1.0 - _ease(1.0, 1.5, turn))
	var hand := foot + Vector2(22, -112) * 1.35 + Vector2(lerpf(20.0, 48.0, push), lerpf(26.0, -6.0, push)) * 1.35
	_runner_shape(foot, 1.35, Vector2(lerpf(20.0, 48.0, push), lerpf(26.0, -6.0, push)))
	_glow(foot + Vector2(0, -124.0 * 1.35), 24.0, Color(BLUE, 1.0))
	var goal := Vector2(WIDE * 0.70, TALL * 0.44 + sin(t * 2.0) * 6.0)
	var fly := clampf((turn - 0.55) / 0.55, 0.0, 1.0)
	if turn < 0.55:
		_glow(hand, 42.0 * _ease(0.0, 0.5, turn), Color(BLUE, 1.0))
		_canvas.draw_circle(hand, 6.0 * _ease(0.1, 0.5, turn), BLUE.lightened(0.5))
	if turn < 1.1:
		_gazer_shape(goal, 1.5, t)
	elif turn > 1.9:
		_gazer_shape(goal, 1.5 * _ease(1.9, 2.3, turn), t, _ease(1.9, 2.3, turn))
	if fly > 0.0 and fly < 1.0:
		_fireball_shape(hand.lerp(goal, fly), 1.15, t)
	_burst_shape(goal, (turn - 1.1) / 0.75, 1.25)
	# The mouse, with its left button.
	var mouse := Rect2(WIDE - 116.0, TALL * 0.5 - 62.0, 74.0, 112.0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#20153c")
	box.border_color = Color("#d9cdf5")
	box.set_border_width_all(3)
	box.set_corner_radius_all(35)
	_canvas.draw_style_box(box, mouse)
	var press := _ease(0.32, 0.44, turn) * (1.0 - _ease(0.7, 1.0, turn))
	var key := StyleBoxFlat.new()
	key.bg_color = Color("#3b2a68").lerp(BLUE, press)
	key.corner_radius_top_left = 31
	_canvas.draw_style_box(key, Rect2(mouse.position + Vector2(5, 5), Vector2(31, 42)))
	_canvas.draw_line(mouse.position + Vector2(37, 4), mouse.position + Vector2(37, 48), Color("#d9cdf5"), 2.0, true)
	_canvas.draw_line(mouse.position + Vector2(4, 48), mouse.position + Vector2(70, 48), Color("#d9cdf5"), 2.0, true)

func _write(at: Vector2, words: String, points: int, tint: Color, titled := false) -> void:
	var font := GameTheme.heading_font() if titled else GameTheme.strong_font()
	_canvas.draw_string(font, at - Vector2(300, 0), words, HORIZONTAL_ALIGNMENT_CENTER, 600, points, tint)

func _fighting(t: float) -> void:
	var foot := Vector2(WIDE * 0.16, TALL - 32.0)
	_runner_shape(foot, 1.25, Vector2(44, -4))
	_glow(foot + Vector2(0, -124.0 * 1.25), 22.0, Color(BLUE, 1.0))
	var hand := foot + Vector2(22 + 46, -116) * 1.25
	var orb := Vector2(WIDE * 0.86, TALL * 0.34)
	var filled := 0.0
	for i in 3:
		var start := 0.4 + i * 1.7
		var goal := Vector2(WIDE * (0.42 + 0.12 * i), TALL * [0.52, 0.30, 0.62][i] + sin(t * 2.0 + i) * 5.0)
		var fly := (t - start) / 0.5
		if fly < 1.0:
			_gazer_shape(goal, 1.05, t + i)
		if fly > 0.0 and fly < 1.0:
			_fireball_shape(hand.lerp(goal, fly), 0.9, t)
		_burst_shape(goal, (t - start - 0.5) / 0.7, 0.85)
		var home := clampf((t - start - 0.8) / 0.95, 0.0, 1.0)
		if home > 0.0 and home < 1.0:
			var eased := home * home * (3.0 - 2.0 * home)
			var at := goal.lerp(orb, eased) + Vector2(0, -50.0 * sin(eased * PI))
			_glow(at, 26.0, Color(VIOLET, 1.0))
			_write(at + Vector2(0, 7), "+16 XP", 21, Color("#efe6ff"))
		filled += home / 3.0
	_glow(orb, 86.0, Color(VIOLET, 0.35 + 0.65 * filled))
	_canvas.draw_arc(orb, 47.0, 0, TAU, 56, Color(VIOLET, 0.25), 8.0, true)
	_canvas.draw_arc(orb, 47.0, -PI * 0.5, -PI * 0.5 + TAU * filled * 0.8, 56, VIOLET, 8.0, true)
	_rune(5, orb, 58.0, Color(BLUE.lerp(Color.WHITE, 0.3), 0.6 + 0.4 * filled))

func _growing(t: float) -> void:
	var run := clampf(t / 5.2, 0.0, 1.0) * 2.6
	var level := 1 + int(run)
	var part := run - int(run)
	part = part * part * (3.0 - 2.0 * part)
	var middle := Vector2(WIDE * 0.5, TALL * 0.38)
	var fresh := clampf(1.0 - fposmod(run, 1.0) * 3.0, 0.0, 1.0) if level > 1 else 0.0
	_rune_ring(middle, 104.0, t * 0.15, Color(VIOLET.lerp(BLUE, fresh), 0.6 + 0.4 * fresh), 14, 23.0)
	_glow(middle, 100.0 + 50.0 * fresh, Color(VIOLET.lerp(BLUE, fresh), 0.8))
	_write(middle + Vector2(0, -30), "MAGIC MASTERY", 17, VIOLET.lightened(0.3))
	_write(middle + Vector2(0, 38 + 4.0 * fresh), str(level), int(74 + 18 * fresh), Color("#f6efff"), true)
	if fresh > 0.0:
		_canvas.draw_arc(middle, 70.0 + 150.0 * (1.0 - fresh), 0, TAU, 64, Color(BLUE, fresh), 3.0, true)
	var bar := Rect2(WIDE * 0.5 - 250.0, TALL * 0.79, 500.0, 18.0)
	var back := GameTheme.card(Color("#0a0618"), Color(VIOLET, 0.6), 9, 0, 0)
	_canvas.draw_style_box(back, bar)
	var fill := GameTheme.card(VIOLET.lerp(BLUE, part * 0.6), Color.TRANSPARENT, 7, 0, 0)
	if part > 0.03:
		_canvas.draw_style_box(fill, Rect2(bar.position + Vector2(3, 3), Vector2(494.0 * part, 12.0)))
	_glow(bar.position + Vector2(3 + 494.0 * part, 9), 22.0, Color(BLUE, 0.9))
	_canvas.draw_string(GameTheme.strong_font(), bar.position + Vector2(0, -8), "Mastery XP", HORIZONTAL_ALIGNMENT_LEFT, 200, 17, Color("#d9cdf5"))

func _unlocking(t: float) -> void:
	var line := TALL * 0.52
	var reached := 1.0 + 9.0 * _ease(0.9, 5.4, t)
	var seat := func(level: float) -> Vector2: return Vector2(76.0 + (level - 1.0) * (WIDE - 152.0) / 9.0, line + sin(level * 0.9) * 26.0)
	var before := PackedVector2Array()
	var after := PackedVector2Array()
	for i in 91:
		var level := 1.0 + i / 10.0
		if level <= reached:
			before.append(seat.call(level))
		if level >= reached - 0.1:
			after.append(seat.call(level))
	if after.size() > 1:
		_canvas.draw_polyline(after, Color(0.36, 0.28, 0.55), 4.0, true)
	if before.size() > 1:
		_canvas.draw_polyline(before, VIOLET.lerp(BLUE, 0.35), 5.0, true)
	for level in range(1, 11):
		var at: Vector2 = seat.call(level)
		var on := reached >= level - 0.02
		var pop := clampf(1.0 - absf(reached - level) * 2.2, 0.0, 1.0)
		var wide := (31.0 if level in [1, 10] else (24.0 if level == WIDE_BLAST else 18.0)) + 5.0 * pop
		if on:
			_glow(at, wide * 2.0, Color(BLUE if level == 1 else VIOLET, 0.8))
		_canvas.draw_circle(at, wide, Color("#1a1033") if on else Color("#120b22"))
		_canvas.draw_arc(at, wide, 0, TAU, 40, VIOLET.lerp(BLUE, 0.4) if on else Color(0.36, 0.28, 0.55), 2.4, true)
		if level == 1:
			_canvas.draw_texture_rect(_icons[0], Rect2(at - Vector2.ONE * (wide - 3.0), Vector2.ONE * (wide - 3.0) * 2.0), false)
		elif level == WIDE_BLAST:
			_canvas.draw_texture_rect(_icons[0], Rect2(at - Vector2.ONE * (wide - 3.0), Vector2.ONE * (wide - 3.0) * 2.0), false, Color.WHITE if on else Color(0.35, 0.32, 0.5))
			for i in 3 if on else 0:
				var part := fposmod(t * 0.6 + i / 3.0, 1.0)
				_canvas.draw_arc(at, wide + 34.0 * part, 0.0, TAU, 48, Color(FIRE, 0.8 * (1.0 - part)), 2.2, true)
		elif level == 10:
			_canvas.draw_texture_rect(_icons[-1], Rect2(at - Vector2.ONE * (wide - 3.0), Vector2.ONE * (wide - 3.0) * 2.0), false, Color.WHITE if on else Color(0.35, 0.32, 0.5))
		else:
			_rune(level * 3, at, wide * 1.35, Color(VIOLET, 0.85 if on else 0.35))
		_write(at + Vector2(0, wide + 24.0), str(level), 18, Color("#efe6ff") if on else Color(0.55, 0.48, 0.7))

func _astral(t: float) -> void:
	var middle := Vector2(WIDE * 0.5, TALL * 0.48)
	var open := _ease(0.0, 1.6, t)
	_glow(middle, 210.0 * open, Color(0.45, 0.35, 1.0, 1.0))
	_rune_ring(middle, 150.0, t * 0.08, Color(VIOLET, 0.8 * open), 20, 25.0)
	for i in 10:
		var turn := -PI * 0.5 + TAU * i / 10.0
		var on := t > 0.5 + i * 0.16
		OrnateFrame.stone(_canvas, middle + Vector2.from_angle(turn) * 116.0, 7.0 if on else 4.0, BLUE if on else Color("#3b3358"))
	var side := 176.0 * (0.92 + 0.08 * open) + 4.0 * sin(t * 1.6)
	_canvas.draw_texture_rect(_icons[-1], Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(1, 1, 1, open))
	# The key that does it.
	var press := 0.5 + 0.5 * sin(t * 3.2)
	var key := Rect2(Vector2(WIDE * 0.5 + 214.0, TALL * 0.48 - 27.0 + 3.0 * press), Vector2(54.0, 54.0))
	_canvas.draw_style_box(GameTheme.card(Color("#2a2150").lerp(Color("#3c3a86"), press), Color(BLUE, 0.5 + 0.5 * press), 9, 0, 0), key)
	_canvas.draw_string(GameTheme.strong_font(), key.position + Vector2(0.0, 37.0), "2", HORIZONTAL_ALIGNMENT_CENTER, 54.0, 29, Color("#efe6ff"))
