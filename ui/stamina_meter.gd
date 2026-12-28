class_name StaminaMeter
extends Control

var target := 1.0
var shown := 1.0
var exhausted := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(214.0, 9.0)

func _process(delta: float) -> void:
	if not is_equal_approx(shown, target):
		shown = move_toward(shown, target, delta * 2.2)
		queue_redraw()

func update_value(value: float, empty: bool) -> void:
	target = value
	exhausted = empty
	queue_redraw()

func _draw() -> void:
	var segment := (size.x - 12.0) * 0.25
	var tint := Color("#ef997b") if exhausted else GameTheme.HONEY
	for index in 4:
		var x := index * (segment + 4.0)
		_draw_bar(x, segment, Color("#294a42"))
		var fill := segment * clampf(shown * 4.0 - index, 0.0, 1.0)
		_draw_bar(x, fill, tint)

func _draw_bar(x: float, width: float, tint: Color) -> void:
	if width < 0.8:
		return
	var radius := minf(4.0, width * 0.5)
	draw_rect(Rect2(x + radius, 0.0, maxf(0.0, width - radius * 2.0), 8.0), tint)
	draw_circle(Vector2(x + radius, 4), radius, tint, true, -1.0, true)
	draw_circle(Vector2(x + width - radius, 4), radius, tint, true, -1.0, true)
