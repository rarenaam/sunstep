class_name WaterMap
## Where there is water, and how high it stands. Whoever wades, swims or looks
## from below asks here.

const NONE := -INF
## Below the bed somebody hangs under an island instead of in its water.
const BED := 0.6

## The level of the water at a place, or NONE on dry land.
static func level(at: Vector2) -> float:
	if HomeLayout.holds(at) or NightLayout.holds(at) or CenterLayout.holds(at) or at.x < Drift.WEST:
		return NONE
	if at.x > 700.0:
		var p := BeyondLayout.local(at)
		if p.length() > 40.0 or BeyondLayout.pool_edge(p) > 0.3 or ValleyGround.edge_margin(at) < 0.0:
			return NONE
		return BeyondLayout.WATER
	# The cliff above the plunge pool has water of its own.
	if at.x > -12.0 and at.x < 62.0 and at.y > ValleyGround.BROOK_HEAD - 0.6 and ValleyGround.brook_edge(at.x, at.y) < 1.2:
		return ValleyGround.BROOK_LEVEL if ValleyGround.edge_margin(at) > 0.0 else NONE
	for stream: Dictionary in ValleyGround.STREAMS:
		if ValleyGround.stream_edge(stream, at.x, at.y) < 0.6:
			return stream.level if ValleyGround.edge_margin(at) > 0.0 else NONE
	return NONE

## How far below the surface a point is. 0 in the open air.
static func depth(at: Vector3) -> float:
	var flat := Vector2(at.x, at.z)
	var top := level(flat)
	if top <= at.y:
		return 0.0
	return top - at.y if at.y > ValleyGround.height(at.x, at.z) - BED else 0.0

## How deep the water itself is here.
static func column(at: Vector2) -> float:
	var top := level(at)
	return maxf(0.0, top - ValleyGround.height(at.x, at.y)) if top > NONE else 0.0
