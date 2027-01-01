class_name ValleyGround
extends Node3D
## Heights, outlines and water of the floating archipelago. Everything placed in
## the world asks this class where the ground is.

const PLAZA := Vector2(-5.4, 10.1)
const BRIDGE_Z := -3.4
## Trail School keeps its own coordinates. This is where its origin sits.
const DAWN_ORIGIN := Vector3(-108.0, 5.0, 54.0)
const FALL_LIMIT := -15.0
## The spring of Essence in the middle of Wellspring.
const WELL := Vector2(128.0, 40.0)
## The middle of Gale Meadow, the island of the training circuit.
const GALE := Vector2(-116.0, 101.0)

## The brook springs under the highland cliff and leaves over the south edge.
const BROOK_HEAD := -34.0
const BROOK_LEVEL := -0.91
const HIGHLAND := 13.0
const CLIFF_Z := -34.0
const TARN_LEVEL := 12.55
const DAWN_LEVEL := DAWN_ORIGIN.y - 0.42
## Smaller water: x, half width and z per point, all at one level.
const STREAMS := [
	{"level": TARN_LEVEL, "points": [Vector3(16.6, 4.1, -43.6), Vector3(14.8, 1.7, -39.5), Vector3(14.4, 1.5, -36.4)]},
	{"level": TARN_LEVEL, "points": [Vector3(16.6, 4.1, -43.6), Vector3(12.6, 1.6, -48.0), Vector3(11.4, 1.6, -54.0)]},
	{"level": DAWN_LEVEL, "points": [Vector3(-99.4, 2.9, 30.5), Vector3(-98.0, 1.7, 37.0), Vector3(-99.6, 1.6, 45.0),
		Vector3(-97.2, 1.7, 53.0), Vector3(-98.4, 1.8, 61.0), Vector3(-97.4, 1.9, 72.0)]}
]
const TRAILS := [
	[Vector2(-13, 32), Vector2(-8, 24), Vector2(-5.4, 10.1), Vector2(-4.3, 3.0), Vector2(1.0, -2.6), Vector2(7.5, -3.4)],
	[Vector2(24, -3.4), Vector2(31, -3.5), Vector2(39, -7.5), Vector2(47, -16.6), Vector2(51, -22.0)],
	[Vector2(-5.4, 10.1), Vector2(-11.6, 5.4), Vector2(-13.2, -3), Vector2(-14.4, -12),
		Vector2(-10.6, -21), Vector2(-11.6, -29), Vector2(-5.5, -37), Vector2(4.0, -41.5), Vector2(9.6, -41.0)],
	[Vector2(-13.2, -3.0), Vector2(-22.0, -2.0), Vector2(-29.6, -7.2), Vector2(-29.7, -11.5),
		Vector2(-35.5, -18.5), Vector2(-42.0, -25.0), Vector2(-41.6, -27.2), Vector2(-46.5, -29.2), Vector2(-48.0, -29.6),
		Vector2(-47.6, -38.6), Vector2(-47.3, -42.8)],
	[Vector2(-17.2, 16.6), Vector2(-13, 13.4), Vector2(-5.4, 10.1)],
	[Vector2(40, -8), Vector2(48, 5), Vector2(50.7, 9), Vector2(50.7, 20), Vector2(50, 30)],
	[Vector2(31.0, -3.5), Vector2(32.4, 6.6), Vector2(31.8, 14.7), Vector2(33.9, 22.0), Vector2(43.6, 29.8), Vector2(50, 30)],
	[Vector2(-5.4, 10.1), Vector2(-1.6, 16.3), Vector2(6.7, 21.6), Vector2(16.5, 22.0)],
	[Vector2(-3.6, 0.6), Vector2(0.4, -8.0), Vector2(1.7, -13.0), Vector2(5.2, -13.9), Vector2(6.8, -16.2), Vector2(6.3, -19.8)],
	# Dawn Isle
	[Vector2(-116.5, 63.0), Vector2(-118.2, 54.8), Vector2(-122.2, 44.0), Vector2(-127.1, 41.4)],
	[Vector2(-118.2, 54.8), Vector2(-111.6, 48.0), Vector2(-110.8, 41.6)],
	[Vector2(-110.8, 37.0), Vector2(-110.8, 31.0)],
	[Vector2(-116.5, 63.0), Vector2(-117.0, 66.4)],
	# Gale Meadow
	[Vector2(-119.2, 80.6), Vector2(-124.0, 86.0), Vector2(-127.6, 90.0), Vector2(-128.2, 97.2), Vector2(-126.1, 104.5), Vector2(-117.0, 113.4), Vector2(-109.6, 112.0)],
	[Vector2(-119.2, 80.6), Vector2(-112.0, 86.0), Vector2(-109.3, 91.5), Vector2(-109.3, 102.5), Vector2(-109.6, 112.0)],
	# Wellspring
	[Vector2(150.0, 43.6), Vector2(141.0, 42.6), Vector2(132.4, 40.8)],
	[Vector2(124.0, 38.6), Vector2(114.0, 35.4), Vector2(103.4, 33.6)],
	[Vector2(129.8, 36.0), Vector2(131.6, 30.0), Vector2(131.0, 22.0)],
	[Vector2(126.2, 44.2), Vector2(123.6, 50.0), Vector2(122.4, 57.0)]
]
const LAND := preload("res://shaders/ground.gdshader")
const WALKABLE := ["willow", "forest", "ridge", "dawn", "anchor", "wellspring", "gale"]
const FAR_OFF := 30.0

static var _isles: Array[SkyIsle] = []
## The pieces of land of the missions, far to the west. See MissionPlan. They
## come and go while the game runs.
static var drifting: Array[SkyIsle] = []

## The islands in WALKABLE can be walked. The others frame the view.
static func isles() -> Array[SkyIsle]:
	if _isles.is_empty():
		_isles = [
			SkyIsle.new("willow", Vector2(14, -4), [43, 53, 53, 47, 45, 44, 46, 43, 37, 38, 42, 48, 48, 45, 43, 44], 0.0, 30.0, 0.9),
			SkyIsle.new("forest", Vector2(-41.5, -18.5), [13, 16, 18.5, 16, 14, 14, 14.5, 14, 14, 14, 14, 14.5, 12.5, 12, 13, 13], 2.4, 19.0, 0.8),
			SkyIsle.new("ridge", Vector2(-47, -46.5), [11.5, 12, 11, 10, 9.6, 10.5, 11.5, 12, 11, 12, 12.5, 11], 3.4, 20.0, 0.8),
			SkyIsle.new("dawn", Vector2(-115, 40), [23.5, 25, 28, 29.5, 28, 27, 26, 23, 21, 22, 25, 29, 27, 26, 25, 23], DAWN_ORIGIN.y, 24.0, 0.8),
			SkyIsle.new("islet_a", Vector2(-37, 25), [6.2, 5.1, 6.6, 5.4, 6.0], -3.0, 9.0, 1.1),
			SkyIsle.new("islet_b", Vector2(-63, 6), [5.0, 5.9, 4.6, 5.6, 5.1], 6.5, 9.0, 1.1),
			SkyIsle.new("islet_c", Vector2(-68, 38), [4.3, 3.6, 4.6, 3.9], 1.0, 7.0, 1.1),
			SkyIsle.new("anchor", Vector2(-14, -66), [8.0, 9.4, 7.7, 8.8, 7.5], 17.0, 14.0, 0.8),
			SkyIsle.new("islet_e", Vector2(70, -34), [6.7, 5.7, 7.0, 6.0, 6.5], 11.0, 12.0, 1.2),
			SkyIsle.new("islet_f", Vector2(75, 14), [5.4, 4.6, 5.6, 4.9], 3.0, 9.0, 1.2),
			SkyIsle.new("islet_g", Vector2(-4, 61), [6.8, 5.6, 7.1, 6.2, 5.8], -7.0, 11.0, 1.2),
			SkyIsle.new("islet_h", Vector2(-93, 10), [5.1, 4.4, 5.6, 4.6], 12.0, 9.0, 1.2),
			SkyIsle.new("islet_i", Vector2(-147, 25), [6.2, 7.2, 5.8, 6.7], 14.0, 12.0, 1.2),
			SkyIsle.new("far_a", Vector2(118, -78), [21, 17, 22, 18, 20], 15.0, 30.0, 2.4),
			SkyIsle.new("far_b", Vector2(20, -140), [23, 19, 25, 20, 18], 24.0, 34.0, 2.4),
			SkyIsle.new("far_c", Vector2(66, 118), [18, 15, 19, 16], -9.0, 26.0, 2.4),
			SkyIsle.new("far_d", Vector2(-190, -46), [19, 22, 17, 20, 18], 22.0, 30.0, 2.4),
			SkyIsle.new("far_e", Vector2(-108, -108), [15, 18, 14, 17], 7.0, 24.0, 2.4),
			SkyIsle.new("wellspring", WELL, [28, 30, 27, 25, 28, 31, 29, 26, 27, 30, 28, 25, 26, 29], 4.0, 25.0, 0.9),
			SkyIsle.new("gale", GALE, [21.5, 22.5, 24, 23, 22, 23.5, 24.5, 23, 21.5, 23, 22, 21, 22.5, 22], 6.0, 21.0, 0.8),
			SkyIsle.new(BeyondLayout.ID, BeyondLayout.CENTER, BeyondLayout.OUTLINE, BeyondLayout.LIFT, BeyondLayout.DEPTH, 0.55),
		]
	return _isles

func build(wellspring: EssenceLand) -> void:
	var finish := Surfaces.finish(LAND)
	for isle in isles():
		if isle.id == BeyondLayout.ID:
			# It belongs to another place. See TheBeyond.
			continue
		isle.build(self, wellspring.ground if isle.id == "wellspring" else finish)

static func find_isle(id: String) -> SkyIsle:
	for candidate in isles():
		if candidate.id == id:
			return candidate
	return null

static func isle_at(point: Vector2) -> SkyIsle:
	if HomeLayout.holds(point):
		return HomeLayout.land()
	if NightLayout.holds(point):
		return NightLayout.land()
	if CenterLayout.holds(point):
		return CenterLayout.land()
	var nearest: SkyIsle
	var best := -INF
	for isle in drifting if point.x < Drift.WEST and not drifting.is_empty() else isles():
		var margin := isle.margin(point)
		if margin > best:
			best = margin
			nearest = isle
			if margin > 0.0:
				break
	return nearest

## Whether somebody can walk here. The small islands in the distance only frame the view.
static func reachable(point: Vector2) -> bool:
	var isle := isle_at(point)
	return isle != null and (isle.id in WALKABLE or isle in drifting)

## Distance to the nearest cliff edge, negative above open sky.
static func edge_margin(point: Vector2) -> float:
	return isle_at(point).margin(point)

static func river_center(z: float) -> float:
	return 17.4 + sin((z + 2.0) * 0.051) * 5.2 + sin((z - 4.0) * 0.106) * 2.35

static func river_width(z: float) -> float:
	# A round plunge pool below the waterfall.
	return 5.2 + cos(z * 0.082) * 0.72 + 2.2 * exp(-pow((z + 30.5) / 3.6, 2.0))

static func river_edge(x: float, z: float) -> float:
	if HomeLayout.holds(Vector2(x, z)) or NightLayout.holds(Vector2(x, z)) or CenterLayout.holds(Vector2(x, z)):
		return FAR_OFF
	if x > 700.0:
		return BeyondLayout.pool_edge(BeyondLayout.local(Vector2(x, z)))
	var edge := 99.0
	if x > -12.0 and x < 62.0:
		edge = brook_edge(x, z)
	for stream: Dictionary in STREAMS:
		edge = minf(edge, stream_edge(stream, x, z))
	return edge

static func brook_edge(x: float, z: float) -> float:
	return absf(x - river_center(z)) - river_width(z) + maxf(0.0, BROOK_HEAD - z) * 2.0

static func stream_edge(stream: Dictionary, x: float, z: float) -> float:
	var points: Array = stream.points
	if absf(x - points[0].x) > 30.0 or absf(z - points[0].z) > 55.0:
		return 99.0
	var at := Vector2(x, z)
	var edge := 99.0
	for i in points.size() - 1:
		var a := Vector2(points[i].x, points[i].z)
		var b := Vector2(points[i + 1].x, points[i + 1].z)
		var t := clampf((at - a).dot(b - a) / a.distance_squared_to(b), 0.0, 1.0)
		edge = minf(edge, at.distance_to(a.lerp(b, t)) - lerpf(points[i].y, points[i + 1].y, t))
	return edge

static func height(x: float, z: float) -> float:
	return height_on(isle_at(Vector2(x, z)), x, z)

static func height_on(isle: SkyIsle, x: float, z: float) -> float:
	var point := Vector2(x, z)
	if isle.id == HomeLayout.ID:
		return isle.lift
	if isle.id == NightLayout.ID:
		return isle.lift + NightLayout.ground(point - NightLayout.CENTER)
	if isle.id == CenterLayout.ID:
		return CenterLayout.LIFT
	if isle.id == Drift.ID:
		return Drift.height(isle, point) - (1.0 - smoothstep(0.0, 1.5, isle.margin(point))) * 0.34
	if isle.id == BeyondLayout.ID:
		return BeyondLayout.height(point) - (1.0 - smoothstep(0.0, 1.5, isle.margin(point))) * 0.34
	var waves := 0.39 + 0.64 * sin(x * 0.098 - z * 0.041) + 0.42 * cos(z * 0.111 + x * 0.048)
	var base := waves
	match isle.id:
		"willow":
			base = _willow(point, waves, isle.margin(point))
		"forest", "ridge":
			base += _hill(point, Vector2(-41, -48), 19.0, 7.4) + isle.lift
		"dawn":
			base = _dawn(point, waves)
		"anchor":
			base = isle.lift + waves * 0.12 + 1.1 * smoothstep(0.4, 4.2, isle.margin(point))
		"wellspring":
			# The well lies on a rise, so its water finds a way to the edge.
			var away := point.distance_to(WELL)
			base = isle.lift + waves * 0.42 * smoothstep(4.0, 11.0, away) + 1.3 * (1.0 - smoothstep(5.0, 25.0, away))
		"gale":
			# Level enough for a clean run-up.
			base = isle.lift + waves * 0.18
		_:
			var middle := 1.0 - clampf(point.distance_to(isle.center) / isle.reach, 0.0, 1.0)
			base = isle.lift + waves * 0.4 + middle * middle * isle.reach * 0.22
	# The turf rolls over the edge.
	return base - (1.0 - smoothstep(0.0, 1.5, isle.margin(point))) * 0.34

## How much deeper the middle of the brook is than its shallows, and the pool
## below the waterfall once more: deep enough to dive.
static func _hollow_out(edge: float) -> float:
	return 1.45 * smoothstep(-1.9, -4.9, edge) + 0.95 * smoothstep(-5.2, -7.3, edge)

static func _willow(point: Vector2, waves: float, margin: float) -> float:
	var x := point.x
	var z := point.y
	var base := waves + _hill(point, Vector2(53, 32), 16.0, 4.8) + _hill(point, Vector2(50, -26), 13.0, 5.2)
	base += _hill(point, Vector2(2, 35), 9.0, 2.6)
	base = lerpf(base, 0.27, 1.0 - smoothstep(5.3, 11.6, point.distance_to(PLAZA)))
	var bridge_sides := 1.0 - smoothstep(2.4, 8.0, absf(z - BRIDGE_Z))
	var abutment := 1.0 - smoothstep(1.3, 3.5, absf(absf(x - river_center(BRIDGE_Z)) - 9.0))
	base = lerpf(base, 0.30, bridge_sides * abutment * 0.95)
	var meadow := base
	var brook := brook_edge(x, z)
	base = lerpf(-2.16 + 0.16 * sin(z * 0.33), base, smoothstep(-4.25, 4.0, brook)) - _hollow_out(brook) * smoothstep(1.5, 9.0, margin)

	var share := highland_share(point)
	if share.x <= 0.0:
		return base
	var high := share.y + lerpf(meadow, waves * 0.28, smoothstep(0.0, 4.0, share.y))
	for stream: Dictionary in STREAMS.slice(0, 2):
		high = lerpf(TARN_LEVEL - 0.75, high, smoothstep(-1.5, 1.0, stream_edge(stream, x, z)))
	high -= 1.75 * smoothstep(-1.1, -3.3, stream_edge(STREAMS[0], x, z))
	return lerpf(base, high, share.x)

## The northern highland: a grassy ramp in the west that ends in a cliff over the
## brook. Returns how much of it applies here and its height.
static func highland_share(point: Vector2) -> Vector2:
	var x := point.x
	var z := point.y
	var climb := clampf((-z - 5.0) / 30.0, 0.0, 1.0)
	var ramp := HIGHLAND * lerpf(climb, smoothstep(0.0, 1.0, climb), 0.5)
	var side := -3.2 + 1.2 * sin(z * 0.41)
	var west := 1.0 - smoothstep(side, side + 2.4, x)
	var front := CLIFF_Z + 1.3 * sin(x * 0.35)
	var north := (1.0 - smoothstep(front - 2.6, front, z)) * (1.0 - smoothstep(29.0, 52.0, x))
	if north >= west:
		return Vector2(north, HIGHLAND)
	return Vector2(west, ramp)

static func _dawn(point: Vector2, waves: float) -> float:
	var local := point - Vector2(DAWN_ORIGIN.x, DAWN_ORIGIN.z)
	var base := waves * 0.75 + _hill(local, Vector2(7.5, -34.0), 8.5, 4.7) + _hill(local, Vector2(-29.0, -9.0), 6.0, 2.9)
	base = lerpf(base, 0.24, course_weight(local.x, local.y))
	base += DAWN_ORIGIN.y
	return lerpf(DAWN_LEVEL - 0.75, base, smoothstep(-1.5, 1.6, stream_edge(STREAMS[2], point.x, point.y)))

## The level training field, in Trail School coordinates.
static func course_weight(x: float, z: float) -> float:
	var a := smoothstep(-27.5, -22.5, x) * (1.0 - smoothstep(1.0, 7.0, x))
	var b := smoothstep(-39.0, -35.0, z) * (1.0 - smoothstep(11.0, 16.0, z))
	return a * b

static func _hill(point: Vector2, center: Vector2, radius: float, elevation: float) -> float:
	return exp(-point.distance_squared_to(center) / (radius * radius)) * elevation

static func trail_distance(point: Vector2) -> float:
	var nearest := 9999.0
	for route in TRAILS:
		if absf(point.x - route[0].x) > 60.0:
			continue
		for i in range(1, route.size()):
			var endpoint: Vector2 = Geometry2D.get_closest_point_to_segment(point, route[i - 1], route[i])
			nearest = minf(nearest, endpoint.distance_squared_to(point))
	return sqrt(nearest)

static func vegetation_allowed(point: Vector2, clearance: float) -> bool:
	if edge_margin(point) < 0.45 + clearance * 0.55:
		return false
	if course_weight(point.x - DAWN_ORIGIN.x, point.y - DAWN_ORIGIN.z) > 0.72:
		return false
	if point.distance_to(PLAZA) < 6.1 + clearance:
		return false
	if river_edge(point.x, point.y) < clearance * 0.25 - 0.7:
		return false
	if trail_distance(point) < 1.55 + clearance:
		return false
	return absf(height(point.x + 0.5, point.y) - height(point.x - 0.5, point.y)) < 0.85 \
		and absf(height(point.x, point.y + 0.5) - height(point.x, point.y - 0.5)) < 0.85

## What covers the ground here: meters to the edge of the nearest path and of the
## water, both negative inside, meters to the cliff edge, and how much paving
## the path has left.
static func cover_on(isle: SkyIsle, x: float, z: float) -> Color:
	var point := Vector2(x, z)
	if isle.id == BeyondLayout.ID:
		return BeyondLayout.cover(isle, point)
	if isle.id == Drift.ID:
		return Drift.cover(isle, point)
	var margin := isle.margin(point)
	if not isle.id in WALKABLE:
		return Color(FAR_OFF, clampf(river_edge(x, z), -FAR_OFF, FAR_OFF), margin, 0.0)
	var path := trail_distance(point) + sin(x * 1.7 + z * 0.8) * 0.19 - 1.6
	var village := point.distance_to(PLAZA)
	path = minf(path, village - 4.9)
	var paving := lerpf(0.42, 1.0, 1.0 - smoothstep(15.0, 34.0, village))
	return Color(minf(path, FAR_OFF), clampf(river_edge(x, z), -FAR_OFF, FAR_OFF), margin, paving)

## The green of the turf. Paths, sand and rock come from the shader.
static func tint_on(isle: SkyIsle, x: float, z: float) -> Color:
	if isle.id == BeyondLayout.ID:
		return BeyondLayout.tint(isle, Vector2(x, z))
	if isle.id == Drift.ID:
		return Drift.tint(isle, Vector2(x, z))
	var variation := 0.5 + 0.23 * sin(x * 0.27 + z * 0.16) + 0.17 * cos(z * 0.43 - x * 0.27)
	var grass := Color("#5d7b44").lerp(Color("#8b9852"), variation)
	var patches := smoothstep(0.26, 0.86, 0.50 + sin(x * 0.12 - z * 0.18) * 0.36)
	grass = grass.lerp(Color("#567b56"), patches * 0.40)
	if isle.id == "forest" or isle.id == "ridge":
		grass = grass.lerp(Color("#4a6848"), 0.45)
	# Sunlit turf along the edges draws the outline of each island.
	return grass.lerp(Color("#a6aa66"), (1.0 - smoothstep(0.3, 3.2, isle.margin(Vector2(x, z)))) * 0.50)
