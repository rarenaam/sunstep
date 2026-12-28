class_name GameTheme
extends RefCounted
## One look for every menu and every part of the HUD: night blue glass, thin
## gold lines and two typefaces. Change the colors here and all of it follows.

const IVORY := Color("#f8eed6")
const MUTED := Color("#b4c3d3")
const HONEY := Color("#f3c877")
const MINT := Color("#8fdccb")
const EMBER := Color("#f0a184")
const SKY := Color("#8fcfff")
const PANEL := Color(0.055, 0.090, 0.150, 0.955)
const GLASS := Color(0.055, 0.090, 0.150, 0.74)
const EDGE := Color(0.88, 0.73, 0.44, 0.34)
## Cards inside a panel, and what lies deeper still.
const INSET := Color("#182740")
const INSET_EDGE := Color("#34496b")
const WELL := Color("#0b1424")
const KEY := Color("#2a3d5c")

const TITLES := preload("res://assets/fonts/Cinzel.ttf")
const _WORDS := preload("res://assets/fonts/AlegreyaSans-Medium.ttf")
const _STRONG := preload("res://assets/fonts/AlegreyaSans-Bold.ttf")

const CAPITALS_FROM := 21

static var _title_font: FontVariation
static var _body_font: FontVariation
static var _strong_font: FontVariation

static func card(fill: Color, edge: Color, radius: int, margin_x: float, margin_y: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = 20
	for kind in ["Label", "Button", "CheckButton"]:
		theme.set_color("font_color", kind, IVORY)
	for state in ["hover", "focus", "pressed", "hover_pressed"]:
		theme.set_color("font_%s_color" % state, "Button", Color.WHITE)
		theme.set_color("font_%s_color" % state, "CheckButton", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color(MUTED, 0.45))

	theme.set_stylebox("normal", "Button", card(INSET, INSET_EDGE, 7, 18, 10))
	theme.set_stylebox("hover", "Button", card(Color("#243a5c"), Color(HONEY, 0.65), 7, 18, 10))
	theme.set_stylebox("pressed", "Button", card(Color("#1d3050"), HONEY, 7, 18, 10))
	theme.set_stylebox("hover_pressed", "Button", card(Color("#28416a"), HONEY, 7, 18, 10))
	theme.set_stylebox("disabled", "Button", card(Color("#121d31"), Color("#22314a"), 7, 18, 10))
	var focus := card(Color.TRANSPARENT, Color(HONEY, 0.9), 7, 18, 10)
	theme.set_stylebox("focus", "Button", focus)

	theme.set_color("font_color", "LineEdit", IVORY)
	theme.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.55))
	theme.set_color("caret_color", "LineEdit", HONEY)
	theme.set_color("selection_color", "LineEdit", Color(HONEY, 0.35))
	theme.set_stylebox("normal", "LineEdit", card(WELL, INSET_EDGE, 7, 14, 9))
	theme.set_stylebox("focus", "LineEdit", focus)

	theme.set_stylebox("slider", "HSlider", card(WELL, INSET_EDGE, 4, 0, 3))
	theme.set_stylebox("grabber_area", "HSlider", card(Color("#c79a4b"), Color("#c79a4b"), 4, 0, 3))
	theme.set_stylebox("grabber_area_highlight", "HSlider", card(HONEY, HONEY, 4, 0, 3))
	theme.set_icon("grabber", "HSlider", _gem(20, HONEY))
	theme.set_icon("grabber_highlight", "HSlider", _gem(24, Color("#ffe2a6")))
	theme.set_icon("grabber_disabled", "HSlider", _gem(18, MUTED))

	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckButton", card(Color.TRANSPARENT, Color.TRANSPARENT, 7, 2, 4))
	theme.set_stylebox("focus", "CheckButton", card(Color.TRANSPARENT, Color(HONEY, 0.7), 7, 2, 4))
	theme.set_icon("checked", "CheckButton", _switch(true))
	theme.set_icon("unchecked", "CheckButton", _switch(false))
	theme.set_stylebox("scroll", "VScrollBar", card(Color(WELL, 0.6), Color.TRANSPARENT, 4, 4, 4))
	theme.set_stylebox("grabber", "VScrollBar", card(INSET_EDGE, Color.TRANSPARENT, 4, 4, 4))
	return theme

## Capitals with some air between them, for titles.
static func heading_font() -> Font:
	if _title_font == null:
		_title_font = FontVariation.new()
		_title_font.base_font = TITLES
		_title_font.fallbacks = [strong_font()]
		_title_font.variation_opentype = {_tag("wght"): 640}
		_title_font.spacing_glyph = 1
	return _title_font

static func body_font() -> Font:
	if _body_font == null:
		_body_font = _with_even_figures(_WORDS)
	return _body_font

static func strong_font() -> Font:
	if _strong_font == null:
		_strong_font = _with_even_figures(_STRONG)
	return _strong_font

## Figures of one height and width, so running numbers do not dance.
static func _with_even_figures(font: FontFile) -> FontVariation:
	var variation := FontVariation.new()
	variation.base_font = font
	variation.opentype_features = {_tag("lnum"): 1, _tag("tnum"): 1}
	return variation

static func _tag(name: String) -> int:
	return TextServerManager.get_primary_interface().name_to_tag(name)

## Every line of text comes from here. Display text gets capitals when it is
## large enough to carry them, and a strong weight when it is not.
static func text(value: String, points: int, tone: Color, display := false) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", tone)
	var heading := display and points >= CAPITALS_FROM
	label.add_theme_font_size_override("font_size", points if heading else points + 2)
	if display:
		label.add_theme_font_override("font", heading_font() if heading else strong_font())
	return label

## A key on the keyboard.
static func key(value: String, fill := KEY, tone := IVORY) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := card(fill, fill.lightened(0.28), 5, 8, 2)
	style.border_width_bottom = 3
	cap.add_theme_stylebox_override("panel", style)
	cap.custom_minimum_size.x = 30.0
	var words := text(value, 14, tone, true)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(words)
	return cap

## A cut stone, drawn once and used as the knob of every slider.
static func _gem(side: int, tint: Color) -> ImageTexture:
	return _paint(Vector2i(side, side), func(at: Vector2) -> Color:
		var p := (at - Vector2.ONE * side * 0.5).abs()
		var edge := side * 0.5 - 1.0 - (p.x + p.y)
		var tone := tint.lightened(0.35) if at.x + at.y < side else tint.darkened(0.12)
		if edge < 2.0:
			tone = Color("#5b3d14")
		return Color(tone, clampf(edge + 0.5, 0.0, 1.0)))

static func _switch(on: bool) -> ImageTexture:
	return _paint(Vector2i(50, 26), func(at: Vector2) -> Color:
		var inside := 12.0 - (at - Vector2(clampf(at.x, 13.0, 37.0), 13.0)).length()
		var tone := Color("#a97c33") if on else WELL
		if inside < 1.6:
			tone = HONEY if on else Color("#4a6189")
		var p := (at - Vector2(37.0 if on else 13.0, 13.0)).abs()
		var knob := 9.0 - (p.x + p.y)
		tone = tone.lerp(Color("#fff0c9") if on else MUTED, clampf(knob, 0.0, 1.0))
		return Color(tone, clampf(inside + 0.5, 0.0, 1.0)))

static func _paint(size: Vector2i, shade: Callable) -> ImageTexture:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			image.set_pixel(x, y, shade.call(Vector2(x + 0.5, y + 0.5)))
	return ImageTexture.create_from_image(image)
