class_name IslandDefense
extends Node3D
## The attack on Wellspring. One game leads: your own, or the host's when you
## play together. It decides where the Hollow go and what falls. The others
## follow its reports and tell it what their own runner hit.

signal stage_changed(stage: Stage)
signal wave_began(number: int)
signal herald_came
signal foe_fell(kind: HollowCreature.Kind, way: String)
signal crystal_fell(mine: bool)
signal runner_hurt
## This runner was there when the island was saved.
signal held(level: int)
## Something for the leading game, when that is somebody else's.
signal asked(request: PackedByteArray)
## Magic of this runner did something that counts. The event is unique, the
## reason is one of MagicRules.rewards.
signal scorched(event: String, reason: String)

enum Stage { QUIET, WAKING, WAVE, BREATHER, SAVED, LOST }
enum Ask { WAKE, STRIKE, SHATTER, BOLT }

const Kind := HollowCreature.Kind
const Mood := HollowCreature.Mood
const WAYS := ["dash", "slide", "stomp"]
## Which stones carry a crystal in each wave, and which ones join for a group.
const WAVES := [[0], [1, 2], [3, 4, 0]]
const EXTRA := [[2, 3], [0, 4], [1, 2]]

const RESTING := 0.30
const AWAKE := 0.62
const ON_ISLAND := 46.0
const DRAIN := [0.0030, 0.0038, 0.0080]
## The first waves drink a little slower.
const THIRST := [0.72, 0.90, 1.0]
const CRYSTAL_DRAIN := 0.0008
const FOE_WORTH := 0.018
const CRYSTAL_WORTH := 0.06
const WAVE_WORTH := 0.12
const HERALD_HITS := 3
## How much magic it takes to do the work of one hit with the body, per kind.
## The body stays the stronger weapon, magic has the longer arm.
const TOUGHNESS := [20.0, 40.0, 60.0]
const CRYSTAL_TOUGHNESS := 60.0
const REASONS := ["leech", "gazer", "herald"]
## The host believes a bolt from this far away.
const BOLT_REACH := 70.0
const REACH := 6.5
## A little more than the time between two reports, so nobody stops halfway.
const BETWEEN_REPORTS := 0.115
const HEADER := 12
const ENTRY := 10

class Foe:
	var id := 0
	var kind := Kind.LEECH
	var mood := Mood.COMING
	var place := Vector3.ZERO
	var yaw := 0.0
	var hits := 1
	## Struck here. The leading game has the last word on it.
	var doomed := 0.0
	## Magic that has not added up to a hit yet.
	var scorch := 0.0
	var body: HollowCreature
	# For the game that leads.
	var clock := 0.0
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var span := 0.0
	var seat := 0.0
	var rest := 0.0
	var stone := -1
	# For the games that follow.
	var goal := Vector3.ZERO
	var pace := 0.0
	var mentioned := true

	func middle() -> Vector3:
		return place + Vector3.UP * HollowCreature.MIDDLE[kind]

var stage := Stage.QUIET
var wave := 0
## Grows by one every time the island has been saved.
var level := 1
var healed := false
var life := RESTING
## One bit for every stone with a crystal on it.
var standing := 0
var foes := {}
var leading := true
## How many runners the attack is meant for.
var crowd := 1
var mind := HollowMind.new(self)
## Gives the places of all other runners.
var others := func() -> Array: return []

var _runner: SunskipRunner
var _isle: Wellspring
var _sparks := HollowSparks.new()
var _clock := 0.0
var _due := {}
var _next_id := 1
var _safe := 0.0
var _dash_echo := 0.0
var _broken := {}
var _idle_reports := 0
var _herald_here := false
var _crystal_scorch := {}
## Counts every crystal that ever grew, so each of them pays out once.
var _grown := 0
var _birthdays := {}
var _sequence := 0
var _voices: Array[AudioStreamPlayer3D] = []
var _hum := AudioStreamPlayer3D.new()

const SOUNDS := {
	"fall": preload("res://assets/audio/hollow_fall.wav"),
	"crystal": preload("res://assets/audio/crystal_break.wav"),
	"hurt": preload("res://assets/audio/hollow_hurt.wav"),
	"call": preload("res://assets/audio/hollow_call.wav"),
	"wake": preload("res://assets/audio/mark_wake.wav"),
	"saved": preload("res://assets/audio/isle_saved.wav"),
	"dry": preload("res://assets/audio/well_dry.wav")
}

func setup(runner: SunskipRunner, isle: Wellspring, saved_before: int, awakened := true) -> void:
	_runner = runner
	_isle = isle
	_sparks.name = "Sparks"
	add_child(_sparks)
	_sparks.well = well_light()
	for i in 6:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Effects"
		voice.unit_size = 9.0
		voice.max_distance = 75.0
		add_child(voice)
		_voices.append(voice)
	_hum.bus = &"Effects"
	_hum.stream = WorldAmbience.loop(preload("res://assets/audio/hollow_drink.wav"))
	_hum.unit_size = 6.0
	_hum.max_distance = 40.0
	_hum.volume_db = -60.0
	_hum.position = well_light()
	add_child(_hum)
	remember(saved_before, awakened)

## Draws one of everything in front of the camera, too small to see. The
## graphics card then gets ready behind the title screen, instead of in the
## middle of the first fight.
func rehearse(view: Node3D) -> void:
	var props := Node3D.new()
	props.position.z = -3.5
	props.scale = Vector3.ONE * 0.001
	view.add_child(props)
	for kind: Kind in [Kind.LEECH, Kind.GAZER, Kind.HERALD]:
		var body := HollowCreature.make(kind)
		props.add_child(body)
		body.mood = Mood.DRINKING
		body.advance(1.0, 0.0, props.global_position + Vector3.RIGHT * 0.001)
	var crystal := NullCrystal.new()
	props.add_child(crystal)
	crystal.grow()
	_sparks.burst(props.global_position, 0.001)
	_sparks.release(props.global_position, 1)
	for i in 4:
		await get_tree().process_frame
	props.queue_free()

## What this runner's own story says about the island. As long as the mark is
## asleep, nobody has come for the well yet.
func remember(saved_before: int, awakened := true) -> void:
	level = saved_before + 1
	healed = saved_before > 0 or not awakened
	life = 1.0 if healed else RESTING
	_change_stage(Stage.QUIET)
	_offer_well()
	_clear_foes()
	_set_crystals(0)
	_linger()
	_show_life(true)

## Somebody's mark has woken up, and the Hollow followed its light.
func invade() -> void:
	if leading and healed and level == 1 and stage == Stage.QUIET:
		healed = false
		_offer_well()
		_linger()

func fighting() -> bool:
	return stage in [Stage.WAKING, Stage.WAVE, Stage.BREATHER]

func on_island(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_to(Wellspring.WELL) < ON_ISLAND

func crystals_left() -> int:
	var count := 0
	for i in Wellspring.PERCHES.size():
		count += standing >> i & 1
	return count

func crystal(stone: int) -> NullCrystal:
	return _isle.crystals[stone]

func herald() -> Foe:
	for foe: Foe in foes.values():
		if foe.kind == Kind.HERALD:
			return foe
	return null

## How dark the sky is above the island, from 0 to 1.
func gloom() -> float:
	if stage == Stage.QUIET and healed or stage == Stage.SAVED:
		return 0.0
	return lerpf(0.95, 0.55, life)

## Lets the well shine, and with that everything that hunts for light will come.
func wake() -> void:
	if leading:
		_wake()
	else:
		asked.emit(PackedByteArray([Ask.WAKE]))

## Hands the lead to the host, or takes it back when playing on alone.
func lead(mine: bool, saved_before: int, awakened := true) -> void:
	if mine == leading:
		return
	leading = mine
	if not leading:
		_clear_foes()
		_set_crystals(0)
		return
	if stage == Stage.QUIET:
		remember(saved_before, awakened)
		return
	# The host is gone in the middle of a fight. It goes on here.
	for foe: Foe in foes.values():
		foe.clock = 0.0
		foe.span = 0.0
		foe.rest = 1.0
		foe.seat = HollowMind.angle_of(foe.place)
		foe.goal = foe.place
		foe.mood = Mood.COMING
	crowd = 1
	_clock = 0.0
	for i in Wellspring.PERCHES.size():
		_due[i] = 3.0

# --- Leading ---

func _wake() -> void:
	if stage != Stage.QUIET:
		return
	_clear_foes(true)
	_change_stage(Stage.WAKING)

func _think(delta: float) -> void:
	_clock += delta
	match stage:
		Stage.QUIET:
			life = move_toward(life, 1.0, delta * 0.2) if healed else move_toward(life, RESTING, delta * 0.07)
		Stage.WAKING:
			life = move_toward(life, AWAKE, delta * 0.16)
			if _clock > 3.4:
				_begin_wave(1)
		Stage.WAVE:
			_come_through(delta)
			var loss := CRYSTAL_DRAIN * crystals_left()
			for foe: Foe in foes.values():
				if foe.mood == Mood.DRINKING:
					loss += DRAIN[foe.kind]
			life = maxf(0.0, life - loss * THIRST[wave - 1] * (1.0 + 0.07 * mini(level - 1, 8)) / _share() * delta)
			if life <= 0.0:
				_change_stage(Stage.LOST)
				_set_crystals(0)
				_clear_foes(true)
			elif standing == 0 and wave == WAVES.size() and herald() == null:
				_call_herald()
			elif standing == 0 and foes.is_empty():
				_change_stage(Stage.BREATHER)
		Stage.BREATHER:
			life = minf(1.0, life + WAVE_WORTH / 5.0 * delta)
			if _clock > 5.0:
				_begin_wave(wave + 1)
		Stage.SAVED:
			life = move_toward(life, 1.0, delta * 0.32)
			if _clock > 7.0:
				_change_stage(Stage.QUIET)
		Stage.LOST:
			if _clock > 4.0:
				life = 0.02
				_change_stage(Stage.QUIET)
				_linger()
	if stage == Stage.QUIET and not nearest_runner(well_light(), ON_ISLAND).is_finite():
		return
	for foe: Foe in foes.values():
		mind.think(foe, delta)

## A few of them hang around a well that nobody looks after.
func _linger() -> void:
	if healed or not leading:
		return
	for seat: float in [0.5, 2.6]:
		mind.seat(add(Kind.LEECH, Vector3.ZERO), seat)
	mind.seat(add(Kind.GAZER, Vector3.ZERO), 4.1)

func _begin_wave(number: int) -> void:
	wave = number
	crowd = 1
	for at: Vector3 in others.call():
		if on_island(at):
			crowd += 1
	if not on_island(_runner.global_position):
		crowd = maxi(1, crowd - 1)
	var stones: Array = WAVES[number - 1].duplicate()
	stones.append_array(EXTRA[number - 1].slice(0, (crowd - 1) / 2 + (1 if level > 2 else 0)))
	var mask := 0
	for i in stones.size():
		mask |= 1 << int(stones[i])
		_due[stones[i]] = 1.4 + i * 1.6
	_set_crystals(mask)
	_change_stage(Stage.WAVE)

## A group meets more of them, so each one matters less.
func _share() -> float:
	return 1.0 + 0.35 * (crowd - 1)

func _come_through(delta: float) -> void:
	var room := 4 + wave * 2 + (crowd - 1) * 2
	var pace: float = [5.2, 6.4, 7.6][wave - 1] / (1.0 + 0.30 * (crowd - 1)) * maxf(0.55, pow(0.92, level - 1))
	for i in Wellspring.PERCHES.size():
		if standing >> i & 1 == 0:
			continue
		_due[i] -= delta
		if _due[i] > 0.0:
			continue
		if foes.size() >= mini(room, 24):
			_due[i] = 0.6
			continue
		_due[i] = pace * mind.random.randf_range(0.85, 1.15)
		var gazer: bool = i == HollowMind.FLOATING_STONE or mind.random.randf() < [0.25, 0.42, 0.5][wave - 1]
		mind.emerge(Kind.GAZER if gazer else Kind.LEECH, i)

func add(kind: Kind, at: Vector3) -> Foe:
	var foe := Foe.new()
	foe.id = _next_id
	_next_id = _next_id % 60000 + 1
	foe.kind = kind
	foe.place = at
	foe.goal = at
	foes[foe.id] = foe
	return foe

# --- The Herald ---

func _call_herald() -> void:
	var foe := add(Kind.HERALD, well_light() + Vector3.UP * 15.0)
	foe.hits = HERALD_HITS + (crowd - 1) / 2

## Somebody hit one of them. The leading game checks if that is possible.
func _strike(id: int, at: Vector3) -> void:
	var foe: Foe = foes.get(id)
	if foe != null and at.distance_to(foe.middle()) <= REACH:
		_land(foe)

## A hit that counts, in the leading game.
func _land(foe: Foe) -> void:
	if foe.mood == Mood.FLEEING:
		return
	foe.scorch = 0.0
	foe.hits -= 1
	if stage == Stage.WAVE:
		life = minf(1.0, life + FOE_WORTH * (3.0 if foe.kind == Kind.HERALD else 1.0) / _share())
	if foe.hits > 0:
		mind.drive_off(foe)
		_mark_hit(foe)
		return
	_remove(foe, true)
	if foe.kind == Kind.HERALD:
		# Without it the rest of them have nothing to hold on to.
		_clear_foes(true)
		level += 1
		healed = true
		_change_stage(Stage.SAVED)

func _shatter(stone: int, at: Vector3) -> void:
	if standing >> stone & 1 == 0 or at.distance_to(Wellspring.perch(stone)) > REACH:
		return
	life = minf(1.0, life + CRYSTAL_WORTH)
	_set_crystals(standing & ~(1 << stone))

## What another game asks of this one.
func take_request(request: PackedByteArray, at: Vector3) -> void:
	if not leading or request.is_empty():
		return
	match request[0]:
		Ask.WAKE:
			if at.distance_to(well_light()) < 14.0:
				_wake()
		Ask.STRIKE:
			if request.size() == 3:
				_strike(request.decode_u16(1), at)
		Ask.SHATTER:
			if request.size() == 2 and request[1] < Wellspring.PERCHES.size():
				_shatter(request[1], at)
		Ask.BOLT:
			if request.size() == 5:
				_take_bolt(request[1] == 1, request.decode_u16(2), float(request[4]), at)

# --- Magic ---

## The first thing a bolt touches on its way: {"foe": Foe}, {"crystal": int}
## or nothing. Always with "at", the place.
func touched(from: Vector3, to: Vector3, size: float) -> Dictionary:
	var best := {}
	var nearest := INF
	for foe: Foe in foes.values():
		if foe.doomed > 0.0 or foe.mood == Mood.FLEEING:
			continue
		var middle := foe.middle()
		var point := Geometry3D.get_closest_point_to_segment(middle, from, to)
		if point.distance_to(middle) < HollowCreature.RADIUS[foe.kind] + size and from.distance_to(point) < nearest:
			nearest = from.distance_to(point)
			best = {"foe": foe, "at": point}
	for i in _isle.crystals.size():
		if standing >> i & 1 == 0 or _broken.has(i):
			continue
		var middle := Wellspring.perch(i) + Vector3.UP * NullCrystal.HEIGHT * 0.5
		var spine := Vector3.UP * NullCrystal.HEIGHT * 0.4
		var pair := Geometry3D.get_closest_points_between_segments(from, to, middle - spine, middle + spine)
		if pair[0].distance_to(pair[1]) < 0.55 + size and from.distance_to(pair[0]) < nearest:
			nearest = from.distance_to(pair[0])
			best = {"crystal": i, "at": pair[0]}
	return best

## What magic can aim for, as places.
func targets() -> PackedVector3Array:
	var places := PackedVector3Array()
	for foe: Foe in foes.values():
		if foe.doomed <= 0.0 and foe.mood != Mood.FLEEING:
			places.append(foe.middle())
	for i in _isle.crystals.size():
		if standing >> i & 1 == 1 and not _broken.has(i):
			places.append(Wellspring.perch(i) + Vector3.UP * NullCrystal.HEIGHT * 0.5)
	return places

## Everything within reach of a blast, each like touched() gives it.
func caught(middle: Vector3, reach: float) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for foe: Foe in foes.values():
		if foe.doomed <= 0.0 and foe.mood != Mood.FLEEING and middle.distance_to(foe.middle()) <= reach + HollowCreature.RADIUS[foe.kind]:
			all.append({"foe": foe, "at": foe.middle()})
	for i in _isle.crystals.size():
		if standing >> i & 1 == 0 or _broken.has(i):
			continue
		var heart := Wellspring.perch(i) + Vector3.UP * NullCrystal.HEIGHT * 0.5
		var spine := Vector3.UP * NullCrystal.HEIGHT * 0.4
		var point := Geometry3D.get_closest_point_to_segment(middle, heart - spine, heart + spine)
		if middle.distance_to(point) <= reach + 0.4:
			all.append({"crystal": i, "at": point})
	return all

## Magic of this runner hit one of them. Whoever fell in the meantime, by the
## same blast, is left alone.
func scorch(found: Dictionary, damage: float) -> void:
	if found.has("foe"):
		if foes.get(found.foe.id) == found.foe and found.foe.doomed <= 0.0:
			_scorch_foe(found.foe, damage)
	elif found.has("crystal"):
		if standing >> found.crystal & 1 == 1 and not _broken.has(found.crystal):
			_scorch_crystal(found.crystal, damage)

func _scorch_foe(foe: Foe, damage: float) -> void:
	foe.scorch += damage
	_runner.mark.flare(0.4)
	if foe.body != null:
		foe.body.struck()
	var event := "foe %d %d" % [foe.id, foe.hits]
	var felled: bool = foe.scorch >= TOUGHNESS[foe.kind]
	var last := foe.hits <= 1
	if leading:
		if felled:
			_land(foe)
	else:
		_ask_bolt(false, foe.id, damage)
		if felled:
			foe.scorch = 0.0
			if last and foe.kind != Kind.HERALD:
				foe.doomed = 0.9
				_burst(foe)
	if felled:
		scorched.emit(event, REASONS[foe.kind] if last else "herald_hit")

func _scorch_crystal(index: int, damage: float) -> void:
	_crystal_scorch[index] = float(_crystal_scorch.get(index, 0.0)) + damage
	var gone: bool = _crystal_scorch[index] >= CRYSTAL_TOUGHNESS
	_sparks.burst(Wellspring.perch(index) + Vector3.UP * 0.9, 0.7)
	if leading:
		if gone:
			_shatter(index, Wellspring.perch(index))
	else:
		_ask_bolt(true, index, damage)
		if gone:
			_broken[index] = Time.get_ticks_msec()
			_isle.crystals[index].shatter()
			_splinter_crystal(index)
	if gone:
		_crystal_scorch.erase(index)
		crystal_fell.emit(true)
		scorched.emit("crystal %d" % _birthdays.get(index, 0), "crystal")

func _ask_bolt(crystal_hit: bool, id: int, damage: float) -> void:
	var request := PackedByteArray([Ask.BOLT, int(crystal_hit), 0, 0, clampi(roundi(damage), 0, 255)])
	request.encode_u16(2, id)
	asked.emit(request)

## Somebody else's bolt, in the leading game.
func _take_bolt(crystal_hit: bool, id: int, damage: float, at: Vector3) -> void:
	damage = minf(damage, CRYSTAL_TOUGHNESS)
	if crystal_hit:
		if id >= Wellspring.PERCHES.size() or standing >> id & 1 == 0 or at.distance_to(Wellspring.perch(id)) > BOLT_REACH:
			return
		_crystal_scorch[id] = float(_crystal_scorch.get(id, 0.0)) + damage
		if _crystal_scorch[id] >= CRYSTAL_TOUGHNESS:
			_crystal_scorch.erase(id)
			_shatter(id, Wellspring.perch(id))
		return
	var foe: Foe = foes.get(id)
	if foe == null or at.distance_to(foe.middle()) > BOLT_REACH:
		return
	foe.scorch += damage
	if foe.scorch >= TOUGHNESS[foe.kind]:
		_land(foe)

# --- Reports ---

## Everything the others need to know. Empty when nothing has changed for a while.
func report() -> PackedByteArray:
	if stage == Stage.QUIET:
		_idle_reports += 1
		if _idle_reports > 4 and _idle_reports % 15 != 0:
			return PackedByteArray()
	else:
		_idle_reports = 0
	_sequence = (_sequence + 1) & 0xffff
	var bytes := PackedByteArray()
	bytes.resize(HEADER + foes.size() * ENTRY)
	bytes.encode_u16(0, _sequence)
	bytes.encode_u8(2, stage)
	bytes.encode_u8(3, wave)
	bytes.encode_u8(4, mini(level, 255))
	bytes.encode_u8(5, int(healed))
	bytes.encode_u16(6, roundi(life * 65535.0))
	bytes.encode_u8(8, standing)
	bytes.encode_u8(9, foes.size())
	bytes.encode_u16(10, 0)
	var at := HEADER
	var origin := _origin()
	for foe: Foe in foes.values():
		bytes.encode_u16(at, foe.id)
		bytes.encode_u8(at + 2, foe.kind << 4 | foe.mood)
		for axis in 3:
			bytes.encode_s16(at + 3 + axis * 2, clampi(roundi((foe.place[axis] - origin[axis]) * 200.0), -32768, 32767))
		bytes.encode_u8(at + 9, (roundi(wrapf(foe.yaw, 0.0, TAU) / TAU * 31.0) & 31) << 3 | mini(foe.hits, 7))
		at += ENTRY
	return bytes

func take_report(bytes: PackedByteArray) -> void:
	if leading or bytes.size() < HEADER or bytes.size() != HEADER + bytes[9] * ENTRY \
			or bytes[2] >= Stage.size() or bytes[3] > WAVES.size():
		return
	life = bytes.decode_u16(6) / 65535.0
	level = bytes[4]
	healed = bytes[5] == 1
	wave = bytes[3]
	for foe: Foe in foes.values():
		foe.mentioned = false
	var origin := _origin()
	for i in bytes[9]:
		var at := HEADER + i * ENTRY
		var kind := bytes[at + 2] >> 4
		var mood := bytes[at + 2] & 15
		if kind >= Kind.size() or mood >= Mood.size():
			continue
		var id := bytes.decode_u16(at)
		var place := origin + Vector3(bytes.decode_s16(at + 3), bytes.decode_s16(at + 5), bytes.decode_s16(at + 7)) / 200.0
		var foe: Foe = foes.get(id)
		if foe == null:
			foe = Foe.new()
			foe.id = id
			foe.kind = kind as Kind
			foe.place = place
			foes[id] = foe
		foe.mentioned = true
		foe.goal = place
		foe.pace = foe.place.distance_to(place) / BETWEEN_REPORTS
		foe.mood = mood as Mood
		foe.yaw = (bytes[at + 9] >> 3) / 31.0 * TAU
		var hits := bytes[at + 9] & 7
		if hits < foe.hits and foe.kind == Kind.HERALD:
			_mark_hit(foe)
		foe.hits = hits
	for foe: Foe in foes.values():
		if not foe.mentioned:
			_remove(foe, true)
	_set_crystals(bytes[8])
	_change_stage(bytes[2] as Stage)

# --- In every game ---

func _physics_process(delta: float) -> void:
	if _runner == null:
		return
	if leading:
		_think(delta)
	else:
		for foe: Foe in foes.values():
			foe.place = foe.place.move_toward(foe.goal, foe.pace * delta)
	_watch_for_herald()
	_safe = maxf(0.0, _safe - delta)
	for foe: Foe in foes.values():
		foe.doomed = maxf(0.0, foe.doomed - delta)
	if on_island(_runner.global_position):
		_meet(delta)

func _process(delta: float) -> void:
	if _isle == null:
		return
	_show_life(false)
	var drinkers := 0
	var light := well_light()
	var close := _runner.global_position.distance_to(light) < 95.0
	for foe: Foe in foes.values():
		if not close:
			if foe.body != null:
				foe.body.hide()
			continue
		if foe.body == null:
			foe.body = HollowCreature.make(foe.kind)
			foe.body.position = foe.place
			add_child(foe.body)
		foe.body.visible = foe.doomed <= 0.0 or foe.kind == Kind.HERALD
		foe.body.position = foe.place
		foe.body.mood = foe.mood
		foe.body.advance(delta, foe.yaw, light)
		drinkers += int(foe.mood == Mood.DRINKING)
	var volume := -60.0 if drinkers == 0 or not on_island(_runner.global_position) else minf(-4.0, -13.0 + drinkers * 1.6)
	_hum.volume_db = move_toward(_hum.volume_db, volume, delta * 40.0)
	if (_hum.volume_db > -55.0) != _hum.playing:
		_hum.playing = _hum.volume_db > -55.0

## Looks what the runner touches: from above, at speed, or the wrong way.
func _meet(delta: float) -> void:
	var feet := _runner.global_position
	var tall := _runner.stance.current_height()
	_dash_echo = 0.10 if _runner.mode == RunnerMotor.Mode.DASH else maxf(0.0, _dash_echo - delta)
	for i in _isle.crystals.size():
		if standing >> i & 1 == 0 or _broken.has(i):
			continue
		var foot := Wellspring.perch(i)
		if Vector2(feet.x - foot.x, feet.z - foot.z).length() < 0.92 and feet.y > foot.y - 0.6 and feet.y < foot.y + NullCrystal.HEIGHT:
			_break_crystal(i)
	for foe: Foe in foes.values():
		if foe.doomed > 0.0 or foe.mood == Mood.FLEEING:
			continue
		var middle := foe.middle()
		var radius: float = HollowCreature.RADIUS[foe.kind]
		var nearest := Vector3(feet.x, clampf(middle.y, feet.y + 0.31, feet.y + maxf(tall - 0.31, 0.32)), feet.z)
		var gap := middle.distance_to(nearest) - radius - 0.31
		if gap > 0.20:
			continue
		var above := not _runner.is_on_floor() and feet.y > middle.y - 0.15
		if _dash_echo > 0.0 or _runner.form != null and _runner.velocity.length() > _runner.form.strike_speed:
			_hit(foe, "dash")
		elif _runner.form != null:
			# They reach for somebody who is not there.
			continue
		elif _runner.mode == RunnerMotor.Mode.SLIDE and middle.y < feet.y + 1.0:
			_hit(foe, "slide")
		elif above:
			# Still on the way up: the landing is about to come.
			if _runner.velocity.y < 2.5:
				_hit(foe, "stomp")
		elif gap < -0.10 and _safe <= 0.0 and foe.body != null:
			_hurt(foe)

func _hit(foe: Foe, way: String) -> void:
	_safe = maxf(_safe, 0.35)
	if way == "stomp":
		_runner.bounce(8.6 if foe.kind == Kind.HERALD else 7.7)
	elif way == "dash":
		# One dash leads to the next.
		_runner.dash_cooldown_left = minf(_runner.dash_cooldown_left, 0.16)
	_runner.mark.flare(0.8)
	foe_fell.emit(foe.kind, way)
	if leading:
		_strike(foe.id, _runner.global_position)
		return
	# Falls right away here. Should the host disagree, it comes back.
	foe.doomed = 0.9
	if foe.kind != Kind.HERALD:
		_burst(foe)
	var request := PackedByteArray([Ask.STRIKE, 0, 0])
	request.encode_u16(1, foe.id)
	asked.emit(request)

func _break_crystal(index: int) -> void:
	_runner.mark.flare(1.0)
	crystal_fell.emit(true)
	if leading:
		_shatter(index, _runner.global_position)
		return
	_broken[index] = Time.get_ticks_msec()
	_isle.crystals[index].shatter()
	_splinter_crystal(index)
	asked.emit(PackedByteArray([Ask.SHATTER, index]))

func _hurt(foe: Foe) -> void:
	_safe = 1.15
	var away := (_runner.global_position - foe.middle()) * Vector3(1, 0, 1)
	if away.length() < 0.05:
		away = -_runner.travel_heading
	_runner.shove(away.normalized() * (8.5 if foe.kind == Kind.HERALD else 6.0) + Vector3.UP * 4.4)
	_runner.stamina.spend(0.34)
	_say("hurt", foe.middle(), -3.0)
	runner_hurt.emit()

func _mark_hit(foe: Foe) -> void:
	if foe.body != null:
		foe.body.struck()
	_sparks.burst(foe.middle(), 1.5)
	_sparks.release(foe.middle(), 6)
	_say("fall", foe.middle(), 1.0, 0.72)
	_say("call", foe.middle(), -4.0, 1.25)

func _burst(foe: Foe) -> void:
	_sparks.burst(foe.middle(), 2.2 if foe.kind == Kind.HERALD else 1.0)
	_sparks.release(foe.middle(), 14 if foe.kind == Kind.HERALD else 3)
	_say("fall", foe.middle(), 2.0 if foe.kind == Kind.HERALD else -3.0, 0.6 if foe.kind == Kind.HERALD else mind.random.randf_range(0.92, 1.12))

func _remove(foe: Foe, showing: bool) -> void:
	foes.erase(foe.id)
	if showing and (foe.doomed <= 0.0 or foe.kind == Kind.HERALD):
		_burst(foe)
	if foe.body != null:
		foe.body.queue_free()
		foe.body = null

func _clear_foes(showing := false) -> void:
	for foe: Foe in foes.values():
		foe.doomed = 0.0
		_remove(foe, showing)

func _set_crystals(mask: int) -> void:
	for i in _isle.crystals.size():
		var crystal := _isle.crystals[i]
		var wanted := mask >> i & 1 == 1
		if _broken.has(i):
			# Broken here a moment ago. Give the host the time to hear of it.
			if not wanted or Time.get_ticks_msec() - _broken[i] > 1200:
				_broken.erase(i)
			else:
				continue
		if wanted and not crystal.standing:
			_grown += 1
			_birthdays[i] = _grown
			_crystal_scorch.erase(i)
			crystal.grow()
			_say("call", crystal.global_position, -9.0, 1.5)
		elif not wanted and crystal.standing:
			crystal.shatter()
			_splinter_crystal(i)
	standing = mask

func _splinter_crystal(index: int) -> void:
	var at := Wellspring.perch(index) + Vector3.UP * 0.9
	_sparks.burst(at, 1.8)
	_sparks.release(at, 9)
	_say("crystal", at, 2.0)

func _change_stage(next: Stage) -> void:
	if next == stage:
		return
	stage = next
	_clock = 0.0
	_offer_well()
	match next:
		Stage.QUIET:
			wave = 0
		Stage.WAKING:
			_isle.surge(1.0)
			_say("wake", well_light(), 4.0)
		Stage.WAVE:
			wave_began.emit(wave)
		Stage.SAVED:
			_isle.surge(1.6)
			_say("saved", well_light(), 6.0)
			if on_island(_runner.global_position):
				held.emit(maxi(1, level - 1))
		Stage.LOST:
			_say("dry", well_light(), 6.0)
	stage_changed.emit(next)

## The well can only be touched while it is quiet.
func _offer_well() -> void:
	_isle.target.enabled = stage == Stage.QUIET
	_isle.target.prompt = "Call the Hollow back" if healed else "Wake the well"

func _watch_for_herald() -> void:
	var here := herald() != null
	if here and not _herald_here:
		_say("call", well_light() + Vector3.UP * 6.0, 6.0, 0.8)
		herald_came.emit()
	_herald_here = here

func _show_life(at_once: bool) -> void:
	_isle.life = life if at_once else lerpf(_isle.life, life, 0.12)

func _say(sound: String, at: Vector3, volume := 0.0, pitch := 1.0) -> void:
	for voice in _voices:
		if not voice.playing:
			voice.stream = SOUNDS[sound]
			voice.position = at
			voice.volume_db = volume
			voice.pitch_scale = pitch
			voice.play()
			return

# --- Places ---

func _origin() -> Vector3:
	return Vector3(Wellspring.WELL.x, Wellspring.isle().lift, Wellspring.WELL.y)

func well_light() -> Vector3:
	return Vector3(Wellspring.WELL.x, ValleyGround.height_on(Wellspring.isle(), Wellspring.WELL.x, Wellspring.WELL.y) + 2.7, Wellspring.WELL.y)

## The runner closest to a place, or infinity when there is nobody around.
func nearest_runner(at: Vector3, reach: float, height := 9.0) -> Vector3:
	var best := Vector3.INF
	var closest := reach
	var places: Array = others.call()
	places.append(_runner.global_position)
	for place: Vector3 in places:
		var gap := Vector2(place.x - at.x, place.z - at.z).length()
		if gap < closest and absf(place.y - at.y) < height:
			closest = gap
			best = place
	return best
