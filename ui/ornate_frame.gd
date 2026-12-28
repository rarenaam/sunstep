class_name OrnateFrame
extends PanelContainer
## A panel with gold line work: a thin inner frame with a cut stone in every
## corner and one on top.

const INSET := 9.0
const CUT := 15.0

var tint := GameTheme.HONEY
var crowned := true

func _draw() -> void:
	var a := Vector2.ONE * INSET
	var b := size - a
	var line := Color(tint, 0.42)
	# The frame leaves its corners open for the stones.
	draw_line(Vector2(a.x + CUT, a.y), Vector2(b.x - CUT, a.y), line, 1.0, true)
	draw_line(Vector2(a.x + CUT, b.y), Vector2(b.x - CUT, b.y), line, 1.0, true)
	draw_line(Vector2(a.x, a.y + CUT), Vector2(a.x, b.y - CUT), line, 1.0, true)
	draw_line(Vector2(b.x, a.y + CUT), Vector2(b.x, b.y - CUT), line, 1.0, true)
	var corners: Array[Vector2] = [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	for i in 4:
		var inward := Vector2(1.0 if i in [0, 3] else -1.0, 1.0 if i < 2 else -1.0)
		draw_arc(corners[i], CUT, i * PI * 0.5, (i + 1) * PI * 0.5, 14, line, 1.0, true)
		stone(self, corners[i] + inward * 4.5, 3.6, tint)
	if crowned:
		var top := Vector2(size.x * 0.5, 0.0)
		stone(self, top, 8.5, GameTheme.WELL)
		stone(self, top, 6.0, tint)
		stone(self, top, 2.6, Color("#fff3d3"))
		for side: float in [-1.0, 1.0]:
			stone(self, top + Vector2(side * 15.0, 0.0), 2.6, Color(tint, 0.8))

static func stone(on: CanvasItem, at: Vector2, reach: float, color: Color) -> void:
	on.draw_colored_polygon([at + Vector2(0, -reach), at + Vector2(reach, 0), at + Vector2(0, reach), at + Vector2(-reach, 0)], color)
