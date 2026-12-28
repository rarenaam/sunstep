class_name GameTheme
extends RefCounted

const IVORY := Color("#fff1cc")
const MUTED := Color("#c2d9bf")
const HONEY := Color("#ffca70")
const MINT := Color("#92dfbd")
const PANEL := Color(0.080, 0.178, 0.164, 0.95)
const EDGE := Color(0.63, 0.80, 0.65, 0.30)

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
	var text := SystemFont.new()
	text.font_names = PackedStringArray(["Segoe UI Variable", "Segoe UI", "Noto Sans"])
	theme.default_font = text
	theme.default_font_size = 19
	theme.set_color("font_color", "Label", IVORY)
	theme.set_color("font_color", "Button", IVORY)
	theme.set_color("font_hover_color", "Button", IVORY)
	theme.set_color("font_focus_color", "Button", IVORY)
	theme.set_color("font_pressed_color", "Button", IVORY)
	theme.set_color("font_color", "CheckButton", MUTED)

	var normal := card(Color("#284b43"), Color("#446b5b"), 11, 16, 11)
	var hover := card(Color("#3a6856"), Color("#84af89"), 11, 16, 11)
	var down := card(Color("#31594c"), HONEY, 11, 16, 11)
	var focus := card(Color.TRANSPARENT, MINT, 11, 16, 11)
	focus.set_border_width_all(2)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", down)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_color("font_disabled_color", "Button", Color(MUTED, 0.5))
	theme.set_stylebox("disabled", "Button", card(Color("#20392f"), Color("#33513f"), 11, 16, 11))
	theme.set_color("font_color", "LineEdit", IVORY)
	theme.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.55))
	theme.set_color("caret_color", "LineEdit", HONEY)
	theme.set_stylebox("normal", "LineEdit", card(Color("#12271f"), Color("#446b5b"), 11, 14, 9))
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_stylebox("slider", "HSlider", card(Color("#19342f"), Color("#466858"), 6, 0, 4))
	theme.set_stylebox("grabber_area", "HSlider", card(Color("#6db890"), Color("#6db890"), 6, 0, 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", card(MINT, MINT, 6, 0, 4))
	return theme

static func heading_font() -> SystemFont:
	var display := SystemFont.new()
	display.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Variable", "Noto Sans"])
	display.font_weight = 650
	return display
