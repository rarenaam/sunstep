class_name ArcaneMoves
## What a move leaves behind in the air and on the ground, the same for your own
## runner and for a friend's: a little wind, and crumbs under a landing.

static func dash(feet: Vector3, way: Vector3) -> void:
	WindWisp.play(WindWisp.Kind.DASH, feet + Vector3.UP * 0.85, way, 0.85)

## Off the ground there is less of it than in the air, where it carries you.
static func jump(feet: Vector3) -> void:
	if WaterMap.depth(feet) > 0.0:
		return
	WindWisp.play(WindWisp.Kind.JUMP, feet, Vector3.RIGHT, 0.65, 0.85)

static func air_jump(feet: Vector3) -> void:
	WindWisp.play(WindWisp.Kind.JUMP, feet, Vector3.RIGHT, 0.9, 1.1)

static func landing(feet: Vector3, impact: float) -> void:
	# Water splashes instead: see WaterWake.
	if WaterMap.depth(feet) > 0.0:
		return
	Crumbs.play(feet, inverse_lerp(4.0, 15.0, impact), surface_at(feet))

## What the ground below these feet is made of.
static func surface_at(p: Vector3) -> String:
	if NightLayout.holds(Vector2(p.x, p.z)):
		var slab := NightLayout.slab_at(Vector2(p.x, p.z) - NightLayout.CENTER)
		return "grass" if slab != null and slab.kind == "turf" else "stone"
	if HomeLayout.holds(Vector2(p.x, p.z)) or p.y > ValleyGround.height(p.x, p.z) + 0.16:
		return "stone"
	var on_path := ValleyGround.trail_distance(Vector2(p.x, p.z)) < 1.65
	var in_plaza := Vector2(p.x, p.z).distance_to(ValleyGround.PLAZA) < 5.0
	return "trail" if on_path or in_plaza else "grass"
