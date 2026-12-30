class_name WarMind
extends RefCounted
## Decides where everybody at The Center goes and whom they go for. Both sides
## want the crystal, so they fight the runners and each other. Only the game
## that leads thinks.

const Kind := HollowCreature.Kind
const Mood := HollowCreature.Mood
const HOVER := 1.15
const SLAM_REACH := 4.6
const EMBER_SPEED := 11.5
## They would rather have a runner than each other, by this many meters.
const GRUDGE := 5.0

var _war: CenterWar

func _init(war: CenterWar) -> void:
	_war = war

func think(foe: CenterWar.Fighter, delta: float) -> void:
	foe.clock += delta
	foe.rest = maxf(0.0, foe.rest - delta)
	foe.look -= delta
	if foe.kind == Kind.EMBER:
		_fly_ember(foe, delta)
		return
	if foe.push.length_squared() > 0.05:
		_move(foe, foe.push * delta)
		foe.push = foe.push.move_toward(Vector3.ZERO, (18.0 if foe.kind != Kind.WARLORD else 40.0) * delta)
	if foe.stun > 0.0:
		foe.stun -= delta
		if foe.stun <= 0.0 and foe.mood in [Mood.COILING, Mood.LEAPING]:
			_calm(foe, 0.5)
		_settle(foe, delta)
		return
	if foe.look <= 0.0:
		foe.look = _war.dice.randf_range(0.35, 0.65)
		_choose(foe)
	_track(foe)
	match foe.kind:
		Kind.LEECH: _leech(foe, delta)
		Kind.GAZER: _gazer(foe, delta)
		Kind.HERALD: _herald(foe, delta)
		Kind.BRUTE: _brute(foe, delta)
		Kind.SLINGER: _slinger(foe, delta)
		Kind.WARLORD: _warlord(foe, delta)

# --- Whom they want ---

func _choose(foe: CenterWar.Fighter) -> void:
	var best := INF
	foe.rival = 0
	foe.hunting = false
	for place: Vector3 in _war.runners():
		var gap := foe.place.distance_to(place) - GRUDGE
		if gap < best:
			best = gap
			foe.aim = place
			foe.hunting = true
	for other: CenterWar.Fighter in _war.foes.values():
		if other.kind == Kind.EMBER or HollowCreature.is_ash(other.kind) == HollowCreature.is_ash(foe.kind):
			continue
		var gap := foe.place.distance_to(other.place)
		if gap < best:
			best = gap
			foe.rival = other.id
			foe.hunting = false
			foe.aim = other.place

## Keeps up with whoever was chosen.
func _track(foe: CenterWar.Fighter) -> void:
	if foe.rival != 0:
		var other: CenterWar.Fighter = _war.foes.get(foe.rival)
		if other != null:
			foe.aim = other.place
		else:
			foe.look = 0.0
	elif foe.hunting:
		var nearest := Vector3.INF
		var gap := 9.0
		for place: Vector3 in _war.runners():
			if place.distance_to(foe.aim) < gap:
				gap = place.distance_to(foe.aim)
				nearest = place
		if nearest.is_finite():
			foe.aim = nearest
		else:
			foe.look = 0.0
	else:
		# Nobody left: to the crystal.
		foe.aim = CenterLayout.at(Vector2.from_angle(foe.seat) * 6.5)

func _has_prey(foe: CenterWar.Fighter) -> bool:
	return foe.hunting or foe.rival != 0

func _flat(foe: CenterWar.Fighter) -> Vector3:
	return (foe.aim - foe.place) * Vector3(1, 0, 1)

# --- Getting around ---

## Over the ground, around the ruins and not over the edge.
func _move(foe: CenterWar.Fighter, step: Vector3) -> void:
	var spot := Vector2(foe.place.x + step.x, foe.place.z + step.z) - CenterLayout.CENTER
	var free := CenterLayout.push_out(spot, HollowCreature.RADIUS[foe.kind] * 0.8)
	foe.place.x = CenterLayout.CENTER.x + free.x
	foe.place.z = CenterLayout.CENTER.y + free.y

func _ground(foe: CenterWar.Fighter) -> float:
	return CenterLayout.height(Vector2(foe.place.x, foe.place.z))

func _settle(foe: CenterWar.Fighter, delta: float) -> void:
	var wanted := _ground(foe) + {Kind.GAZER: HOVER, Kind.HERALD: 1.7}.get(foe.kind, 0.0) as float
	foe.place.y = move_toward(foe.place.y, wanted, delta * 9.0)

func _walk(foe: CenterWar.Fighter, way: Vector3, speed: float, delta: float) -> void:
	var before := foe.place
	_move(foe, (way.normalized() + foe.sidestep).normalized() * speed * _war.haste * delta)
	# Stuck behind a ruin: go around it.
	if before.distance_to(foe.place) < speed * delta * 0.35 and foe.sidestep.length_squared() < 0.1:
		foe.sidestep = way.normalized().rotated(Vector3.UP, 1.45 if foe.id % 2 == 0 else -1.45) * 1.8
	foe.sidestep = foe.sidestep.move_toward(Vector3.ZERO, delta * 2.4)
	_settle(foe, delta)
	if way.length_squared() > 0.01:
		foe.yaw = lerp_angle(foe.yaw, HollowMind.facing(foe.place, foe.place + way), 1.0 - exp(-8.0 * delta))

func _calm(foe: CenterWar.Fighter, rest: float) -> void:
	foe.mood = Mood.COMING
	foe.clock = 0.0
	foe.span = 0.0
	foe.rest = rest
	foe.struck.clear()

# --- The Hollow ---

func _leech(foe: CenterWar.Fighter, delta: float) -> void:
	match foe.mood:
		Mood.COILING:
			foe.yaw = HollowMind.facing(foe.place, foe.aim)
			_settle(foe, delta)
			if foe.clock > 0.48 / _war.haste:
				var way := _flat(foe)
				_hop(foe, way.normalized() * clampf(way.length() + 0.6, 1.5, 5.4), 0.46)
				foe.mood = Mood.LEAPING
		Mood.LEAPING:
			var done := _arc(foe, 0.95)
			_war.bump(foe, 0.55)
			if done:
				_calm(foe, _war.dice.randf_range(1.0, 1.9))
		_:
			if foe.span > 0.0:
				if _arc(foe, 0.45):
					foe.span = 0.0
					foe.clock = _war.dice.randf_range(-0.12, 0.0)
				return
			_settle(foe, delta)
			var way := _flat(foe)
			if _has_prey(foe) and foe.rest <= 0.0 and way.length() < 4.4 and absf(foe.aim.y - foe.place.y) < 2.6:
				foe.mood = Mood.COILING
				foe.clock = 0.0
			elif foe.clock > 0.08:
				var wander := way.normalized().rotated(Vector3.UP, _war.dice.randf_range(-0.5, 0.5))
				_hop(foe, wander * clampf(way.length() - 2.2, 0.7, 2.3), 0.36 / _war.haste)

func _hop(foe: CenterWar.Fighter, step: Vector3, span: float) -> void:
	foe.from = foe.place
	var held := foe.place
	_move(foe, step)
	foe.to = Vector3(foe.place.x, _ground(foe), foe.place.z)
	foe.place = held
	foe.span = span
	foe.clock = 0.0
	foe.yaw = HollowMind.facing(foe.from, foe.from + step)

func _arc(foe: CenterWar.Fighter, height: float) -> bool:
	var part := clampf(foe.clock / maxf(foe.span, 0.05), 0.0, 1.0)
	foe.place = foe.from.lerp(foe.to, part) + Vector3.UP * 4.0 * height * part * (1.0 - part)
	return part >= 1.0

func _gazer(foe: CenterWar.Fighter, delta: float) -> void:
	match foe.mood:
		Mood.COILING:
			foe.yaw = HollowMind.facing(foe.place, foe.aim)
			_move(foe, _flat(foe).normalized() * -1.1 * delta)
			if foe.clock < 0.42:
				foe.to = foe.aim + Vector3.UP * 0.75
			elif foe.clock > 0.72 / _war.haste:
				_dive(foe, 1.4, 10.5, 9.0)
		Mood.LEAPING:
			_glide(foe)
			_war.bump(foe, 0.4)
			if foe.clock >= foe.span:
				_calm(foe, _war.dice.randf_range(1.6, 2.6))
		_:
			var way := _flat(foe)
			var gap := way.length()
			var around := way.normalized().rotated(Vector3.UP, 1.3 if foe.id % 2 == 0 else -1.3)
			_walk(foe, way if gap > 6.0 else (around if gap > 3.6 else -way), 3.6, delta)
			foe.yaw = HollowMind.facing(foe.place, foe.aim)
			if _has_prey(foe) and foe.rest <= 0.0 and gap < 6.6:
				foe.mood = Mood.COILING
				foe.clock = 0.0

## Straight at where somebody was, and a little further.
func _dive(foe: CenterWar.Fighter, beyond: float, speed: float, most: float) -> void:
	foe.from = foe.place
	var way := foe.to - foe.place
	var goal := foe.place + way.normalized() * minf(way.length() + beyond, most)
	var spot := CenterLayout.keep_in(Vector2(goal.x, goal.z) - CenterLayout.CENTER, 1.4)
	foe.to = Vector3(CenterLayout.CENTER.x + spot.x, maxf(goal.y, CenterLayout.height(CenterLayout.CENTER + spot) + 0.6), CenterLayout.CENTER.y + spot.y)
	foe.span = maxf(0.18, foe.from.distance_to(foe.to) / (speed * _war.haste))
	foe.mood = Mood.LEAPING
	foe.clock = 0.0

func _glide(foe: CenterWar.Fighter) -> void:
	foe.place = foe.from.lerp(foe.to, ease(clampf(foe.clock / foe.span, 0.0, 1.0), 0.8))

func _herald(foe: CenterWar.Fighter, delta: float) -> void:
	match foe.mood:
		Mood.COILING:
			foe.yaw = HollowMind.facing(foe.place, foe.aim)
			foe.place.y = move_toward(foe.place.y, _ground(foe) + 2.6, delta * 3.0)
			if foe.clock < 0.55:
				foe.to = foe.aim + Vector3.UP * 0.95
			elif foe.clock > 0.85 / _war.haste:
				_dive(foe, 2.6, 14.0, 13.0)
		Mood.LEAPING:
			_glide(foe)
			_war.bump(foe, 0.7)
			if foe.clock > foe.span + 0.1:
				foe.combo += 1
				# Two in a row, then it is out of breath.
				_calm(foe, 0.0 if foe.combo % 2 == 1 else 2.4)
				if foe.combo % 4 == 0:
					foe.mood = Mood.CALLING
		Mood.CALLING:
			_settle(foe, delta)
			if foe.clock > 1.3:
				_war.reinforce(foe, Kind.LEECH, 3)
				_calm(foe, 1.4)
		_:
			var way := _flat(foe)
			var around := way.normalized().rotated(Vector3.UP, 1.2)
			_walk(foe, way if way.length() > 7.0 else around, 3.4, delta)
			foe.yaw = HollowMind.facing(foe.place, foe.aim)
			if _has_prey(foe) and foe.rest <= 0.0 and way.length() < 12.0:
				foe.mood = Mood.COILING
				foe.clock = 0.0

# --- The Ashborn ---

func _brute(foe: CenterWar.Fighter, delta: float) -> void:
	match foe.mood:
		Mood.COILING:
			_settle(foe, delta)
			if foe.clock < 0.5:
				foe.yaw = HollowMind.facing(foe.place, foe.aim)
				foe.to = _flat(foe).normalized()
			elif foe.clock > 0.74 / _war.haste:
				foe.mood = Mood.LEAPING
				foe.clock = 0.0
		Mood.LEAPING:
			var before := foe.place
			_move(foe, foe.to * 10.5 * _war.haste * delta)
			_settle(foe, delta)
			_war.bump(foe, 0.6)
			# Whoever runs into a wall has to find their feet again.
			if before.distance_to(foe.place) < 10.5 * delta * 0.3:
				foe.push = -foe.to * 3.0
				_calm(foe, 1.8)
			elif foe.clock > 0.62:
				_calm(foe, _war.dice.randf_range(1.3, 2.2))
		_:
			var way := _flat(foe)
			if way.length() > 1.6 or not _has_prey(foe):
				_walk(foe, way, 3.1 if foe.rest <= 0.0 else 1.9, delta)
			else:
				_settle(foe, delta)
			if _has_prey(foe) and foe.rest <= 0.0 and way.length() < 5.6 and absf(foe.aim.y - foe.place.y) < 2.4:
				foe.mood = Mood.COILING
				foe.clock = 0.0

func _slinger(foe: CenterWar.Fighter, delta: float) -> void:
	match foe.mood:
		Mood.COILING:
			_settle(foe, delta)
			foe.yaw = HollowMind.facing(foe.place, foe.aim)
			if foe.clock > 0.85 / _war.haste:
				_war.throw_ember(foe)
				_calm(foe, _war.dice.randf_range(1.7, 2.7))
		_:
			var way := _flat(foe)
			var gap := way.length()
			var around := way.normalized().rotated(Vector3.UP, 1.45 if foe.id % 2 == 0 else -1.45)
			_walk(foe, way if gap > 12.0 else (-way if gap < 6.5 else around), 2.7, delta)
			if gap <= 14.0:
				foe.yaw = HollowMind.facing(foe.place, foe.aim)
			if _has_prey(foe) and foe.rest <= 0.0 and gap < 15.0:
				foe.mood = Mood.COILING
				foe.clock = 0.0

func _fly_ember(foe: CenterWar.Fighter, delta: float) -> void:
	foe.place += foe.to * delta
	var spot := Vector2(foe.place.x, foe.place.z) - CenterLayout.CENTER
	var low := foe.place.y < _ground(foe) + 0.12
	var walled := foe.place.y < _ground(foe) + 1.1 and not CenterLayout.is_free(spot, 0.0)
	if foe.clock > 2.2 or low or walled or _war.bump(foe, 0.35) or _war.runner_near(foe.place, 0.62):
		_war.fizzle(foe)

func _warlord(foe: CenterWar.Fighter, delta: float) -> void:
	match foe.mood:
		Mood.COILING:
			_settle(foe, delta)
			if foe.clock < 0.6:
				foe.yaw = HollowMind.facing(foe.place, foe.aim)
				foe.to = _flat(foe).normalized()
			elif foe.clock > 1.0 / _war.haste:
				foe.clock = 0.0
				if foe.combo % 3 == 2:
					foe.mood = Mood.LEAPING
				else:
					foe.mood = Mood.CALLING
					_war.slam(foe)
		Mood.CALLING:
			_settle(foe, delta)
			if foe.clock > 0.55:
				foe.combo += 1
				_calm(foe, _war.dice.randf_range(1.0, 1.7))
		Mood.LEAPING:
			var before := foe.place
			_move(foe, foe.to * 11.5 * delta)
			_settle(foe, delta)
			_war.bump(foe, 0.8)
			if foe.clock > 0.95 or before.distance_to(foe.place) < 11.5 * delta * 0.3:
				foe.combo += 1
				_calm(foe, 2.2)
		_:
			var way := _flat(foe)
			if way.length() > 2.4:
				_walk(foe, way, 2.9, delta)
			else:
				_settle(foe, delta)
			var wanted := 9.0 if foe.combo % 3 == 2 else SLAM_REACH - 0.8
			if _has_prey(foe) and foe.rest <= 0.0 and way.length() < wanted:
				foe.mood = Mood.COILING
				foe.clock = 0.0
