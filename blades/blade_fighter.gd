class_name BladeFighter
extends Node
## Fighting with a weapon, everywhere a runner can come. The left mouse button
## swings and swings on, the right one is a heavy blow, and in the air the
## weapon comes down with you. Every number of a weapon is in Armory, every
## swing is a StrikeClip. Magic and a weapon take turns in the same hands.

signal drawn_changed(on: bool)
signal weapon_changed(id: String)
## Friends see it too: the number of the clip in Armory.moves(), how fast it
## goes, where it begins and whether it waits for the ground.
signal swung(move: int, pace: float, from: float, stop: float)
signal hit_landed(count: int, heavy: bool)
signal too_tired

const HEAVY_STAMINA := 0.17
## From the click to the hit, whatever the weapon weighs.
const WIND_UP := [0.20, 0.36]
const ASSIST := 1.05
const PLUNGE_ROOM := 1.5
const PLUNGE_SPEED := 17.0
const PLUNGE_WAIT := 0.86
const SWING := preload("res://assets/audio/blade_swing.wav")
const HEAVY := preload("res://assets/audio/blade_heavy.wav")
const HIT := preload("res://assets/audio/blade_hit.wav")
const DRAW := preload("res://assets/audio/blade_draw.wav")
const SLAM := preload("res://assets/audio/blade_slam.wav")

var weapon := ""
var drawn := false
var blade: HeldBlade
## Nothing can be swung while this says so: a page, a rift, a scene.
var blocked := func() -> bool: return false
## Whoever can be hit where the runner is now.
var field := func() -> HollowField: return null
## How hard this runner hits with any weapon.
var might := func() -> float: return 1.0
var war: CenterWar
var magic: MagicCaster

var _runner: SunskipRunner
var _camera: FollowCamera
var _step := 0
var _clip: StrikeClip
var _time := 0.0
var _pace := 1.0
var _heavy := false
var _plunging := false
var _landed := false
var _yaw := 0.0
var _already := {}
var _hits := 0
var _queued := ""
var _queue_left := 0.0
var _since := 99.0
var _held := false
var _voices: Array[AudioStreamPlayer3D] = []

func setup(runner: SunskipRunner, camera: FollowCamera, caster: MagicCaster) -> void:
	_runner = runner
	_camera = camera
	magic = caster
	Armory.prepare()
	blade = HeldBlade.wear(runner.visual)
	for i in 3:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Effects"
		voice.unit_size = 7.0
		add_child(voice)
		_voices.append(voice)
	magic.mode_changed.connect(func(on: bool) -> void:
		if on:
			draw(false))
	runner.repositioned.connect(_stop)

## Another weapon, or none.
func take(id: String) -> void:
	if id == weapon:
		return
	weapon = id if Armory.has(id) else ""
	_stop()
	blade.take(weapon)
	if weapon.is_empty():
		draw(false)
	weapon_changed.emit(weapon)

func able() -> bool:
	return not weapon.is_empty()

func draw(on: bool) -> void:
	on = on and able()
	if on == drawn:
		return
	drawn = on
	_stop()
	blade.draw(on)
	_runner.visual.wielding = 1.0 if on else 0.0
	if on:
		if magic != null:
			magic.turn(false)
		_say(DRAW, -8.0)
	drawn_changed.emit(on)

func busy() -> bool:
	return _clip != null

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not able() or blocked.call():
		_held = false
		return
	if event.is_action_pressed("draw_weapon") and not event.is_echo():
		draw(not drawn)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("cast_magic"):
		_held = false
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	elif event.is_action_pressed("cast_magic"):
		if drawn:
			_held = true
			swing()
		elif not magic.active and not magic.able():
			# Somebody without magic has only one thing to raise.
			draw(true)
		else:
			return
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("heavy_blow") and drawn:
		swing(true)
		get_viewport().set_input_as_handled()

## Asks for a swing. During another one it waits for its turn.
func swing(heavy := false) -> void:
	if not drawn or _runner.carried or blocked.call() or _runner.form != null or _runner.mode == RunnerMotor.Mode.SWIM:
		return
	if war != null and war.here() and war.down:
		return
	if _clip != null:
		if not _plunging:
			_queued = "heavy" if heavy else "light"
			_queue_left = 0.45
		return
	_begin(heavy)

func _begin(heavy: bool) -> void:
	var about := Armory.about(weapon)
	if not _runner.is_on_floor() and _runner._room_below(PLUNGE_ROOM + 0.2) > PLUNGE_ROOM and _runner.mode in [RunnerMotor.Mode.AIR, RunnerMotor.Mode.DASH]:
		_plunge()
		return
	if heavy:
		if _runner.stamina.ratio() < HEAVY_STAMINA * 0.6 and not _runner.stamina.endless:
			too_tired.emit()
			return
		_runner.stamina.spend(HEAVY_STAMINA)
	if _since > 0.75 or heavy:
		_step = 0
	var name: String = about.heavy if heavy else about.combo[_step % about.combo.size()]
	_step += 0 if heavy else 1
	_heavy = heavy
	_clip = Armory.clip(name)
	_pace = float(about.heavy_pace if heavy else about.pace) * _quickness()
	# Skips the part of the wind-up that would feel like waiting.
	_time = maxf(0.0, _clip.accent - float(WIND_UP[int(heavy)]) * _pace)
	_start(name, INF)
	_say(HEAVY if heavy else SWING, -6.0, randf_range(0.94, 1.08) * clampf(float(about.pace), 0.85, 1.25))
	_turn()
	_step_in()

## One move without a fight, for the Developer Tools.
func show_move(name: String) -> void:
	_runner.visual.swing(Armory.clip(name), float(Armory.about(weapon).pace), 0.0, INF)
	_say(SWING, -9.0, randf_range(0.94, 1.08))

func _start(name: String, stop: float) -> void:
	_already.clear()
	_hits = 0
	_landed = false
	_runner.visual.swing(_clip, _pace, _time, stop)
	swung.emit(Armory.moves().find(name), _pace, _time, stop)

func _quickness() -> float:
	return 1.0 + (war.boosts.share("hands") if _in_war() else 0.0)

func _in_war() -> bool:
	return war != null and war.taking_part()

func reach() -> float:
	var about := Armory.about(weapon)
	return float(about.reach) * (1.0 + (war.boosts.share("reach") if _in_war() else 0.0))

## Straight down, weapon first. It hits everybody around the landing.
func _plunge() -> void:
	_clip = Armory.clip(Armory.PLUNGE)
	_plunging = true
	_heavy = true
	_pace = 1.5
	_time = 0.55
	_start(Armory.PLUNGE, PLUNGE_WAIT)
	_say(HEAVY, -6.0, 1.1)
	_turn()
	_runner.velocity.x *= 0.55
	_runner.velocity.z *= 0.55
	_runner.velocity.y = -PLUNGE_SPEED

## Faces whoever is closest to where the camera looks.
func _turn() -> void:
	var look := -_camera.view.global_basis.z
	_yaw = atan2(-look.x, -look.z)
	var best := INF
	for at in _targets():
		var gap := at - _runner.global_position
		var flat := Vector2(gap.x, gap.z).length()
		if flat > reach() + 2.2 or absf(gap.y - 1.0) > 2.6:
			continue
		var turn := absf(angle_difference(_yaw, atan2(-gap.x, -gap.z)))
		var worth := flat * 0.5 + turn * 2.4
		if turn < ASSIST and worth < best:
			best = worth
			look = gap
	_yaw = atan2(-look.x, -look.z)
	_runner.aim_at(_yaw, 0.5 / _pace + 0.15)
	_runner.visual.twist = 0.0

## A small step towards the target, or into the empty air.
func _step_in() -> void:
	if not _runner.is_on_floor():
		return
	var way := Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	var room := 3.0
	for at in _targets():
		var gap := (at - _runner.global_position) * Vector3(1, 0, 1)
		if gap.normalized().dot(way) > 0.8:
			room = minf(room, gap.length() - 1.25)
	if room > 0.15 and _runner.velocity.dot(way) < 5.0:
		_runner.velocity += way * clampf(room * 2.4, 0.0, 4.2 if not _heavy else 5.5)

func _targets() -> PackedVector3Array:
	var place: HollowField = field.call()
	return place.targets() if place != null else PackedVector3Array()

func _physics_process(delta: float) -> void:
	if _runner == null:
		return
	_since += delta
	_queue_left -= delta
	_runner.burden = 1.0
	if drawn and (_runner.form != null or _runner.flying):
		draw(false)
	if _clip == null:
		if _held and drawn and not blocked.call():
			swing()
		return
	if _runner.carried or blocked.call():
		_stop()
		return
	if _plunging and not _landed:
		_fall(delta)
		return
	_time += delta * _pace
	if not _plunging:
		_runner.burden = 0.45 if _heavy else 0.72
		if absf(_time - _clip.accent) < 0.07 * maxf(1.0, _pace):
			_reach_out()
	if _time >= _clip.link + (0.05 if _heavy else 0.0) or _runner.mode in [RunnerMotor.Mode.DASH, RunnerMotor.Mode.SLIDE] and _time > _clip.accent:
		var next := _queued if _queue_left > 0.0 else ("light" if _held else "")
		_since = 0.0
		_end()
		if next != "":
			_begin(next == "heavy")

func _fall(delta: float) -> void:
	_time = minf(_time + delta * _pace, PLUNGE_WAIT)
	if _runner.mode in [RunnerMotor.Mode.VAULT, RunnerMotor.Mode.MANTLE, RunnerMotor.Mode.WALL_RUN, RunnerMotor.Mode.SWIM]:
		_stop()
		return
	if not _runner.is_on_floor():
		_runner.velocity.y = minf(_runner.velocity.y, -PLUNGE_SPEED * 0.8)
		return
	_landed = true
	_time = _clip.accent
	_pace = 1.35
	_runner.visual.swing(_clip, _pace, _time)
	swung.emit(Armory.moves().find(Armory.PLUNGE), _pace, _time, INF)
	_say(SLAM, -2.0)
	ArcaneMoves.landing(_runner.global_position, 14.0)
	var about := Armory.about(weapon)
	_wound(_runner.global_position + Vector3.UP * 0.6, reach() + 0.9, 360.0, float(about.heavy_damage) * 0.85 * _weight(), float(about.heavy_push))

func _weight() -> float:
	return 1.0 + (war.boosts.share("weight") if _in_war() else 0.0)

## The moment the weapon goes through whatever is in front of it.
func _reach_out() -> void:
	var about := Armory.about(weapon)
	var damage := float(about.heavy_damage) * _weight() if _heavy else float(about.damage)
	_wound(_runner.global_position + Vector3.UP * 0.95, reach() * (1.12 if _heavy else 1.0), about.heavy_arc if _heavy else about.arc, damage, about.heavy_push if _heavy else about.push)

func _wound(from: Vector3, far: float, arc: float, damage: float, push: float) -> void:
	var place: HollowField = field.call()
	if place == null:
		return
	if _in_war():
		damage *= war.strength("edge")
	damage *= might.call()
	var count := 0
	for found in place.caught(from, far):
		var key: Variant = found.foe if found.has("foe") else found.crystal
		var gap: Vector3 = found.at - from
		if _already.has(key) or absf(gap.y) > 2.3:
			continue
		var flat := Vector3(gap.x, 0.0, gap.z)
		var turn := absf(angle_difference(_yaw, atan2(-gap.x, -gap.z)))
		# Whoever stands against you is always in front of the weapon.
		if turn > deg_to_rad(arc * 0.5) and flat.length() > 0.9:
			continue
		_already[key] = true
		count += 1
		place.cut(found, damage, flat.normalized() * push)
	if count > 0:
		if _hits == 0:
			_say(HIT, -5.0, randf_range(0.92, 1.1) * (0.8 if _heavy else 1.0))
			hit_landed.emit(count, _heavy)
		_hits += count

func _end() -> void:
	_clip = null
	_plunging = false
	_queued = ""

func _stop() -> void:
	_end()
	_held = false
	_step = 0
	if _runner != null:
		_runner.burden = 1.0
		_runner.visual.drop_swing()

func _say(sound: AudioStream, volume: float, pitch := 1.0) -> void:
	for voice in _voices:
		if not voice.playing:
			voice.stream = sound
			voice.position = _runner.global_position + Vector3.UP
			voice.volume_db = volume
			voice.pitch_scale = pitch
			voice.play()
			return
