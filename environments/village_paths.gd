class_name VillagePaths
extends RefCounted
## Where people walk in Willow Run and at Trail School: spots on the paths and
## which of them are connected. No two connected spots have anything between
## them. tools/update_15_folk_test.gd walks every connection.

const SPOTS := {
	&"plaza": Vector2(-5.4, 10.1), &"plaza_west": Vector2(-8.8, 10.4), &"plaza_south": Vector2(-6.4, 13.9),
	&"plaza_east": Vector2(-2.3, 12.0), &"plaza_north": Vector2(-4.6, 6.7), &"gate": Vector2(-4.4, 2.3),
	&"crossing": Vector2(-2.2, 0.0), &"bridge": Vector2(2.6, -2.5), &"mill_path": Vector2(-0.3, -6.4),
	&"mill_turn": Vector2(1.1, -12.0), &"mill": Vector2(3.2, -13.7), &"west": Vector2(-10.9, 5.4),
	&"west_fork": Vector2(-12.7, -1.6), &"ropes": Vector2(-19.4, -2.2), &"north": Vector2(-13.2, -7.8),
	&"north_end": Vector2(-13.4, -14.8), &"behind_bench": Vector2(-9.3, 13.4), &"store_path": Vector2(-13.0, 14.0),
	&"store": Vector2(-16.2, 16.6), &"lodge": Vector2(-15.4, 10.7), &"store_side": Vector2(-10.8, 19.6),
	&"store_front": Vector2(-13.0, 24.6), &"south": Vector2(-6.8, 18.6), &"south_end": Vector2(-9.0, 25.8),
	&"edge": Vector2(-11.8, 29.2), &"lawn": Vector2(-2.4, 16.4), &"east": Vector2(0.7, 16.8), &"fence_end": Vector2(3.6, 21.0),
	&"east_path": Vector2(9.0, 22.2), &"footbridge": Vector2(14.6, 21.6), &"stall": Vector2(-1.1, 8.9),
	&"garden": Vector2(1.4, 14.6), &"cottage": Vector2(5.9, 12.6), &"owen": Vector2(0.38, 6.59), &"finn": Vector2(3.44, 1.3),
	&"finn_path": Vector2(1.0, 0.0),
	# Around Owen, when he has something to say
	&"ring_finn": Vector2(-2.4, 9.6), &"ring_nell": Vector2(-3.1, 12.1), &"ring_tobias": Vector2(-5.2, 13.3),
	&"ring_ada": Vector2(-7.7, 12.3), &"ring_jory": Vector2(-6.6, 11.5), &"ring_pim": Vector2(-4.5, 11.6),
	# Trail School on Dawn Isle
	&"marcus": Vector2(-115.1, 56.6), &"school_arrival": Vector2(-117.4, 60.6), &"school_path": Vector2(-120.0, 55.8),
	&"school_rail": Vector2(-113.2, 52.0)
}
const WAYS := [
	[&"plaza", &"plaza_west"], [&"plaza", &"plaza_south"], [&"plaza", &"plaza_east"], [&"plaza", &"plaza_north"],
	[&"plaza_west", &"west"], [&"plaza_west", &"plaza_north"], [&"plaza_south", &"plaza_east"], [&"plaza_south", &"behind_bench"],
	[&"plaza_west", &"plaza_south"], [&"behind_bench", &"store_path"], [&"store_path", &"store"], [&"store_path", &"lodge"],
	[&"store_path", &"store_side"], [&"store_side", &"store_front"], [&"store_side", &"south"], [&"plaza_south", &"south"],
	[&"south", &"south_end"], [&"south_end", &"edge"], [&"store_front", &"south_end"], [&"plaza_north", &"gate"], [&"gate", &"crossing"],
	[&"crossing", &"bridge"], [&"crossing", &"mill_path"], [&"crossing", &"finn_path"], [&"finn_path", &"finn"], [&"finn_path", &"bridge"],
	[&"mill_path", &"mill_turn"], [&"mill_turn", &"mill"], [&"west", &"west_fork"], [&"west_fork", &"ropes"], [&"west_fork", &"north"],
	[&"north", &"north_end"], [&"west_fork", &"gate"], [&"plaza_east", &"stall"], [&"stall", &"owen"], [&"plaza_east", &"garden"],
	[&"plaza_east", &"east"], [&"garden", &"cottage"], [&"garden", &"east"], [&"east", &"fence_end"], [&"fence_end", &"east_path"],
	[&"east_path", &"footbridge"], [&"south", &"lawn"], [&"lawn", &"east"],
	[&"ring_finn", &"plaza_east"], [&"ring_nell", &"plaza_east"], [&"ring_tobias", &"plaza_south"], [&"ring_ada", &"plaza_south"],
	[&"ring_ada", &"plaza_west"], [&"ring_jory", &"plaza_west"], [&"ring_pim", &"plaza"], [&"ring_nell", &"plaza_south"],
	[&"marcus", &"school_arrival"], [&"marcus", &"school_rail"], [&"school_arrival", &"school_path"], [&"marcus", &"school_path"]
]

static var _map: AStar2D

## The spots to walk past, from one place to another.
static func route(from: StringName, to: StringName) -> PackedVector2Array:
	if _map == null:
		_draw_map()
	var names := SPOTS.keys()
	return _map.get_point_path(names.find(from), names.find(to))

## The spot closest to somebody who is somewhere in between.
static func nearest(at: Vector2) -> StringName:
	var best := &"plaza"
	for spot: StringName in SPOTS:
		if at.distance_squared_to(SPOTS[spot]) < at.distance_squared_to(SPOTS[best]):
			best = spot
	return best

## Meters from here to the nearest way.
static func distance(at: Vector2) -> float:
	var best := INF
	for way: Array in WAYS:
		best = minf(best, Geometry2D.get_closest_point_to_segment(at, SPOTS[way[0]], SPOTS[way[1]]).distance_squared_to(at))
	return sqrt(best)

static func _draw_map() -> void:
	_map = AStar2D.new()
	var names := SPOTS.keys()
	for i in names.size():
		_map.add_point(i, SPOTS[names[i]])
	for way: Array in WAYS:
		_map.connect_points(names.find(way[0]), names.find(way[1]))
