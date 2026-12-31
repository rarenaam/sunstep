class_name IslandDefense
extends HollowField
## The attack on Wellspring. One game leads: your own, or the host's when you
## play together. It decides where the Hollow go and what falls. The others
## follow its reports and tell it what their own runner hit.

signal stage_changed(stage: Stage)
signal wave_began(number: int)
signal herald_came
## This runner was there when the island was saved.
signal held(level: int)

enum Stage { QUIET, WAKING, WAVE, BREATHER, SAVED, LOST }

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
const HEADER := 12
## Steps per meter in a report.
const GRAIN := 200.0

var stage := Stage.QUIET
var wave := 0
## The island has all of its color and nobody is after it.
var healed := false
var life := RESTING
## Somebody only wants to see a part of it again. Nobody gets anything for it.
var showing := false
var mind := HollowMind.new(self)

var _isle: Wellspring
var _clock := 0.0
var _due := {}
var _idle_reports := 0
var _herald_here := false
var _hum := AudioStreamPlayer3D.new()

func setup(runner: SunskipRunner, isle: Wellspring, saved_before: int, awakened := true) -> void:
	gear_up(runner)
	_isle = isle
	crystals = isle.crystals
	_sparks.well = well_light()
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
	showing = false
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

func perch(stone: int) -> Vector3:
	return Wellspring.perch(stone)

func on_island(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_to(Wellspring.WELL) < ON_ISLAND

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
	for i in crystals.size():
		_due[i] = 3.0

# --- For the Developer Tools ---

## Plays "waking", "herald", "saved" or "lost" once more. remember() ends it.
func show_again(which: String) -> void:
	remember(0, true)
	showing = true
	match which:
		"waking":
			_wake()
		"herald":
			call_wave(WAVES.size() + 1)
		"saved":
			life = 0.14
			healed = true
			_clear_foes()
			_change_stage(Stage.SAVED)
		"lost":
			life = 0.10
			_change_stage(Stage.LOST)

## Goes to this wave at once. After the last one comes the Herald.
func call_wave(number: int) -> void:
	_clear_foes(true)
	_set_crystals(0)
	healed = false
	life = maxf(life, AWAKE)
	stage = Stage.QUIET
	if number <= WAVES.size():
		_begin_wave(maxi(1, number))
		return
	wave = WAVES.size()
	_change_stage(Stage.WAVE)
	_call_herald()

## The next part of the attack, whatever is still standing.
func hurry_on() -> void:
	call_wave(wave + 1 if stage in [Stage.WAVE, Stage.BREATHER] else 1)

## One more of them, out of the stone that is closest to the runner.
func call_one(kind: Kind) -> void:
	var best := 0
	for i in crystals.size():
		if perch(i).distance_to(_runner.global_position) < perch(best).distance_to(_runner.global_position):
			best = i
	mind.emerge(kind, best)

func decide(won: bool) -> void:
	_clear_foes(true)
	_set_crystals(0)
	if not fighting():
		stage = Stage.WAVE
	if won:
		level += 1
		healed = true
	else:
		healed = false
		life = 0.0
	_change_stage(Stage.SAVED if won else Stage.LOST)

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
	for i in crystals.size():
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

# --- The Herald ---

func _call_herald() -> void:
	var foe := add(Kind.HERALD, well_light() + Vector3.UP * 15.0)
	foe.hits = HERALD_HITS + (crowd - 1) / 2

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
	if standing >> stone & 1 == 0 or at.distance_to(perch(stone)) > REACH:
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
			if request.size() == 2 and request[1] < crystals.size():
				_shatter(request[1], at)
		Ask.BOLT:
			if request.size() == 5:
				_take_bolt(request[1] == 1, request.decode_u16(2), float(request[4] / BOLT_STEPS), at)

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
	bytes.resize(HEADER)
	bytes.encode_u16(0, _sequence)
	bytes.encode_u8(2, stage)
	bytes.encode_u8(3, wave)
	bytes.encode_u8(4, mini(level, 255))
	bytes.encode_u8(5, int(healed))
	bytes.encode_u16(6, roundi(life * 65535.0))
	bytes.encode_u8(8, standing)
	bytes.encode_u8(9, foes.size())
	bytes.encode_u16(10, 0)
	_pack_foes(bytes, HEADER, _origin(), GRAIN)
	return bytes

func take_report(bytes: PackedByteArray) -> void:
	if leading or bytes.size() < HEADER or bytes.size() != HEADER + bytes[9] * ENTRY \
			or bytes[2] >= Stage.size() or bytes[3] > WAVES.size():
		return
	life = bytes.decode_u16(6) / 65535.0
	level = bytes[4]
	healed = bytes[5] == 1
	wave = bytes[3]
	_unpack_foes(bytes, HEADER, _origin(), GRAIN)
	_set_crystals(bytes[8])
	_change_stage(bytes[2] as Stage)

# --- In every game ---

func _physics_process(delta: float) -> void:
	if _runner == null:
		return
	if leading:
		_think(delta)
	_watch_for_herald()
	_follow_foes(delta)

func _process(delta: float) -> void:
	if _isle == null:
		return
	_show_life(false)
	var drinkers := 0
	var light := well_light()
	_show_foes(delta, 95.0 + ON_ISLAND if _runner.global_position.distance_to(light) < 95.0 else 0.0, light)
	for foe: Foe in foes.values():
		drinkers += int(foe.mood == Mood.DRINKING and foe.body != null and foe.body.visible)
	var volume := -60.0 if drinkers == 0 or not on_island(_runner.global_position) else minf(-4.0, -13.0 + drinkers * 1.6)
	_hum.volume_db = move_toward(_hum.volume_db, volume, delta * 40.0)
	if (_hum.volume_db > -55.0) != _hum.playing:
		_hum.playing = _hum.volume_db > -55.0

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
			ArcaneShow.play("well_held", Vector3(Wellspring.WELL.x, Wellspring.floor_at(Wellspring.WELL) + 0.05, Wellspring.WELL.y), 2.6)
			_say("saved", well_light(), 6.0)
			if not showing and on_island(_runner.global_position):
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

# --- Places ---

func _origin() -> Vector3:
	return Vector3(Wellspring.WELL.x, Wellspring.isle().lift, Wellspring.WELL.y)

func well_light() -> Vector3:
	return Vector3(Wellspring.WELL.x, ValleyGround.height_on(Wellspring.isle(), Wellspring.WELL.x, Wellspring.WELL.y) + 2.7, Wellspring.WELL.y)
