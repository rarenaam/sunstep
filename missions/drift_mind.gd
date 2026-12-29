class_name DriftMind
extends RefCounted
## Decides where the Hollow of a mission go. They guard what is theirs and stay
## on their own piece of land. Only the game that leads thinks.

const Kind := HollowCreature.Kind
const Mood := HollowCreature.Mood
const LEAP_HEIGHT := 2.2
## Low enough to land on without any training.
const HOVER := 1.0
const HERALD_HOVER := 2.5
## How far from home each kind follows a runner.
const LEASH := [6.5, 9.0]
const SIGHT := [6.0, 10.0]
const MOST_HELPERS := 5

var _field: MissionRun

func _init(field: MissionRun) -> void:
	_field = field

func think(foe: HollowField.Foe, delta: float) -> void:
	foe.clock += delta
	foe.rest = maxf(0.0, foe.rest - delta)
	match foe.kind:
		Kind.LEECH: _move_leech(foe)
		Kind.GAZER: _move_gazer(foe, delta)
		Kind.HERALD: _move_herald(foe, delta)

## Comes out of a crystal, or out of the ground when there is none.
func emerge(kind: Kind, from: Vector3, isle: int) -> HollowField.Foe:
	var dice := _field.dice
	var foe := _field.add(kind, from + (Vector3.UP * 1.1 if kind == Kind.GAZER else Vector3.ZERO))
	foe.stone = isle
	foe.seat = dice.randf() * TAU
	var spot := Vector2(from.x, from.z) + Vector2.from_angle(foe.seat) * dice.randf_range(1.8, 3.4)
	foe.home = _on_land(isle, spot, 0.9)
	foe.rest = 0.5
	foe.yaw = HollowMind.facing(from, foe.home)
	if kind == Kind.LEECH:
		_hop(foe, foe.home, 0.60)
	return foe

func _on_land(isle: int, spot: Vector2, room: float) -> Vector3:
	var land := _field.plan.isles[isle]
	for i in 14:
		if land.margin(spot) > room:
			break
		spot = spot.move_toward(land.center, 0.6)
	return _field.plan.ground(land, spot)

# --- Leeches ---

func _move_leech(foe: HollowField.Foe) -> void:
	match foe.mood:
		Mood.COILING:
			var prey := _field.nearest_runner(foe.place, SIGHT[0] + 1.0, LEAP_HEIGHT)
			if prey.is_finite() and foe.clock < 0.42:
				foe.to = prey
				foe.yaw = HollowMind.facing(foe.place, prey)
			if foe.clock > lerpf(0.72, 0.52, _field.plan.hardness):
				var way := (foe.to - foe.place) * Vector3(1, 0, 1)
				_hop(foe, foe.place + way.normalized() * clampf(way.length() + 0.5, 1.5, 5.2), 0.50)
				foe.mood = Mood.LEAPING
		Mood.LEAPING:
			if _fly(foe, 0.95):
				foe.mood = Mood.COMING
				foe.clock = -0.4
				foe.rest = lerpf(3.0, 1.6, _field.plan.hardness)
		_:
			if foe.span > 0.0:
				if _fly(foe, 0.45):
					foe.clock = _field.dice.randf_range(-1.6, 0.0)
				return
			var prey := _field.nearest_runner(foe.place, SIGHT[0], LEAP_HEIGHT)
			if foe.rest <= 0.0 and prey.is_finite() and foe.place.distance_to(foe.home) < LEASH[0]:
				foe.mood = Mood.COILING
				foe.clock = 0.0
				foe.to = prey
			elif foe.clock > 0.9:
				# Small hops around the place it guards.
				foe.seat += _field.dice.randf_range(0.8, 2.4)
				var spot := Vector2(foe.home.x, foe.home.z) + Vector2.from_angle(foe.seat) * 1.1
				var way := (Vector3(spot.x, 0.0, spot.y) - foe.place) * Vector3(1, 0, 1)
				_hop(foe, foe.place + way.limit_length(1.7), 0.44)

func _hop(foe: HollowField.Foe, to: Vector3, span: float) -> void:
	foe.from = foe.place
	foe.to = _on_land(foe.stone, Vector2(to.x, to.z), 0.5)
	foe.span = span
	foe.clock = 0.0
	foe.yaw = HollowMind.facing(foe.from, foe.to)

func _fly(foe: HollowField.Foe, height: float) -> bool:
	var part := clampf(foe.clock / foe.span, 0.0, 1.0)
	foe.place = foe.from.lerp(foe.to, part) + Vector3.UP * 4.0 * height * part * (1.0 - part)
	if part < 1.0:
		return false
	foe.span = 0.0
	return true

# --- Gazers ---

func _move_gazer(foe: HollowField.Foe, delta: float) -> void:
	match foe.mood:
		Mood.COILING:
			# It rears back and stares. That is the moment to move.
			if foe.clock < 0.45:
				var prey := _field.nearest_runner(foe.place, SIGHT[1] + 2.0)
				if prey.is_finite():
					foe.to = prey + Vector3.UP * 0.8
				foe.yaw = HollowMind.facing(foe.place, foe.to)
				foe.place += (foe.place - foe.to).normalized() * Vector3(1, 0, 1) * delta * 1.2
			elif foe.clock > lerpf(0.85, 0.62, _field.plan.hardness):
				foe.from = foe.place
				foe.to = foe.place + (foe.to - foe.place).normalized() * minf(foe.place.distance_to(foe.to) + 1.5, 8.0)
				foe.mood = Mood.LEAPING
				foe.span = foe.from.distance_to(foe.to) / 10.5
				foe.clock = 0.0
		Mood.LEAPING:
			var part := clampf(foe.clock / maxf(foe.span, 0.1), 0.0, 1.0)
			foe.place = foe.from.lerp(foe.to, ease(part, 0.7))
			if part >= 1.0:
				foe.mood = Mood.COMING
				foe.rest = lerpf(3.4, 2.0, _field.plan.hardness)
		_:
			var prey := _field.nearest_runner(foe.home, SIGHT[1])
			var goal := foe.home + Vector3(cos(foe.seat), 0.0, sin(foe.seat)) * 1.6 + Vector3.UP * HOVER
			foe.seat += delta * 0.5
			if prey.is_finite():
				# It keeps some air between them until it dares.
				var away := (foe.place - prey) * Vector3(1, 0, 1)
				goal = prey + (away.normalized() if away.length() > 0.1 else Vector3.RIGHT) * 4.4 + Vector3.UP * HOVER
				goal = foe.home + (goal - foe.home).limit_length(LEASH[1])
				if foe.rest <= 0.0 and foe.place.distance_to(prey) < 6.2:
					foe.mood = Mood.COILING
					foe.clock = 0.0
					foe.to = prey + Vector3.UP * 0.8
			foe.place = foe.place.move_toward(goal, delta * (3.2 if prey.is_finite() else 1.4))
			foe.yaw = HollowMind.facing(foe.place, prey if prey.is_finite() else goal)

# --- The Herald ---

func over_anchor() -> Vector3:
	return _field.plan.anchor + Basis(Vector3.UP, _field.plan.anchor_yaw) * Vector3(0.0, HERALD_HOVER, 3.4)

func call_herald() -> void:
	var foe := _field.add(Kind.HERALD, over_anchor() + Vector3.UP * 14.0)
	foe.hits = mini(7, 3 + _field.level / 10 + (_field.crowd - 1) / 2)
	foe.stone = _field.plan.isles.size() - 1
	foe.home = over_anchor()

## It drinks from the anchor, charges at whoever comes near, and needs a moment
## afterwards. That moment is theirs.
func _move_herald(foe: HollowField.Foe, delta: float) -> void:
	var prey := _field.nearest_runner(_field.plan.anchor, 24.0, 14.0)
	var harder := _field.plan.hardness
	match foe.mood:
		Mood.COMING:
			foe.place = foe.place.move_toward(foe.home, delta * 7.0)
			foe.yaw = HollowMind.facing(foe.place, prey if prey.is_finite() else foe.home)
			if foe.place.distance_to(foe.home) < 0.1:
				foe.mood = Mood.DRINKING
				foe.clock = 0.0
		Mood.DRINKING:
			if prey.is_finite():
				foe.yaw = HollowMind.facing(foe.place, prey)
				if foe.clock > lerpf(2.4, 1.3, harder):
					foe.mood = Mood.COILING
					foe.clock = 0.0
		Mood.COILING:
			if not prey.is_finite():
				foe.mood = Mood.COMING
			elif foe.clock < 0.5:
				foe.to = prey + Vector3.UP * 0.95
				foe.yaw = HollowMind.facing(foe.place, prey)
			elif foe.clock > lerpf(1.0, 0.75, harder):
				var way := foe.to - foe.place
				var spot := foe.place + way.normalized() * (way.length() + 2.2)
				foe.from = foe.place
				foe.to = _on_land(foe.stone, Vector2(spot.x, spot.z), 0.4) + Vector3.UP * 1.0
				foe.span = maxf(0.3, foe.from.distance_to(foe.to) / lerpf(12.0, 16.0, harder))
				foe.mood = Mood.LEAPING
				foe.clock = 0.0
		Mood.LEAPING:
			var part := clampf(foe.clock / foe.span, 0.0, 1.0)
			foe.place = foe.from.lerp(foe.to, part)
			# Out of breath, low above the ground.
			if foe.clock > foe.span + lerpf(2.2, 1.3, harder):
				foe.mood = Mood.COMING
		Mood.FLEEING:
			foe.place = foe.place.move_toward(foe.to, delta * 13.0)
			if foe.place.distance_to(foe.to) < 0.1:
				foe.mood = Mood.CALLING
				foe.clock = 0.0
				# The land is small: never more of them than there is room for.
				var room := mini(9, 4 + _field.level / 8) + _field.crowd
				for i in mini(MOST_HELPERS, 1 + _field.level / 9 + (_field.crowd - 1) / 2):
					if _field.foes.size() < room:
						emerge(Kind.LEECH if i % 2 == 0 else Kind.GAZER, foe.place * Vector3(1, 0, 1) + Vector3.UP * _on_land(foe.stone, Vector2(foe.place.x, foe.place.z), 0.4).y, foe.stone)
		Mood.CALLING:
			if prey.is_finite():
				foe.yaw = HollowMind.facing(foe.place, prey)
			if foe.clock > 3.0:
				foe.mood = Mood.COMING

## Hit, but not beaten: it gets away to the far side of the land.
func drive_off(foe: HollowField.Foe) -> void:
	var land := _field.plan.isles[foe.stone]
	var away := (Vector2(foe.place.x, foe.place.z) - land.center).angle() + PI + _field.dice.randf_range(-0.8, 0.8)
	foe.to = _on_land(foe.stone, land.edge_point(away, 3.0), 2.0) + Vector3.UP * 2.6
	foe.mood = Mood.FLEEING
	foe.clock = 0.0
