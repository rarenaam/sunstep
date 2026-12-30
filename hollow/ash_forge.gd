class_name AshForge
extends RefCounted
## The shapes of the Ashborn, the other side at The Center: walking slag with a
## fire inside. They come out of the same forge as the Hollow, but where those
## are blades and eyes, these are blocks and fists.

const SLAG := Color("#3d3330")
const STONE := Color("#6b5750")
const CRUST := Color("#4c403c")

## A lump of stone with flat faces.
static func boulder(surface: SurfaceTool, at: Vector3, size: Vector3, tint: Color, light := 0.0, turn := 0.0, dent := 0.16) -> void:
	const ROWS := [Vector2(-0.96, 0.46), Vector2(-0.45, 0.92), Vector2(0.25, 1.0), Vector2(0.80, 0.62)]
	const SIDES := 7
	var rings := []
	for r in ROWS.size():
		var points := []
		for i in SIDES:
			var angle := i * TAU / SIDES + turn + r * 0.35
			var bump := 1.0 + dent * sin(i * 2.7 + r * 4.1 + turn * 5.0 + at.x * 3.0)
			points.append(at + Vector3(cos(angle) * ROWS[r].y * bump, ROWS[r].x, sin(angle) * ROWS[r].y * bump) * size)
		rings.append(points)
	var top := at + Vector3(0, size.y, 0)
	var foot := at - Vector3(0, size.y, 0)
	for i in SIDES:
		var next := (i + 1) % SIDES
		for r in ROWS.size() - 1:
			HollowForge._face(surface, rings[r][i], rings[r][next], rings[r + 1][i], tint, light)
			HollowForge._face(surface, rings[r][next], rings[r + 1][next], rings[r + 1][i], tint, light)
		HollowForge._face(surface, rings[-1][i], rings[-1][next], top, tint, light)
		HollowForge._face(surface, rings[0][next], rings[0][i], foot, tint, light)

## All feet, no neck. It runs straight at whatever it wants.
static func brute() -> ArrayMesh:
	var surface := HollowForge.begin()
	boulder(surface, Vector3(0, 1.02, 0.05), Vector3(0.58, 0.52, 0.48), SLAG)
	boulder(surface, Vector3(0, 1.36, 0.10), Vector3(0.70, 0.34, 0.46), STONE, 0.0, 0.5)
	# The furnace in its chest, behind bars of its own ribs.
	boulder(surface, Vector3(0, 0.98, -0.30), Vector3(0.27, 0.30, 0.18), SLAG, 1.5, 0.3, 0.05)
	for i in 3:
		HollowForge.blade(surface, [Vector3(-0.30, 0.80 + i * 0.17, -0.40), Vector3(0.0, 0.76 + i * 0.17, -0.55), Vector3(0.30, 0.80 + i * 0.17, -0.40)], 0.045, 0.04, Vector3.UP, CRUST)
	boulder(surface, Vector3(0, 1.62, -0.26), Vector3(0.21, 0.19, 0.22), CRUST, 0.0, 0.9)
	for side: float in [-1.0, 1.0]:
		boulder(surface, Vector3(side * 0.09, 1.62, -0.46), Vector3(0.035, 0.025, 0.03), SLAG, 2.2, 0.0, 0.0)
		HollowForge.splinter(surface, Transform3D(Basis(Vector3.BACK, side * -0.5), Vector3(side * 0.44, 1.62, 0.14)), Vector3(0.12, 0.44, 0.12), STONE)
		boulder(surface, Vector3(side * 0.25, 0.42, 0.04), Vector3(0.20, 0.30, 0.22), CRUST, 0.0, side)
		boulder(surface, Vector3(side * 0.27, 0.13, -0.05), Vector3(0.23, 0.14, 0.31), STONE, 0.0, side * 0.4)
	return surface.commit()

static func arm(size := 1.0) -> ArrayMesh:
	var surface := HollowForge.begin()
	boulder(surface, Vector3(0.02, -0.02, 0) * size, Vector3(0.21, 0.22, 0.21) * size, STONE, 0.0, 0.4)
	boulder(surface, Vector3(0.07, -0.36, 0.0) * size, Vector3(0.13, 0.26, 0.14) * size, SLAG, 0.0, 1.0)
	boulder(surface, Vector3(0.07, -0.60, -0.02) * size, Vector3(0.09, 0.09, 0.09) * size, SLAG, 1.1, 0.0, 0.0)
	boulder(surface, Vector3(0.08, -0.84, -0.06) * size, Vector3(0.23, 0.26, 0.25) * size, STONE, 0.0, 0.2)
	return surface.commit()

## Thin and tall, with a bowl of fire instead of a face.
static func slinger() -> ArrayMesh:
	var surface := HollowForge.begin()
	HollowForge.blade(surface, [Vector3(0, 0.05, 0.10), Vector3(0, 0.45, 0.02), Vector3(0, 0.95, 0.05), Vector3(0, 1.42, 0.02)], 0.30, 0.20, Vector3.RIGHT, SLAG)
	for side: float in [-1.0, 1.0]:
		HollowForge.blade(surface, [Vector3(side * 0.10, 1.05, 0.06), Vector3(side * 0.30, 0.70, 0.10), Vector3(side * 0.34, 0.30, 0.16), Vector3(side * 0.26, 0.02, 0.22)], 0.16, 0.06, Vector3(side, 0, 0.3), CRUST)
		HollowForge.blade(surface, [Vector3(side * 0.12, 1.30, 0.0), Vector3(side * 0.42, 1.42, 0.02), Vector3(side * 0.46, 1.78, -0.06), Vector3(side * 0.24, 2.06, -0.10)], 0.09, 0.07, Vector3(side, 0.4, 0), STONE)
		HollowForge.splinter(surface, Transform3D(Basis(Vector3.BACK, side * -0.7), Vector3(side * 0.24, 1.52, 0.04)), Vector3(0.07, 0.34, 0.07), STONE)
	boulder(surface, Vector3(0, 1.62, 0.0), Vector3(0.17, 0.20, 0.17), CRUST, 0.0, 0.6)
	boulder(surface, Vector3(0, 1.63, -0.13), Vector3(0.09, 0.12, 0.06), SLAG, 2.0, 0.0, 0.0)
	HollowForge.splinter(surface, Transform3D(Basis.IDENTITY, Vector3(0, 0.88, -0.17)), Vector3(0.07, 0.30, 0.05), SLAG, 1.4)
	return surface.commit()

## What it throws.
static func ember() -> ArrayMesh:
	var surface := HollowForge.begin()
	boulder(surface, Vector3.ZERO, Vector3(0.21, 0.21, 0.21), SLAG, 2.4, 0.2, 0.2)
	for i in 4:
		HollowForge.splinter(surface, Transform3D(Basis.from_euler(Vector3(1.2 + i, i * 1.6, 0.0)), Vector3(sin(i * 1.6), cos(i * 2.3), 0.6) * 0.13), Vector3(0.07, 0.22, 0.07), CRUST, 0.4)
	return surface.commit()

## A hill that got up.
static func warlord() -> ArrayMesh:
	var surface := HollowForge.begin()
	boulder(surface, Vector3(0, 1.75, 0.05), Vector3(0.92, 0.80, 0.72), SLAG, 0.0, 0.2)
	boulder(surface, Vector3(0, 2.36, 0.18), Vector3(1.22, 0.52, 0.76), STONE, 0.0, 0.7)
	boulder(surface, Vector3(0, 1.72, -0.50), Vector3(0.44, 0.48, 0.26), SLAG, 1.6, 0.3, 0.06)
	for i in 4:
		HollowForge.blade(surface, [Vector3(-0.52, 1.40 + i * 0.22, -0.62), Vector3(0.0, 1.34 + i * 0.22, -0.88), Vector3(0.52, 1.40 + i * 0.22, -0.62)], 0.06, 0.06, Vector3.UP, CRUST)
	boulder(surface, Vector3(0, 2.78, -0.42), Vector3(0.32, 0.29, 0.34), CRUST, 0.0, 0.9)
	for side: float in [-1.0, 1.0]:
		boulder(surface, Vector3(side * 0.14, 2.80, -0.72), Vector3(0.055, 0.035, 0.04), SLAG, 2.4, 0.0, 0.0)
		HollowForge.blade(surface, [Vector3(side * 0.22, 2.94, -0.36), Vector3(side * 0.56, 3.12, -0.40), Vector3(side * 0.74, 3.42, -0.62), Vector3(side * 0.66, 3.74, -0.90)], 0.15, 0.13, Vector3(side, 0, 0), STONE)
		for k in 3:
			HollowForge.splinter(surface, Transform3D(Basis(Vector3.BACK, side * (-0.35 - k * 0.25)), Vector3(side * (0.42 + k * 0.30), 2.82 - k * 0.12, 0.30)), Vector3(0.16, 0.70 - k * 0.12, 0.16), STONE if k != 1 else CRUST, 0.0)
		boulder(surface, Vector3(side * 0.42, 0.74, 0.05), Vector3(0.33, 0.48, 0.36), CRUST, 0.0, side)
		boulder(surface, Vector3(side * 0.45, 0.22, -0.08), Vector3(0.39, 0.23, 0.52), STONE, 0.0, side * 0.4)
	return surface.commit()
