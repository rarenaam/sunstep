class_name CenterWar
extends HollowField
## The war at The Center. The Hollow and the Ashborn keep coming through the
## rifts, wave after wave, for the crystal and for each other. A runner can
## join in for as long as they stay on their feet. Nobody ever wins it: a run
## only has a last wave, and the war goes on.
##
## One game leads, like everywhere else. It moves everybody and counts their
## lives. The health and the boosts of a runner belong to their own game.

signal stage_changed(stage: Stage)
## Three boosts to choose from.
signal offered(boosts: Array[String])
signal wave_cleared(wave: int)
signal went_down
signal back_up
signal ended(result: Result)
## A hit by this runner, for the numbers on the screen.
signal struck(at: Vector3, amount: int, strong: bool)
signal health_changed

enum Stage { IDLE, COMING, FIGHT, BREAK, OVER }

const HEADER := 18
const GRAIN := 24.0
const HEALTH := 100.0
const COMING_SECONDS := 3.2
## How long friends have to choose. Alone there is no hurry.
const BREAK_SECONDS := 15.0
const OVER_SECONDS := 6.0
const FALL_COST := 0.2
const SAFE_SECONDS := 0.85
## The highest place where the fighting reaches a runner.
const ARENA_SOUTH := CenterLayout.SOUTH
## What the body does to them, for those who like their feet better.
const BODY := {"dash": 15.0, "slide": 13.0, "stomp": 26.0}
## How much of their strength they use on each other.
const RIVALRY := 0.6
const MASS := [1.0, 0.8, 5.0, 2.0, 1.2, 8.0, 0.3]
const NONE := -1

class Fighter extends HollowField.Foe:
	var life := 10.0
	var full := 10.0
	## Hit in this game, but not confirmed by the leading one yet.
	var dealt := 0.0
	var push := Vector3.ZERO
	var stun := 0.0
	var sidestep := Vector3.ZERO
	var aim := Vector3.ZERO
	## Another one it goes for, or 0.
	var rival := 0
	var hunting := false
	var look := 0.0
	var combo := 0
	## Whom it already hit in this leap.
	var struck := {}
	## The body of the runner only counts once in a while.
	var bumped := 0.0
	var last_mood := Mood.COMING
	var state := 7
	var ring: MeshInstance3D
	var shown_life := 1.0
	var hurt_at := -10.0

	func share() -> float:
		return clampf((life - dealt) / full, 0.0, 1.0)

class Result:
	var wave := 0
	var cleared := 0
	var kills := 0
	var seconds := 0.0
	var best := false

var stage := Stage.IDLE
var wave := 0
## Grows with every run, so nobody mistakes one for the other.
var run := 0
var haste := 1.0
var boosts := WarBoosts.new()
var health := HEALTH
var down := false
var kills := 0
var seconds := 0.0
var cleared := 0
var best := 0
## The boosts this runner still has to choose from.
var offer: Array[String] = []
var knows_magic := false
## The Developer Tools can start anywhere.
var first_wave := 1
var place: TheCenter
## How many friends are down.
var friends_down := func() -> int: return 0

var _embers := HollowSparks.new()
var _mind := WarMind.new(self)
var _queue: Array[int] = []
var _left := 0
var _total := 0
var _clock := 0.0
var _due := 0.0
var _empty := 0.0
var _spread_turn := 0
var _idle_reports := 0
var _boss_shares := Vector2.ZERO
var _was_here := false
var _joined := false

func setup(runner: SunskipRunner, center: TheCenter) -> void:
	gear_up(runner)
	_embers.ash = true
	add_child(_embers)
	place = center
	_sparks.well = center.heart() if center.is_inside_tree() else CenterLayout.at(Vector2.ZERO, CenterLayout.HEART)
	tag = "center "

func _new_foe() -> HollowField.Foe:
	return Fighter.new()

func on_island(at: Vector3) -> bool:
	return CenterLayout.holds(Vector2(at.x, at.z))

func here() -> bool:
	return _runner != null and on_island(_runner.global_position)

func fighting() -> bool:
	return stage in [Stage.COMING, Stage.FIGHT, Stage.BREAK]

## Whether this runner is part of what goes on.
func taking_part() -> bool:
	return fighting() and here() and not down

func full_health() -> float:
	return HEALTH + boosts.amount("skin")

## How much stronger this runner hits right now, for `edge` or `focus`.
func strength(id: String) -> float:
	var more := 1.0 + boosts.share(id)
	if health < full_health() / 3.0:
		more += boosts.share("grit")
	return more

func left() -> int:
	return _left

func total() -> int:
	return _total

## What the leaders of this wave have left, from 0 to 1. Nothing is -1.
func boss_shares() -> Vector2:
	return _boss_shares

## Everybody they can go for.
func runners() -> Array[Vector3]:
	var list: Array[Vector3] = []
	for at: Vector3 in others.call():
		if on_island(at) and at.z - CenterLayout.CENTER.y < ARENA_SOUTH:
			list.append(at)
	if not down and here() and _runner.global_position.z - CenterLayout.CENTER.y < ARENA_SOUTH:
		list.append(_runner.global_position)
	return list

func friends_here() -> int:
	var count := 0
	for at: Vector3 in others.call():
		count += int(on_island(at))
	return count

# --- Beginning and ending ---

## Into the war.
func enter() -> void:
	if fighting():
		return
	if leading:
		_begin()
	else:
		asked.emit(PackedByteArray([Ask.BEGIN]))

func _begin() -> void:
	if stage != Stage.IDLE and not (stage == Stage.OVER and _clock > 1.0):
		return
	_clear_foes()
	run = run % 250 + 1
	_change_stage(Stage.IDLE)
	_call_wave(maxi(1, first_wave))

func _call_wave(number: int) -> void:
	wave = number
	crowd = clampi(friends_here() + int(here()), 1, 10)
	haste = WarPlan.haste(wave)
	_queue = WarPlan.muster(wave, crowd, dice)
	_total = _queue.size()
	_left = _total
	_due = 0.0
	_change_stage(Stage.COMING)

## For the Developer Tools: straight to a wave, with whatever this runner has.
func skip_to(number: int) -> void:
	if not leading:
		return
	_clear_foes(true)
	if not fighting():
		run = run % 250 + 1
		_change_stage(Stage.IDLE)
	offer.clear()
	_call_wave(maxi(1, number))

## And one more of them, close to the crystal.
func call_one(kind: Kind) -> void:
	if leading and fighting():
		var spot := CenterLayout.push_out(Vector2.from_angle(dice.randf() * TAU) * 13.0, 0.5)
		_enlist(kind, CenterLayout.at(spot, 1.6 if kind in [Kind.GAZER, Kind.HERALD] else 0.0))
		_total += 1

## As many boosts at once, whatever they are.
func lend(count: int) -> void:
	for i in count:
		boosts.take(boosts.offer(dice, knows_magic)[0])
	heal(full_health())
	health_changed.emit()

func finish_wave() -> void:
	if leading and stage in [Stage.COMING, Stage.FIGHT]:
		_queue.clear()
		_clear_foes(true)
		if stage == Stage.COMING:
			_change_stage(Stage.FIGHT)

## This runner stops, for whatever reason. The others fight on.
func leave() -> void:
	if _joined:
		_settle_run()
	_forget_run()
	if leading and friends_here() == 0:
		stop()

## Everything back to how it was before somebody came.
func stop() -> void:
	_queue.clear()
	_clear_foes()
	wave = 0
	_left = 0
	_change_stage(Stage.IDLE)

## This runner has had enough and gets pulled out.
func give_up() -> void:
	if taking_part():
		health = 0.0
		down = true
		health_changed.emit()
		went_down.emit()

func _forget_run() -> void:
	_joined = false
	down = false
	offer.clear()
	boosts.clear()
	health = full_health()
	kills = 0
	cleared = 0
	seconds = 0.0
	health_changed.emit()

func _settle_run() -> void:
	_joined = false
	var result := Result.new()
	result.wave = wave
	result.cleared = cleared
	result.kills = kills
	result.seconds = seconds
	result.best = cleared > best
	best = maxi(best, cleared)
	ended.emit(result)

func _change_stage(next: Stage) -> void:
	if next == stage:
		return
	stage = next
	_clock = 0.0
	if here():
		_live_stage()
	stage_changed.emit(stage)

## What a new stage means for this runner.
func _live_stage() -> void:
	match stage:
		Stage.COMING:
			place.pulse(MarkEmblem.LINE)
			if not _joined:
				_forget_run()
				_joined = true
			elif down:
				down = false
				health = full_health() * 0.6
				_safe = 2.0
				back_up.emit()
			if not offer.is_empty():
				choose(0)
			health_changed.emit()
		Stage.BREAK:
			if _joined:
				cleared = wave
				if not down:
					heal(full_health() * (0.25 + boosts.share("breath")))
				wave_cleared.emit(wave)
				offer = boosts.offer(dice, knows_magic)
				offered.emit(offer)
		Stage.OVER:
			if _joined:
				_settle_run()

func choose(number: int) -> void:
	if number >= offer.size():
		return
	var id := offer[number]
	offer.clear()
	if id == "rest":
		health = full_health()
	else:
		boosts.take(id)
		if id == "skin":
			health += float(WarBoosts.LIST.skin.step)
	health = minf(health, full_health())
	health_changed.emit()

# --- The health of this runner ---

func heal(amount: float) -> void:
	if amount > 0.0 and not down:
		health = minf(full_health(), health + amount)
		health_changed.emit()

## Something took a part of it.
func take(amount: float) -> void:
	if tame or down or not taking_part():
		return
	health = maxf(0.0, health - amount)
	health_changed.emit()
	if health <= 0.0:
		down = true
		went_down.emit()

## They fell off the edge, and the rift brought them back.
func fell_off() -> void:
	if taking_part():
		_safe = 1.5
		take(minf(full_health() * FALL_COST, health - 1.0))

func _hurt_by(foe: Fighter, amount: float, force: float) -> void:
	if tame or _safe > 0.0 or down:
		return
	_safe = SAFE_SECONDS
	var away := (_runner.global_position - foe.middle()) * Vector3(1, 0, 1)
	if away.length() < 0.05:
		away = -_runner.travel_heading
	var spot := CenterLayout.local(Vector2(_runner.global_position.x, _runner.global_position.z))
	if CenterLayout.land().rim(spot.angle()) - spot.length() < 5.0:
		# A blow close to the edge never throws anybody off it.
		away = Vector3(-spot.x, 0.0, -spot.y)
	_runner.shove(away.normalized() * force + Vector3.UP * 2.6)
	_say("hurt", foe.middle(), -4.0)
	take(amount)
	runner_hurt.emit()

# --- What this runner touches ---

func _meet(delta: float) -> void:
	_dash_echo = 0.10 if _runner.mode == RunnerMotor.Mode.DASH else maxf(0.0, _dash_echo - delta)
	if down:
		return
	var feet := _runner.global_position
	var tall := _runner.stance.current_height()
	for foe: Fighter in foes.values():
		foe.bumped = maxf(0.0, foe.bumped - delta)
		if foe.kind == Kind.WARLORD and foe.mood == Mood.CALLING and foe.last_mood == Mood.COILING:
			_feel_slam(foe)
		foe.last_mood = foe.mood
		if foe.doomed > 0.0:
			continue
		var middle := foe.middle()
		var nearest := Vector3(feet.x, clampf(middle.y, feet.y + 0.31, feet.y + maxf(tall - 0.31, 0.32)), feet.z)
		var gap: float = middle.distance_to(nearest) - HollowCreature.RADIUS[foe.kind] - 0.31
		if gap > 0.22:
			continue
		var way := ""
		if _dash_echo > 0.0 or _runner.form != null and _runner.velocity.length() > _runner.form.strike_speed:
			way = "dash"
		elif _runner.mode == RunnerMotor.Mode.SLIDE:
			way = "slide"
		elif not _runner.is_on_floor() and feet.y > middle.y - 0.15 and _runner.velocity.y < 2.5:
			way = "stomp"
		if way != "":
			if foe.bumped <= 0.0:
				_run_into(foe, way)
		elif _runner.form == null and gap < 0.05 and (foe.mood == Mood.LEAPING or foe.kind == Kind.EMBER):
			_hurt_by(foe, WarPlan.damage(foe.kind, wave), 7.5 if foe.kind in [Kind.HERALD, Kind.WARLORD, Kind.BRUTE] else 4.5)

func _run_into(foe: Fighter, way: String) -> void:
	foe.bumped = 0.4
	_safe = maxf(_safe, 0.3)
	if way == "stomp":
		_runner.bounce(8.2)
	elif way == "dash":
		_runner.dash_cooldown_left = minf(_runner.dash_cooldown_left, 0.3)
	_runner.mark.flare(0.6)
	var along := (foe.middle() - _runner.global_position) * Vector3(1, 0, 1)
	_wound(foe, BODY[way] * (1.0 + boosts.share("body")), along.normalized() * 5.0, 0.3, way)

func _feel_slam(foe: Fighter) -> void:
	ArcaneShow.play("fire_ring", foe.place + Vector3.UP * 0.1, 0.9)
	_say("crystal", foe.place, 0.0, 0.55)
	var gap := _runner.global_position - foe.place
	if Vector2(gap.x, gap.z).length() < WarMind.SLAM_REACH and gap.y < 1.3 and _runner.form == null:
		_hurt_by(foe, WarPlan.damage(foe.kind, wave) * 1.2, 9.0)

# --- What this runner does to them ---

func targets() -> PackedVector3Array:
	var places := PackedVector3Array()
	for foe: Fighter in foes.values():
		if foe.doomed <= 0.0 and foe.kind != Kind.EMBER:
			places.append(foe.middle())
	return places

func _scorch_foe(foe: HollowField.Foe, damage: float) -> void:
	_runner.mark.flare(0.4)
	var away := (foe.middle() - _runner.global_position) * Vector3(1, 0, 1)
	_wound(foe as Fighter, damage * strength("focus"), away.normalized() * 4.0, 0.25, "magic")

func cut(found: Dictionary, damage: float, push := Vector3.ZERO) -> void:
	var foe: Fighter = found.get("foe")
	if foe != null and foes.get(foe.id) == foe and foe.doomed <= 0.0:
		_wound(foe, damage, push, clampf(push.length() * 0.04, 0.12, 0.6), "blade")

## One hit by this runner, whatever they hit with.
func _wound(foe: Fighter, damage: float, push: Vector3, stun: float, way: String) -> void:
	if down or not fighting():
		return
	var strong := dice.randf() < 0.05 + boosts.share("luck")
	if strong:
		damage *= 2.0
	damage = maxf(1.0, roundf(damage * dice.randf_range(0.92, 1.08)))
	struck.emit(foe.middle() + Vector3.UP * (HollowCreature.RADIUS[foe.kind] * 0.8), int(damage), strong)
	foe.hurt_at = seconds
	if foe.body != null:
		foe.body.struck()
	var event := tag + "%d %d" % [run, foe.id]
	var fatal := foe.life - foe.dealt <= damage
	if leading:
		_injure(foe, damage, push, stun)
	else:
		foe.dealt += damage
		var request := PackedByteArray()
		request.resize(8)
		request[0] = Ask.BOLT
		request.encode_u16(1, foe.id)
		request.encode_u16(3, clampi(int(damage), 1, 60000))
		request.encode_s8(5, clampi(roundi(push.x * 4.0), -127, 127))
		request.encode_s8(6, clampi(roundi(push.z * 4.0), -127, 127))
		request.encode_u8(7, clampi(roundi(stun * 100.0), 0, 255))
		asked.emit(request)
		if fatal and not _is_boss(foe):
			foe.doomed = 0.9
			_burst(foe)
	if fatal and foe.kind != Kind.EMBER:
		kills += 1
		heal(boosts.amount("drink"))
		foe_fell.emit(foe.kind, way)
		if way == "magic":
			scorched.emit(event, "center_boss" if _is_boss(foe) else "center")

func _is_boss(foe: Fighter) -> bool:
	return foe.kind in [Kind.HERALD, Kind.WARLORD]

## The leading game counts it.
func _injure(foe: Fighter, damage: float, push: Vector3, stun: float) -> void:
	foe.life -= damage
	if foe.life <= 0.0:
		_remove(foe, true)
		return
	foe.push += push / float(MASS[foe.kind])
	foe.push = foe.push.limit_length(14.0)
	if not _is_boss(foe):
		foe.stun = maxf(foe.stun, stun if foe.kind != Kind.BRUTE or stun > 0.3 else 0.0)

# --- What they do to each other, in the leading game ---

## Everybody of the other side it runs into gets hit, once a leap.
func bump(foe: Fighter, reach: float) -> bool:
	var found := false
	var mine := HollowCreature.is_ash(foe.kind)
	for other: Fighter in foes.values():
		if HollowCreature.is_ash(other.kind) == mine or other.kind == Kind.EMBER or foe.struck.has(other.id):
			continue
		var gap: float = foe.middle().distance_to(other.middle()) - HollowCreature.RADIUS[foe.kind] - HollowCreature.RADIUS[other.kind]
		if gap > reach - 0.3:
			continue
		foe.struck[other.id] = true
		found = true
		_clash(foe, other, 1.0)
	return found

func _clash(foe: Fighter, other: Fighter, part: float) -> void:
	var way := ((other.place - foe.place) * Vector3(1, 0, 1)).normalized()
	if other.body != null:
		other.body.struck()
	_injure(other, WarPlan.damage(foe.kind, wave) * RIVALRY * part, way * 5.0, 0.2)

func slam(foe: Fighter) -> void:
	for other: Fighter in foes.values():
		if not HollowCreature.is_ash(other.kind) and other.place.distance_to(foe.place) < WarMind.SLAM_REACH + 0.5:
			_clash(foe, other, 1.4)

func throw_ember(foe: Fighter) -> void:
	var from := foe.middle() + Vector3.UP * 0.35
	var ember := _enlist(Kind.EMBER, from)
	var goal := foe.aim + Vector3.UP * 0.8
	ember.to = (goal - from).normalized() * WarMind.EMBER_SPEED
	ember.yaw = foe.yaw

func runner_near(at: Vector3, reach: float) -> bool:
	for spot in runners():
		if Geometry3D.get_closest_point_to_segment(at, spot + Vector3.UP * 0.3, spot + Vector3.UP * 1.4).distance_to(at) < reach:
			return true
	return false

func fizzle(foe: Fighter) -> void:
	_remove(foe, true)

## A leader calls a few more of its own.
func reinforce(foe: Fighter, kind: Kind, count: int) -> void:
	for i in count:
		if foes.size() >= WarPlan.room(crowd) + 4:
			return
		var spot := CenterLayout.push_out(Vector2(foe.place.x, foe.place.z) - CenterLayout.CENTER + Vector2.from_angle(TAU * i / count + foe.yaw) * 2.4, 0.5)
		_enlist(kind, CenterLayout.at(spot))
		_total += 1

# --- Leading ---

func _enlist(kind: Kind, at: Vector3) -> Fighter:
	var foe := add(kind, at) as Fighter
	foe.full = WarPlan.life(kind, wave, crowd)
	foe.life = foe.full
	foe.seat = dice.randf() * TAU
	foe.rest = dice.randf_range(0.6, 1.8)
	foe.hits = 1
	return foe

func _send_one() -> void:
	var kind := _queue.pop_front() as Kind
	var number := dice.randi() % CenterLayout.GATES.size()
	if WarPlan.side_of(wave) == WarPlan.Side.BOTH:
		# From both ends, so that they meet in the middle.
		number = [3, 4, 6][dice.randi() % 3] if HollowCreature.is_ash(kind) else [0, 1, 5][dice.randi() % 3]
	var out := CenterLayout.gate(number)
	var spot := CenterLayout.push_out(out * 0.97 + Vector2(dice.randf_range(-1.2, 1.2), dice.randf_range(-1.2, 1.2)), 0.5)
	var foe := _enlist(kind, CenterLayout.at(spot, 1.6 if kind in [Kind.GAZER, Kind.HERALD] else 0.0))
	foe.yaw = HollowMind.facing(foe.place, CenterLayout.at(Vector2.ZERO))

func _think(delta: float) -> void:
	_clock += delta
	match stage:
		Stage.IDLE:
			return
		Stage.COMING:
			if _clock > COMING_SECONDS:
				_change_stage(Stage.FIGHT)
		Stage.FIGHT:
			_due -= delta
			while _due <= 0.0 and not _queue.is_empty() and foes.size() < WarPlan.room(crowd):
				_send_one()
				_due += maxf(0.16, 0.9 / (1.0 + 0.09 * wave) / (1.0 + 0.3 * (crowd - 1)))
			_due = maxf(_due, 0.0)
			_left = _queue.size()
			for foe: Fighter in foes.values():
				_left += int(foe.kind != Kind.EMBER)
			if _left == 0:
				_clear_foes()
				_change_stage(Stage.BREAK)
			elif _nobody_stands():
				_change_stage(Stage.OVER)
		Stage.BREAK:
			var chosen := offer.is_empty()
			if friends_here() == 0:
				# Alone there is all the time in the world.
				_clock = minf(_clock, 1.2) if not chosen else _clock
				if chosen and _clock > 2.2:
					_call_wave(wave + 1)
			elif _clock > BREAK_SECONDS:
				_call_wave(wave + 1)
		Stage.OVER:
			if _clock > 0.6 and not foes.is_empty() and Engine.get_physics_frames() % 3 == 0:
				_remove(foes.values()[0], true)
			if _clock > OVER_SECONDS:
				stop()
				return
	for foe: Fighter in foes.values():
		_mind.think(foe, delta)
	_spread()
	# Nobody around at all: the war goes on without being watched.
	_empty = 0.0 if here() or friends_here() > 0 else _empty + delta
	if _empty > 3.0:
		stop()

func _nobody_stands() -> bool:
	var standing_here := int(here() and not down)
	return standing_here + friends_here() - int(friends_down.call()) <= 0

## They leave each other some room.
func _spread() -> void:
	_spread_turn = (_spread_turn + 1) % 3
	var list: Array = foes.values()
	for i in range(_spread_turn, list.size(), 3):
		var foe: Fighter = list[i]
		if foe.kind == Kind.EMBER or foe.span > 0.0 and foe.mood != Mood.COMING:
			continue
		var out := Vector3.ZERO
		for other: Fighter in list:
			if other == foe or other.kind == Kind.EMBER:
				continue
			var gap := (foe.place - other.place) * Vector3(1, 0, 1)
			var room: float = (HollowCreature.RADIUS[foe.kind] + HollowCreature.RADIUS[other.kind]) * 1.15
			if gap.length_squared() < room * room:
				out += gap.normalized() * (room - gap.length()) if gap.length_squared() > 0.0001 else Vector3(0.1, 0, 0.1 * (foe.id % 3 - 1))
		if out != Vector3.ZERO:
			var spot := CenterLayout.push_out(Vector2(foe.place.x + out.x * 0.5, foe.place.z + out.z * 0.5) - CenterLayout.CENTER, HollowCreature.RADIUS[foe.kind] * 0.8)
			foe.place.x = CenterLayout.CENTER.x + spot.x
			foe.place.z = CenterLayout.CENTER.y + spot.y

## Hands the lead to the host, or takes it back when playing on alone.
func lead(mine: bool) -> void:
	if mine == leading:
		return
	leading = mine
	if not leading:
		# Your own run stops where that of the host goes on.
		if _joined:
			_forget_run()
		_clear_foes()
		stage = Stage.IDLE
		_sequence = 0
		return
	for foe: Fighter in foes.values():
		foe.clock = 0.0
		foe.span = 0.0
		foe.rest = 1.0
		foe.mood = Mood.COMING
		foe.goal = foe.place
		foe.dealt = 0.0
	crowd = 1
	_queue.clear()
	if not here():
		stop()

func take_request(request: PackedByteArray, at: Vector3) -> void:
	if not leading or request.is_empty() or not on_island(at):
		return
	match request[0]:
		Ask.BEGIN:
			_begin()
		Ask.BOLT:
			if request.size() == 8:
				var foe: Fighter = foes.get(request.decode_u16(1))
				if foe != null and at.distance_to(foe.middle()) < BOLT_REACH:
					var push := Vector3(request.decode_s8(5), 0, request.decode_s8(6)) / 4.0
					if foe.body != null:
						foe.body.struck()
					_injure(foe, minf(request.decode_u16(3), 4000.0), push, minf(request[7] / 100.0, 0.8))

# --- Reports ---

func _origin() -> Vector3:
	return Vector3(CenterLayout.CENTER.x, CenterLayout.LIFT, CenterLayout.CENTER.y)

func report() -> PackedByteArray:
	if stage == Stage.IDLE:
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
	bytes.encode_u16(3, wave)
	bytes.encode_u8(5, crowd)
	bytes.encode_u8(6, foes.size())
	bytes.encode_u8(7, run)
	bytes.encode_u16(8, _left)
	bytes.encode_u16(10, _total)
	bytes.encode_u8(12, roundi(maxf(_boss_shares.x, 0.0) * 254.0) if _boss_shares.x >= 0.0 else 255)
	bytes.encode_u8(13, roundi(maxf(_boss_shares.y, 0.0) * 254.0) if _boss_shares.y >= 0.0 else 255)
	bytes.encode_u8(14, clampi(roundi(_clock * 10.0), 0, 255))
	bytes.encode_u8(15, 0)
	bytes.encode_u16(16, 0)
	_pack_foes(bytes, HEADER, _origin(), GRAIN)
	return bytes

func take_report(bytes: PackedByteArray) -> void:
	if leading or bytes.size() < HEADER or bytes.size() != HEADER + bytes[6] * ENTRY or bytes[2] >= Stage.size():
		return
	wave = bytes.decode_u16(3)
	crowd = clampi(bytes[5], 1, 10)
	if run != bytes[7]:
		run = bytes[7]
		if _joined:
			_settle_run()
	haste = WarPlan.haste(wave)
	_left = bytes.decode_u16(8)
	_total = bytes.decode_u16(10)
	_boss_shares = Vector2(bytes[12] / 254.0 if bytes[12] < 255 else -1.0, bytes[13] / 254.0 if bytes[13] < 255 else -1.0)
	_unpack_foes(bytes, HEADER, _origin(), GRAIN)
	_change_stage(bytes[2] as Stage)
	_clock = bytes[14] / 10.0

func _state_of(foe: HollowField.Foe) -> int:
	var fighter := foe as Fighter
	if _is_boss(fighter):
		return fighter.combo % 3 + 1
	return clampi(ceili(fighter.life / fighter.full * 7.0), 1, 7)

func _take_state(foe: HollowField.Foe, state: int) -> void:
	var fighter := foe as Fighter
	if fighter.full != WarPlan.life(foe.kind, wave, crowd):
		fighter.full = WarPlan.life(foe.kind, wave, crowd)
		fighter.life = fighter.full
	if _is_boss(fighter):
		fighter.combo = state - 1
		var part := _boss_shares.y if foe.kind == Kind.WARLORD else _boss_shares.x
		fighter.life = fighter.full * maxf(part, 0.001)
		fighter.dealt = 0.0
	elif state != fighter.state:
		fighter.state = state
		fighter.life = fighter.full * state / 7.0
		fighter.dealt = 0.0
	foe.hits = 1

# --- What shows ---

## Dozens of them fall in a minute, so this stays smaller than elsewhere.
func _burst(foe: HollowField.Foe) -> void:
	var ash := HollowCreature.is_ash(foe.kind)
	var great := _is_boss(foe as Fighter)
	if foe.kind == Kind.EMBER:
		_embers.burst(foe.place, 0.45)
		_say("fall", foe.place, -14.0, 1.7)
		return
	(_embers if ash else _sparks).burst(foe.middle(), 2.2 if great else 0.85)
	_sparks.release(foe.middle(), 12 if great else 2)
	if great and not ash:
		ArcaneShow.play("hollow_herald", foe.middle(), 1.4)
	else:
		ArcaneShow.play("hollow_hit", foe.middle(), 1.5 if great else 0.5, Vector3.RIGHT, "ash" if ash else "hollow")
	_say("fall", foe.middle(), 2.0 if great else -7.0, 0.6 if great else (0.82 if ash else 1.0))

# --- In every game ---

func _physics_process(delta: float) -> void:
	if _runner == null:
		return
	var present := here()
	if _was_here and not present:
		leave()
	_was_here = present
	if leading:
		_think(delta)
		_boss_shares = Vector2(-1.0, -1.0)
		for foe: Fighter in foes.values():
			if foe.kind == Kind.HERALD:
				_boss_shares.x = foe.share()
			elif foe.kind == Kind.WARLORD:
				_boss_shares.y = foe.share()
	else:
		_clock += delta
	if _joined and stage == Stage.FIGHT and not down:
		seconds += delta
	if present or not foes.is_empty():
		_follow_foes(delta)
	if present and down and not _runner.carried:
		_keep_away()

## Whoever is down waits at the rift until the next wave.
func _keep_away() -> void:
	var p := CenterLayout.local(Vector2(_runner.global_position.x, _runner.global_position.z))
	if p.y < ARENA_SOUTH + 1.0:
		_runner.global_position.z = CenterLayout.CENTER.y + ARENA_SOUTH + 1.0
		_runner.velocity.z = maxf(_runner.velocity.z, 0.0)

func _process(delta: float) -> void:
	if _runner == null or place == null:
		return
	for foe: Fighter in foes.values():
		if foe.body == null and foe.kind != Kind.EMBER and here():
			_open_for(foe)
	_show_foes(delta, 90.0, place.heart() if place.visible else _sparks.well)
	for foe: Fighter in foes.values():
		foe.shown_life = lerpf(foe.shown_life, foe.share(), 1.0 - exp(-10.0 * delta))
		if foe.kind == Kind.WARLORD and foe.body != null:
			_show_ring(foe)
	place.crystal_target.enabled = stage == Stage.IDLE or stage == Stage.OVER
	place.unrest = move_toward(place.unrest, {Stage.IDLE: 0.25, Stage.COMING: 0.75, Stage.FIGHT: 0.6, Stage.BREAK: 0.35, Stage.OVER: 0.9}[stage], delta * 0.4)

## The rift that somebody came through shows itself.
func _open_for(foe: Fighter) -> void:
	var out := CenterLayout.local(Vector2(foe.place.x, foe.place.z))
	for i in CenterLayout.GATES.size():
		if CenterLayout.gate(i).distance_to(out) < 3.5:
			place.open_gate(i, TheCenter.ASH if HollowCreature.is_ash(foe.kind) else TheCenter.HOLLOW)
			return

## Where the blow of a warlord is going to land.
func _show_ring(foe: Fighter) -> void:
	var coming := foe.mood == Mood.COILING and foe.combo % 3 != 2
	if foe.ring == null:
		if not coming:
			return
		var shape := TorusMesh.new()
		shape.inner_radius = 0.965
		shape.outer_radius = 1.0
		shape.rings = 48
		shape.ring_segments = 4
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = Color("#ffa04c")
		shape.material = light
		foe.ring = MeshInstance3D.new()
		foe.ring.mesh = shape
		foe.ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foe.body.add_child(foe.ring)
	if coming and not foe.ring.visible:
		foe.ring.scale = Vector3.ONE * 0.4
	foe.ring.visible = coming
	foe.ring.position.y = 0.14
	foe.ring.scale = foe.ring.scale.lerp(Vector3(WarMind.SLAM_REACH, 1.0, WarMind.SLAM_REACH), 0.12)
