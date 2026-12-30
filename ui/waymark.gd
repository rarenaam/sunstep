class_name Waymark
extends RefCounted
## A small sign on the screen above a place in the world, with its distance.
## Beyond the edge of the picture it turns into an arrow.

const EDGE := Vector2(54, 92)
const INK := Color(0.10, 0.06, 0.18, 0.9)

static func draw(canvas: Control, camera: Camera3D, at: Vector3, eye: Vector3, tint: Color, share := 1.0) -> void:
	var middle := canvas.size * 0.5
	var point := camera.unproject_position(at)
	var way := point - middle
	var behind := camera.is_position_behind(at)
	if behind:
		way = -way if way.length() > 1.0 else Vector2.DOWN
	var out := maxf(absf(way.x) / (middle.x - EDGE.x), absf(way.y) / (middle.y - EDGE.y))
	var beyond := behind or out > 1.0
	if beyond:
		point = middle + way / out
	tint.a *= share
	_diamond(canvas, point, 11.0, Color(INK, INK.a * share))
	_diamond(canvas, point, 7.0, tint)
	if beyond:
		var forward := way.normalized()
		var side := forward.orthogonal() * 6.0
		canvas.draw_colored_polygon([point + forward * 24.0, point + forward * 15.0 + side, point + forward * 15.0 - side], tint)
	var steps := "%d m" % roundi(eye.distance_to(at))
	var font := canvas.get_theme_default_font()
	canvas.draw_string_outline(font, point + Vector2(-40, 30), steps, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, 5, Color(INK, 0.8 * share))
	canvas.draw_string(font, point + Vector2(-40, 30), steps, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color(1.0, 1.0, 1.0, share))

static func _diamond(canvas: Control, at: Vector2, reach: float, tint: Color) -> void:
	canvas.draw_colored_polygon([at + Vector2(0, -reach * 1.3), at + Vector2(reach, 0), at + Vector2(0, reach * 1.3), at + Vector2(-reach, 0)], tint)
