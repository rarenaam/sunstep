class_name OrnateRule
extends Control
## A dividing line that fades out to both sides, with a stone in the middle.

var tint := GameTheme.HONEY
var strength := 0.55

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 12.0
	resized.connect(queue_redraw)

func _draw() -> void:
	var y := size.y * 0.5
	var middle := size.x * 0.5
	for side: float in [-1.0, 1.0]:
		var near := Vector2(middle + side * 12.0, y)
		var far := Vector2(middle + side * middle, y)
		draw_polyline_colors([near, near.lerp(far, 0.5), far], [Color(tint, strength), Color(tint, strength * 0.6), Color(tint, 0.0)], 1.0, true)
	OrnateFrame.stone(self, Vector2(middle, y), 4.0, Color(tint, minf(1.0, strength * 1.5)))
