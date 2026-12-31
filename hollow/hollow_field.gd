class_name HollowField
extends Node3D
## A place where the Hollow can be met: what a runner and their magic do to
## them and to the dark crystals they come through. Wellspring is one of those
## places (IslandDefense), a mission is another (MissionRun). One game leads:
## your own, or the host's when you play together. The others follow its reports
## and tell it what their own runner hit.

signal foe_fell(kind: HollowCreature.Kind, way: String)
signal crystal_fell(mine: bool)
signal runner_hurt
## Something for the leading game, when that is somebody else's.
signal asked(request: PackedByteArray)
## Magic of this runner did something that counts. The event is unique, the
## reason is one of MagicRules.rewards.
signal scorched(event: String, reason: String)

enum Ask { WAKE, STRIKE, SHATTER, BOLT, BEGIN, LIGHT }

const Kind := HollowCreature.Kind
const Mood := HollowCreature.Mood
const WAYS := ["dash", "slide", "stomp"]
## How much magic it takes to do the work of one hit with the body, per kind.
## The body stays the stronger weapon, magic has the longer arm.
const TOUGHNESS := [20.0, 40.0, 60.0, 60.0, 30.0, 200.0, 5.0]
const CRYSTAL_TOUGHNESS := 60.0
## How much more they can take with every level of a mission or an attack.
const HARDENING := 0.06
const MOST_HARDENING := 2.2
const REASONS := ["leech", "gazer", "herald", "", "", "", ""]
## The host believes a bolt from this far away.
const BOLT_REACH := 70.0
## Damage travels between games in steps of a half.
const BOLT_STEPS := 2.0
const REACH := 6.5
## A little more than the time between two reports, so nobody stops halfway.
const BETWEEN_REPORTS := 0.115
const ENTRY := 10
const SOUNDS := {
	"fall": preload("res://assets/audio/hollow_fall.wav"),
	"crystal": preload("res://assets/audio/crystal_break.wav"),
	"hurt": preload("res://assets/audio/hollow_hurt.wav"),
	"call": preload("res://assets/audio/hollow_call.wav"),
	"wake": preload("res://assets/audio/mark_wake.wav"),
	"saved": preload("res://assets/audio/isle_saved.wav"),
	"dry": preload("res://assets/audio/well_dry.wav")
}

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
	## The place it guards, for those that have one.
	var home := Vector3.ZERO
	## The crystal it came through.
	var source := -1
	# For the games that follow.
	var goal := Vector3.ZERO
	var pace := 0.0
	var mentioned := true

	func middle() -> Vector3:
		return place + Vector3.UP * HollowCreature.MIDDLE[kind]

## Nobody gets hurt by the Hollow, for the Developer Tools.
static var tame := false

## Every crystal there can be. They only show while they stand.
var crystals: Array[NullCrystal] = []
## One bit for every stone with a crystal on it.
var standing := 0
var foes := {}
var leading := true
## Grows by one every time the island has been saved.
var level := 1
## How many runners the attack is meant for.
var crowd := 1
## It is a weapon that hits right now, so none of it counts as magic.
var by_blade := false
## Gives the places of all other runners.
var others := func() -> Array: return []
## Goes in front of the name of every event, so two places never share one.
var tag := ""
var dice := RandomNumberGenerator.new()

var _runner: SunskipRunner
var _sparks := HollowSparks.new()
var _next_id := 1
var _safe := 0.0
var _dash_echo := 0.0
var _broken := {}
var _crystal_scorch := {}
## Counts every crystal that ever grew, so each of them pays out once.
var _grown := 0
var _birthdays := {}
var _sequence := 0
var _voices: Array[AudioStreamPlayer3D] = []

func _init() -> void:
	dice.randomize()

func gear_up(runner: SunskipRunner) -> void:
	_runner = runner
	_sparks.name = "Sparks"
	add_child(_sparks)
	for i in 6:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Effects"
		voice.unit_size = 9.0
		voice.max_distance = 75.0
		add_child(voice)
		_voices.append(voice)

# --- What every place decides for itself ---

## The ground below a crystal.
func perch(_stone: int) -> Vector3:
	return Vector3.ZERO

## Whether somebody at this point is part of it.
func on_island(_at: Vector3) -> bool:
	return false

## A hit that counts, in the leading game.
func _land(_foe: Foe) -> void:
	pass

func _shatter(_stone: int, _at: Vector3) -> void:
	pass

## What the others have to know, and nothing when nothing happens.
func report() -> PackedByteArray:
	return PackedByteArray()

# --- The body as a weapon ---

func crystals_left() -> int:
	var count := 0
	for i in crystals.size():
		count += standing >> i & 1
	return count

func crystal(stone: int) -> NullCrystal:
	return crystals[stone]

func herald() -> Foe:
	for foe: Foe in foes.values():
		if foe.kind == Kind.HERALD:
			return foe
	return null

func _new_foe() -> Foe:
	return Foe.new()

func add(kind: Kind, at: Vector3) -> Foe:
	var foe := _new_foe()
	foe.id = _next_id
	_next_id = _next_id % 60000 + 1
	foe.kind = kind
	foe.place = at
	foe.goal = at
	foes[foe.id] = foe
	return foe

## Somebody hit one of them. The leading game checks if that is possible.
func _strike(id: int, at: Vector3) -> void:
	var foe: Foe = foes.get(id)
	if foe != null and at.distance_to(foe.middle()) <= REACH:
		_land(foe)

## Looks what the runner touches: from above, at speed, or the wrong way.
func _meet(delta: float) -> void:
	var feet := _runner.global_position
	var tall := _runner.stance.current_height()
	_dash_echo = 0.10 if _runner.mode == RunnerMotor.Mode.DASH else maxf(0.0, _dash_echo - delta)
	for i in crystals.size():
		if standing >> i & 1 == 0 or _broken.has(i):
			continue
		var foot := perch(i)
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
	crystals[index].shatter()
	_splinter_crystal(index)
	asked.emit(PackedByteArray([Ask.SHATTER, index]))

func _hurt(foe: Foe) -> void:
	if tame:
		return
	_safe = 1.15
	var away := (_runner.global_position - foe.middle()) * Vector3(1, 0, 1)
	if away.length() < 0.05:
		away = -_runner.travel_heading
	_runner.shove(away.normalized() * (8.5 if foe.kind == Kind.HERALD else 6.0) + Vector3.UP * 4.4)
	_runner.stamina.spend(0.34)
	_say("hurt", foe.middle(), -3.0)
	runner_hurt.emit()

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
	for i in crystals.size():
		if standing >> i & 1 == 0 or _broken.has(i):
			continue
		var middle := perch(i) + Vector3.UP * NullCrystal.HEIGHT * 0.5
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
	for i in crystals.size():
		if standing >> i & 1 == 1 and not _broken.has(i):
			places.append(perch(i) + Vector3.UP * NullCrystal.HEIGHT * 0.5)
	return places

## Everything within reach of a blast, each like touched() gives it.
func caught(middle: Vector3, reach: float) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for foe: Foe in foes.values():
		if foe.doomed <= 0.0 and foe.mood != Mood.FLEEING and middle.distance_to(foe.middle()) <= reach + HollowCreature.RADIUS[foe.kind]:
			all.append({"foe": foe, "at": foe.middle()})
	for i in crystals.size():
		if standing >> i & 1 == 0 or _broken.has(i):
			continue
		var heart := perch(i) + Vector3.UP * NullCrystal.HEIGHT * 0.5
		var spine := Vector3.UP * NullCrystal.HEIGHT * 0.4
		var point := Geometry3D.get_closest_point_to_segment(middle, heart - spine, heart + spine)
		if middle.distance_to(point) <= reach + 0.4:
			all.append({"crystal": i, "at": point})
	return all

## Magic and weapons have to grow along with the missions.
func hardened() -> float:
	return minf(1.0 + HARDENING * (level - 1), MOST_HARDENING)

func toughness(kind: Kind) -> float:
	# A Herald already gets more lives.
	return TOUGHNESS[kind] * (1.0 if kind == Kind.HERALD else hardened())

## Magic of this runner hit one of them. Whoever fell in the meantime, by the
## same blast, is left alone.
func scorch(found: Dictionary, damage: float) -> void:
	if found.has("foe"):
		if foes.get(found.foe.id) == found.foe and found.foe.doomed <= 0.0:
			_scorch_foe(found.foe, damage)
	elif found.has("crystal"):
		if standing >> found.crystal & 1 == 1 and not _broken.has(found.crystal):
			_scorch_crystal(found.crystal, damage)

## A weapon of this runner hit something. `push` is how hard and which way.
func cut(found: Dictionary, damage: float, _push := Vector3.ZERO) -> void:
	by_blade = true
	scorch(found, damage)
	by_blade = false

func _scorch_foe(foe: Foe, damage: float) -> void:
	foe.scorch += damage
	_runner.mark.flare(0.4)
	if foe.body != null:
		foe.body.struck()
	var event := tag + "foe %d %d" % [foe.id, foe.hits]
	var felled: bool = foe.scorch >= toughness(foe.kind)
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
	if felled and by_blade:
		foe_fell.emit(foe.kind, "blade")
	elif felled:
		scorched.emit(event, REASONS[foe.kind] if last else "herald_hit")

func _scorch_crystal(index: int, damage: float) -> void:
	_crystal_scorch[index] = float(_crystal_scorch.get(index, 0.0)) + damage
	var gone: bool = _crystal_scorch[index] >= CRYSTAL_TOUGHNESS * hardened()
	_sparks.burst(perch(index) + Vector3.UP * 0.9, 0.7)
	if leading:
		if gone:
			_shatter(index, perch(index))
	else:
		_ask_bolt(true, index, damage)
		if gone:
			_broken[index] = Time.get_ticks_msec()
			crystals[index].shatter()
			_splinter_crystal(index)
	if gone:
		_crystal_scorch.erase(index)
		crystal_fell.emit(true)
		if not by_blade:
			scorched.emit(tag + "crystal %d" % _birthdays.get(index, 0), "crystal")

func _ask_bolt(crystal_hit: bool, id: int, damage: float) -> void:
	var request := PackedByteArray([Ask.BOLT, int(crystal_hit), 0, 0, clampi(roundi(damage * BOLT_STEPS), 0, 255)])
	request.encode_u16(2, id)
	asked.emit(request)

## Somebody else's bolt, in the leading game.
func _take_bolt(crystal_hit: bool, id: int, damage: float, at: Vector3) -> void:
	damage = minf(damage, CRYSTAL_TOUGHNESS * hardened())
	if crystal_hit:
		if id >= crystals.size() or standing >> id & 1 == 0 or at.distance_to(perch(id)) > BOLT_REACH:
			return
		_crystal_scorch[id] = float(_crystal_scorch.get(id, 0.0)) + damage
		if _crystal_scorch[id] >= CRYSTAL_TOUGHNESS * hardened():
			_crystal_scorch.erase(id)
			_shatter(id, perch(id))
		return
	var foe: Foe = foes.get(id)
	if foe == null or at.distance_to(foe.middle()) > BOLT_REACH:
		return
	foe.scorch += damage
	if foe.scorch >= toughness(foe.kind):
		_land(foe)

# --- Reports ---

## All of the Hollow behind a header, at this many steps per meter.
func _pack_foes(bytes: PackedByteArray, header: int, origin: Vector3, grain: float) -> void:
	bytes.resize(header + foes.size() * ENTRY)
	var at := header
	for foe: Foe in foes.values():
		bytes.encode_u16(at, foe.id)
		bytes.encode_u8(at + 2, foe.kind << 4 | foe.mood)
		for axis in 3:
			bytes.encode_s16(at + 3 + axis * 2, clampi(roundi((foe.place[axis] - origin[axis]) * grain), -32768, 32767))
		bytes.encode_u8(at + 9, (roundi(wrapf(foe.yaw, 0.0, TAU) / TAU * 31.0) & 31) << 3 | _state_of(foe) & 7)
		at += ENTRY

func _unpack_foes(bytes: PackedByteArray, header: int, origin: Vector3, grain: float) -> void:
	for foe: Foe in foes.values():
		foe.mentioned = false
	for i in (bytes.size() - header) / ENTRY:
		var at := header + i * ENTRY
		var kind := bytes[at + 2] >> 4
		var mood := bytes[at + 2] & 15
		if kind >= Kind.size() or mood >= Mood.size():
			continue
		var id := bytes.decode_u16(at)
		var place := origin + Vector3(bytes.decode_s16(at + 3), bytes.decode_s16(at + 5), bytes.decode_s16(at + 7)) / grain
		var foe: Foe = foes.get(id)
		if foe == null:
			foe = _new_foe()
			foe.id = id
			foe.kind = kind as Kind
			foe.place = place
			foes[id] = foe
		foe.mentioned = true
		foe.goal = place
		foe.pace = foe.place.distance_to(place) / BETWEEN_REPORTS
		foe.mood = mood as Mood
		foe.yaw = (bytes[at + 9] >> 3) / 31.0 * TAU
		_take_state(foe, bytes[at + 9] & 7)
	for foe: Foe in foes.values():
		if not foe.mentioned:
			_remove(foe, true)

## How one of them is doing, in three bits.
func _state_of(foe: Foe) -> int:
	return mini(foe.hits, 7)

func _take_state(foe: Foe, hits: int) -> void:
	if hits < foe.hits and foe.kind == Kind.HERALD:
		_mark_hit(foe)
	foe.hits = hits

# --- What shows ---

## Draws all of them, or none when they are too far away to matter.
func _show_foes(delta: float, reach: float, source: Vector3) -> void:
	for foe: Foe in foes.values():
		if foe.place.distance_to(_runner.global_position) > reach:
			if foe.body != null:
				foe.body.hide()
			continue
		if foe.body == null:
			foe.body = HollowCreature.make(foe.kind)
			foe.body.position = foe.place
			add_child(foe.body)
			if foe.kind == Kind.HERALD:
				ArcaneShow.play("hollow_coming", foe.place, 1.7)
		foe.body.visible = foe.doomed <= 0.0 or foe.kind == Kind.HERALD
		foe.body.position = foe.place
		foe.body.mood = foe.mood
		foe.body.advance(delta, foe.yaw, source)

## The part of every physics step that is the same everywhere.
func _follow_foes(delta: float) -> void:
	if not leading:
		for foe: Foe in foes.values():
			foe.place = foe.place.move_toward(foe.goal, foe.pace * delta)
	_safe = maxf(0.0, _safe - delta)
	for foe: Foe in foes.values():
		foe.doomed = maxf(0.0, foe.doomed - delta)
	if on_island(_runner.global_position):
		_meet(delta)

func _mark_hit(foe: Foe) -> void:
	if foe.body != null:
		foe.body.struck()
	_sparks.burst(foe.middle(), 1.5)
	_sparks.release(foe.middle(), 6)
	ArcaneShow.play("hollow_hit", foe.middle(), 1.5)
	_say("fall", foe.middle(), 1.0, 0.72)
	_say("call", foe.middle(), -4.0, 1.25)

func _burst(foe: Foe) -> void:
	_sparks.burst(foe.middle(), 2.2 if foe.kind == Kind.HERALD else dice.randf_range(0.92, 1.12))
	_sparks.release(foe.middle(), 14 if foe.kind == Kind.HERALD else 3)
	if foe.kind == Kind.HERALD:
		ArcaneShow.play("hollow_herald", foe.middle(), 1.5)
	else:
		ArcaneShow.play("hollow_hit", foe.middle(), 0.95)
	_say("fall", foe.middle(), 2.0 if foe.kind == Kind.HERALD else -3.0, 0.6 if foe.kind == Kind.HERALD else 1.0)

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
	for i in crystals.size():
		var crystal := crystals[i]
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
	var at := perch(index) + Vector3.UP * 0.9
	_sparks.burst(at, 1.8)
	ArcaneShow.play("hollow_crystal", at, 1.0)
	_sparks.release(at, 9)
	_say("crystal", at, 2.0)

func _say(sound: String, at: Vector3, volume := 0.0, pitch := 1.0) -> void:
	for voice in _voices:
		if not voice.playing:
			voice.stream = SOUNDS[sound]
			voice.position = at
			voice.volume_db = volume
			voice.pitch_scale = pitch
			voice.play()
			return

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
