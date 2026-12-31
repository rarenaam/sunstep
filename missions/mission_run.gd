class_name MissionRun
extends HollowField
## A mission from beginning to end: what is open, who is in it, what still has
## to happen and what it was worth. When friends play together the host's game
## leads, and everybody builds the same land from the same few numbers.

## Another mission opened, or the one there was is over.
signal changed
## Friends opened one while this runner is somewhere else.
signal invited
## The anchor can be lit now.
signal freed
signal ended(result: Result)
signal carried_across
## From one mission straight into the next.
signal went_on
signal fallen(count: int)

enum Stage { NONE, OPEN, LIT }

const RULES := preload("res://resources/mission_rules.tres")
const HEADER := 22
const GRAIN := 24.0
## Seconds between two of the Hollow from one crystal, and how often each of
## its guards comes back.
const RETURN := 7.0
const LIVES := 3
const AWAKE := 20.0
const REACH_ANCHOR := 6.5
## An open mission that nobody is in closes after this many seconds.
const EMPTY := 20.0
const MOODS := {
	"meadow": [preload("res://resources/moods/morning.tres"), preload("res://resources/moods/clear_day.tres")],
	"autumn": [preload("res://resources/moods/golden_hour.tres"), preload("res://resources/moods/evening.tres")],
	"pines": [preload("res://resources/moods/clear_day.tres"), preload("res://resources/moods/dawn.tres")],
	"blossom": [preload("res://resources/moods/golden_hour.tres"), preload("res://resources/moods/dawn.tres")],
	"dusk": [preload("res://resources/moods/dusk.tres"), preload("res://resources/moods/night.tres")]
}

class Result:
	var level := 1
	var title := ""
	var seconds := 0.0
	var par := 0.0
	var falls := 0
	var hits := 0
	var stars := 1
	var quick := false
	var clean := false
	var xp := 0
	## This one raised the level of the next mission.
	var rose := false

var stage := Stage.NONE
var plan: MissionPlan
var world: DriftWorld
## A mission that takes shape while the offer is still on the table, or while
## this runner is on the way to it.
var offer: MissionPlan
var offer_world: DriftWorld
var mind := DriftMind.new(self)
var falls := 0
var hits := 0
## Seconds since somebody left the first piece of land.
var elapsed := 0.0
var result: Result
var beaten := false
## This runner is in the Drift.
var inside := false
## Gives the phases of the marks of everybody else.
var crew := func() -> Array: return []
var _journey: TutorialJourney
var _progress: ParkourProgress
var _valley: WillowRun
var _started := false
var _due := {}
var _born := {}
var _count := 0
var _stuck := {}
var _empty := 0.0
var _awake := {}
var _was_ready := false
var _idle_reports := 0
var _going := false
## Which attempt to get there this is. An older one gives up.
var _trip := 0
var _wants_in := 0
var _old_plan: MissionPlan
var _old_world: DriftWorld

func setup(runner: SunskipRunner, journey: TutorialJourney, progress: ParkourProgress, valley: WillowRun) -> void:
	gear_up(runner)
	_journey = journey
	_progress = progress
	_valley = valley
	journey.missions = self
	journey.moved.connect(_on_moved)
	runner_hurt.connect(func() -> void: hits += 1)

func is_open() -> bool:
	return stage != Stage.NONE

## Friends are in a mission that this runner is not in.
func can_follow() -> bool:
	return is_open() and not inside and not _going and _somebody_there()

## What this runner is ready for: their own next mission.
func own_level() -> int:
	return _progress.mission_level

## As much as the least trained of everybody can do.
func shared_kit() -> MissionPlan.Kit:
	var phase := _progress.phase
	for other: int in crew.call():
		phase = mini(phase, other)
	return clampi(phase - 1, 0, MissionPlan.Kit.size() - 1) as MissionPlan.Kit

# --- Making one ---

## Thinks of a mission and starts to build it. A kit makes it no harder than
## it was before, for whoever goes back to one.
func prepare(at_level: int, seed_value := -1, kit := MissionPlan.Kit.INITIATE) -> MissionPlan:
	_drop_offer()
	offer = MissionPlan.make(at_level, randi() if seed_value < 0 else seed_value, mini(kit, shared_kit()) as MissionPlan.Kit, _free_bay())
	_build_offer()
	return offer

## The mission of this level that the runner did not finish, or a new one.
func prepare_again(at_level: int) -> MissionPlan:
	var left: Array = _progress.unfinished.get(at_level, [])
	return prepare(at_level) if left.is_empty() else prepare(at_level, left[0], left[1])

## Exactly the one that was left before.
func is_known(what: MissionPlan) -> bool:
	return _progress.unfinished.get(what.level) == [what.seed_value, int(what.kit)]

## Starting over moves everybody, so only when nobody else is in it.
func can_restart() -> bool:
	return inside and leading and stage == Stage.OPEN and not _going and not _journey.travelling \
		and not others.call().any(on_island)

## The same mission from the start.
func restart() -> void:
	if can_restart():
		prepare(plan.level, plan.seed_value, plan.kit)
		begin()

func _free_bay() -> int:
	return 1 - plan.bay if plan != null else 0

func _build_offer() -> void:
	offer_world = DriftWorld.new()
	offer_world.visible = false
	_valley.add_child(offer_world)
	offer_world.build(offer, _valley.meadow, _valley.vegetation)

func _drop_offer() -> void:
	if offer_world != null:
		offer_world.dissolve()
	offer_world = null
	offer = null

func forget_offer() -> void:
	if not _going:
		_drop_offer()

## Goes to the mission on offer. Whoever follows a host asks for it instead.
func begin() -> void:
	if offer == null or _going:
		return
	if not leading:
		var request := PackedByteArray([Ask.BEGIN, 0, 0, int(inside), offer.kit, 0, 0, 0, 0])
		request.encode_u16(1, offer.level)
		request.encode_u32(5, offer.seed_value)
		_drop_offer()
		asked.emit(request)
		# The host answers with a mission. This runner goes there when it comes.
		_wants_in = Time.get_ticks_msec() + 6000
		return
	_open_offer()
	go()

func _open_offer() -> void:
	# Everybody who is still in the old one is carried along.
	_old_plan = plan
	_old_world = world
	_clear_foes()
	plan = offer
	world = offer_world
	offer = null
	offer_world = null
	level = plan.level
	_count = _count % 60000 + 1
	tag = "m%d " % _count
	stage = Stage.OPEN
	elapsed = 0.0
	beaten = false
	_started = false
	_was_ready = false
	_empty = 0.0
	_due.clear()
	_born.clear()
	_awake.clear()
	_broken.clear()
	_crystal_scorch.clear()
	# Fills up while the land is being built.
	crystals = world.crystals
	standing = (1 << plan.crystals.size()) - 1
	ValleyGround.drifting = plan.isles.duplicate()
	if inside and _old_plan != null:
		ValleyGround.drifting.append_array(_old_plan.isles)
	else:
		_clear_old()
		Drift.spots = plan.spots
		Drift.plan = plan
	changed.emit()

func _clear_old() -> void:
	if _old_world != null:
		_old_world.dissolve()
	_old_world = null
	_old_plan = null

## Opens a rift to the mission. The land has to be there first.
func go() -> void:
	if not is_open() or _going:
		return
	_going = true
	_trip += 1
	var trip := _trip
	var there := world
	if not there.done:
		await there.finished
	if there != world or not is_inside_tree():
		if trip == _trip:
			_going = false
		return
	while _journey.travelling:
		await get_tree().physics_frame
	if trip != _trip:
		return
	var from := _runner.global_position + Vector3.DOWN * 20.0
	if inside and _old_world != null and _old_world.anchor.lit:
		from = _old_world.anchor.global_position
	elif not inside and _journey.guide.global_position.distance_to(_runner.global_position) < 9.0:
		from = _journey.rift_place()
	var spot := plan.spots[0]
	if not _journey.pass_through(from, spot, RiftPassage.LIGHT, 1.0, _arrive):
		_going = false

func _arrive() -> void:
	_going = false
	var before := inside
	inside = true
	falls = 0
	hits = 0
	result = null
	_stuck.clear()
	if stage == Stage.OPEN:
		_progress.enter_mission(plan.level, plan.seed_value, plan.kit)
	ValleyGround.drifting = plan.isles.duplicate()
	Drift.spots = plan.spots
	Drift.plan = plan
	_valley.mood.outside[Drift.ID] = MOODS[plan.land][plan.seed_value % 2]
	_clear_old()
	world.visible = true
	var mask := standing
	standing = 0
	_set_crystals(mask)
	if stage == Stage.LIT:
		world.anchor.light(true)
	if before:
		went_on.emit()

func _on_moved(place: String) -> void:
	if place == Drift.ID:
		return
	inside = false
	if world != null:
		world.visible = false
	if leading and is_open() and not _somebody_there():
		_close()

## Stays where the runner is while a rift to a mission was about to open or
## has just been closed. Returns whether the land they stand on is gone.
func let_go() -> bool:
	_drop_offer()
	if not _going:
		return false
	_trip += 1
	_going = false
	var was_inside := inside
	inside = false
	if leading and not _somebody_there():
		_close()
	return was_inside

## Back to where Tharser is waiting.
func leave() -> void:
	if inside and not _journey.travelling:
		_journey.come_back()

func _close() -> void:
	stage = Stage.NONE
	_drop_world()
	_clear_foes()
	standing = 0
	changed.emit()

func _drop_world() -> void:
	_clear_old()
	if world != null:
		world.dissolve()
	world = null
	plan = null
	crystals = []
	ValleyGround.drifting = []
	Drift.spots = []
	Drift.plan = null

func _somebody_there() -> bool:
	return inside or others.call().any(func(at: Vector3) -> bool: return on_island(at))

# --- Falling ---

## Where a fall leads. Nobody has to stay stuck: after a few tries in the same
## place Tharser opens his rift on the other side.
func after_fall(spot: Vector3) -> Vector3:
	falls += 1
	fallen.emit(falls)
	var key := Vector3i((spot / 3.0).round())
	_stuck[key] = int(_stuck.get(key, 0)) + 1
	if _stuck[key] < RULES.patience:
		return spot
	_stuck.erase(key)
	var ahead := _next_place(spot)
	if ahead.is_finite():
		carried_across.emit()
		_runner.secure(ahead)
		return ahead
	return spot

## The first safe place beyond this one.
func _next_place(from: Vector3) -> Vector3:
	var places: Array[Vector3] = []
	for i in plan.isles.size():
		places.append(plan.spots[i].arrival_point())
		if i < plan.crossings.size():
			for piece in plan.crossings[i].pieces:
				if piece.kind == "rest":
					places.append(piece.at + Vector3.UP * 0.06)
	var here := isle_of(from)
	var passed := false
	for i in places.size():
		if passed:
			return places[i]
		if places[i].distance_to(from) < 1.5:
			passed = true
	# From somewhere on a piece of land: the first place after its landing spot.
	if here >= 0:
		var landing := places.find(plan.spots[here].arrival_point())
		if landing + 1 < places.size():
			return places[landing + 1]
	return Vector3.INF

## Number of the piece of land below this point, or -1.
func isle_of(at: Vector3) -> int:
	if plan == null:
		return -1
	var point := Vector2(at.x, at.z)
	for i in plan.isles.size():
		if plan.isles[i].margin(point) > -0.6:
			return i
	return -1

# --- What has to happen ---

func perch(stone: int) -> Vector3:
	return plan.crystals[stone].foot

func on_island(at: Vector3) -> bool:
	return plan != null and absf(at.x - Drift.BAYS[plan.bay].x) < 400.0

func ready() -> bool:
	if stage != Stage.OPEN:
		return stage == Stage.LIT
	match plan.goal:
		MissionPlan.Goal.CLEANSING:
			return standing == 0
		MissionPlan.Goal.HERALD:
			return beaten
	return true

func gloom() -> float:
	if stage != Stage.OPEN or plan.goal == MissionPlan.Goal.CROSSING:
		return 0.0
	if plan.goal == MissionPlan.Goal.HERALD:
		return 0.0 if beaten else (0.62 if herald() != null else 0.34)
	return 0.36 * crystals_left() / maxf(1.0, plan.crystals.size())

## Somebody touches the ring.
func touch() -> void:
	if not ready() or stage != Stage.OPEN:
		return
	if leading:
		_light(_runner.global_position)
	else:
		asked.emit(PackedByteArray([Ask.LIGHT]))

func _light(at: Vector3) -> void:
	if stage == Stage.OPEN and ready() and at.distance_to(plan.anchor) < REACH_ANCHOR:
		_finish()

func _finish() -> void:
	stage = Stage.LIT
	if leading:
		_clear_foes(true)
	if world != null:
		world.anchor.light(not inside)
	if inside:
		result = _weigh()
		ended.emit(result)
	changed.emit()

func _weigh() -> Result:
	var found := Result.new()
	found.level = plan.level
	found.title = plan.title
	found.seconds = elapsed
	found.par = plan.par
	found.falls = falls
	found.hits = hits
	found.quick = elapsed <= plan.par
	found.clean = falls + hits <= clean_limit()
	found.stars = 1 + int(found.quick) + int(found.clean)
	found.rose = plan.level >= own_level()
	found.xp = _progress.complete_mission(plan.level, found.stars, RULES.xp(plan.level, found.stars, own_level()))
	return found

## Takes everything away that still keeps the anchor asleep. For the Developer
## Tools, just like the next one.
func clear_the_way() -> void:
	if not leading or stage != Stage.OPEN:
		return
	_set_crystals(0)
	_clear_foes(true)
	beaten = plan.goal == MissionPlan.Goal.HERALD

func light_now() -> void:
	if leading and inside and stage == Stage.OPEN:
		clear_the_way()
		_finish()

## So many falls and hits still count as a clean run.
func clean_limit() -> int:
	return 1 + plan.isles.size() / 4

# --- Leading ---

func _think(delta: float) -> void:
	var here: Array = others.call()
	if inside:
		here.append(_runner.global_position)
	here = here.filter(on_island)
	if here.is_empty():
		_empty += delta
		if _empty > EMPTY and not _going:
			_close()
		return
	_empty = 0.0
	crowd = here.size()
	if stage != Stage.OPEN:
		return
	if not _started:
		var from := plan.spots[0].arrival_point()
		_started = here.any(func(at: Vector3) -> bool: return at.distance_to(from) > 4.0)
	else:
		elapsed += delta
	for i in plan.isles.size():
		var land := plan.isles[i]
		var close := here.any(func(at: Vector3) -> bool:
			return Vector2(at.x, at.z).distance_to(land.center) < land.reach + AWAKE)
		if close:
			_awake[i] = 8.0
			_come_through(i, delta)
		elif _awake.has(i):
			_awake[i] -= delta
			if _awake[i] <= 0.0:
				_awake.erase(i)
				for foe: Foe in foes.values():
					if foe.stone == i and foe.kind != Kind.HERALD:
						# It will be there again when somebody comes back.
						_born[foe.source] = int(_born.get(foe.source, 1)) - 1
						_remove(foe, false)
	if plan.goal == MissionPlan.Goal.HERALD and not beaten and herald() == null and _awake.has(plan.isles.size() - 1):
		mind.call_herald()
	for foe: Foe in foes.values():
		mind.think(foe, delta)

## Every crystal keeps a few of them around it, as long as it stands.
func _come_through(isle: int, delta: float) -> void:
	for i in plan.crystals.size():
		if plan.crystals[i].isle != isle or standing >> i & 1 == 0:
			continue
		var most := RULES.guards_at(plan.level) + (crowd - 1) / 2
		var there := 0
		for foe: Foe in foes.values():
			there += int(foe.kind != Kind.HERALD and foe.source == i)
		if there >= most or int(_born.get(i, 0)) >= most * LIVES or foes.size() >= 24:
			continue
		# The first ones are simply there. After that they need some time.
		var first := int(_born.get(i, 0)) < most
		_due[i] = float(_due.get(i, 0.0)) - delta
		if _due[i] > 0.0 and not first:
			continue
		_due[i] = RETURN * dice.randf_range(0.85, 1.15)
		_born[i] = int(_born.get(i, 0)) + 1
		var gazer := dice.randf() < lerpf(0.25, 0.55, plan.hardness)
		var foe := mind.emerge(Kind.GAZER if gazer else Kind.LEECH, plan.ground(plan.isles[isle], Vector2(perch(i).x, perch(i).z)) + Vector3.UP * plan.crystals[i].perch, isle)
		foe.source = i
		if i < crystals.size():
			crystals[i].throb()

func _land(foe: Foe) -> void:
	if foe.mood == Mood.FLEEING:
		return
	foe.scorch = 0.0
	foe.hits -= 1
	if foe.hits > 0:
		mind.drive_off(foe)
		_mark_hit(foe)
		return
	_remove(foe, true)
	if foe.kind == Kind.HERALD:
		beaten = true
		_clear_foes(true)

func _shatter(stone: int, at: Vector3) -> void:
	if standing >> stone & 1 == 0 or at.distance_to(perch(stone)) > REACH:
		return
	_set_crystals(standing & ~(1 << stone))

## What another game asks of this one.
func take_request(request: PackedByteArray, at: Vector3) -> void:
	if not leading or request.is_empty():
		return
	match request[0]:
		Ask.BEGIN:
			if request.size() == 9:
				_begin_for(request.decode_u16(1), request.decode_u32(5), clampi(request[4], 0, MissionPlan.Kit.size() - 1) as MissionPlan.Kit, request[3] == 1, at)
		Ask.LIGHT:
			if is_open():
				_light(at)
		Ask.STRIKE:
			if is_open() and request.size() == 3:
				_strike(request.decode_u16(1), at)
		Ask.SHATTER:
			if is_open() and request.size() == 2 and request[1] < plan.crystals.size():
				_shatter(request[1], at)
		Ask.BOLT:
			if is_open() and request.size() == 5:
				_take_bolt(request[1] == 1, request.decode_u16(2), float(request[4] / BOLT_STEPS), at)

## A friend wants a mission. One at a time: while others are busy with one, that
## is the one to join.
func _begin_for(at_level: int, number: int, kit: MissionPlan.Kit, next: bool, at: Vector3) -> void:
	if _going or is_open() and _somebody_there() and not (next and stage == Stage.LIT and on_island(at)):
		return
	prepare(clampi(at_level, 1, 9999), number, kit)
	_open_offer()
	if inside:
		go()
	else:
		invited.emit()

# --- Reports ---

func report() -> PackedByteArray:
	if not is_open():
		_idle_reports += 1
		if _idle_reports > 4 and _idle_reports % 15 != 0:
			return PackedByteArray()
	else:
		_idle_reports = 0
	_sequence = (_sequence + 1) & 0xffff
	var bytes := PackedByteArray()
	bytes.resize(HEADER)
	bytes.encode_u16(0, _sequence)
	bytes.encode_u8(2, stage)
	if plan == null:
		return bytes
	bytes.encode_u8(3, plan.kit | plan.bay << 2 | int(beaten) << 3)
	bytes.encode_u16(4, plan.level)
	bytes.encode_u32(6, plan.seed_value)
	bytes.encode_u16(10, standing)
	bytes.encode_float(12, elapsed)
	bytes.encode_float(16, world.clock if world != null else 0.0)
	bytes.encode_u16(20, _count)
	_pack_foes(bytes, HEADER, _origin(), GRAIN)
	return bytes

func _origin() -> Vector3:
	return Vector3(plan.middle.x, 0.0, plan.middle.y)

func take_report(bytes: PackedByteArray) -> void:
	if leading or bytes.size() < HEADER or (bytes.size() - HEADER) % ENTRY != 0 or bytes[2] >= Stage.size():
		return
	if bytes[2] == Stage.NONE:
		if is_open() and not _going:
			if inside:
				leave()
			else:
				_close()
		return
	var clock := bytes.decode_float(16)
	var time := bytes.decode_float(12)
	if not is_finite(clock) or not is_finite(time) or bytes[3] & 3 >= MissionPlan.Kit.size():
		return
	if not is_open() or bytes.decode_u16(20) != _count or bytes.decode_u32(6) != plan.seed_value:
		if _going or _journey.travelling:
			return
		_follow(bytes)
	elapsed = time
	beaten = bytes[3] >> 3 & 1 == 1
	if world != null and absf(world.clock - clock) > 0.12:
		world.clock = clock
	_unpack_foes(bytes, HEADER, _origin(), GRAIN)
	_set_crystals(bytes.decode_u16(10))
	if bytes[2] == Stage.LIT and stage == Stage.OPEN:
		_finish()

## The host opened a mission: make the same one here.
func _follow(bytes: PackedByteArray) -> void:
	_drop_offer()
	offer = MissionPlan.make(bytes.decode_u16(4), bytes.decode_u32(6), (bytes[3] & 3) as MissionPlan.Kit, bytes[3] >> 2 & 1)
	if plan != null and plan.bay == offer.bay:
		# Two in a row in the same place: this runner missed one in between.
		if inside:
			leave()
			offer = null
			return
		_drop_world()
	_build_offer()
	_open_offer()
	_count = bytes.decode_u16(20)
	tag = "m%d " % _count
	if inside or Time.get_ticks_msec() < _wants_in:
		_wants_in = 0
		go()
	else:
		invited.emit()

## Hands the lead to the host, or takes it back when playing on alone.
func lead(mine: bool) -> void:
	if mine == leading:
		return
	leading = mine
	if not leading:
		_drop_offer()
		return
	_wants_in = 0
	if is_open() and not inside and not _going:
		_close()

# --- In every game ---

func _physics_process(delta: float) -> void:
	if _runner == null or not is_open():
		return
	if leading:
		_think(delta)
		if not is_open():
			return
	if world != null and (inside or leading):
		var feet := _runner.global_position
		var standing_here := inside and not _runner.carried and _runner.is_on_floor()
		world.advance(delta, feet, standing_here)
		if standing_here:
			var rest := world.rest_below(feet)
			if rest.is_finite():
				_runner.secure(rest)
	_follow_foes(delta)
	if ready() != _was_ready:
		_was_ready = ready()
		if _was_ready and stage == Stage.OPEN and plan.goal != MissionPlan.Goal.CROSSING:
			_say("saved", plan.anchor + Vector3.UP * 2.0, 6.0)
			freed.emit()

func _process(delta: float) -> void:
	if _runner == null or not is_open() or not inside:
		return
	_show_foes(delta, 90.0, plan.anchor + Vector3.UP * 2.2)
