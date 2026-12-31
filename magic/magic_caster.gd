class_name MagicCaster
extends Node3D
## Magic as a way to fight. It is a mode of its own next to moving and touching:
## switched on, the left mouse button throws the chosen ability. All numbers of
## an ability come from its MagicAbility.

## Somebody has to tell the friends: the number of the ability in MagicRules,
## and what is special about it (see Trait).
signal thrown(number: int, from: Vector3, way: Vector3, traits: int)
signal mode_changed(on: bool)
## Too little energy for the ability.
signal short_of_energy
signal landed_hit

enum Trait { WIDE = 1, ASTRAL = 2 }

const CAST_SOUND := preload("res://assets/audio/fire_cast.wav")
const DRY_SOUND := preload("res://assets/audio/fire_dry.wav")
const READY := 6
## How far from the middle of the screen the aim still finds somebody.
const ASSIST_DEGREES := 5.0
## How fast a bolt can turn after its target, in degrees per second.
const HOMING := 75.0
## From the click to the throw, so the hand is already on its way.
const WIND_UP := 0.07

var mastery: MagicMastery
## Magic is the active way to fight.
var active := false
var chosen := "fireball"
var energy := 100.0
var cooldown := 0.0
## Magic costs nothing, for the Developer Tools.
var endless := false
## How much faster the energy comes back, for a while.
var flow := 1.0
## Nothing can be cast while this says so: a page, a rift, a scene.
var blocked := func() -> bool: return false

var _runner: SunskipRunner
var _camera: FollowCamera
var _defense: IslandDefense
## The Hollow of a mission, when the runner is in one.
var missions: MissionRun
var war: CenterWar
var _pools := {}
var _flying: Array[MagicBolt] = []
var _goals := {}
var _pending := -1.0
var _since_cast := 99.0
var _held := false
var _voice := AudioStreamPlayer3D.new()
var _glow := MeshInstance3D.new()
var _glow_finish := ShaderMaterial.new()
var _charge := 0.0

## Whoever can be hit where the runner is now.
func field() -> HollowField:
	if war != null and war.here():
		return war
	return missions if missions != null and missions.inside else _defense

func setup(runner: SunskipRunner, camera: FollowCamera, defense: IslandDefense, magic: MagicMastery) -> void:
	_runner = runner
	_camera = camera
	_defense = defense
	mastery = magic
	energy = mastery.rules.energy
	mastery.restored.connect(func() -> void: turn(false))
	for ability in mastery.rules.abilities:
		if ability.effect != null:
			_pools[ability.id] = []
			for i in READY:
				_make(ability)
	_voice.bus = &"Effects"
	_voice.unit_size = 7.0
	_voice.max_polyphony = 3
	add_child(_voice)
	_glow_finish.shader = Fireball.FLAMES
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color(0.75, 0.0, 0.0))
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		surface.set_uv(corner)
		surface.add_vertex(Vector3(corner.x * 2.0 - 1.0, corner.y * 2.0 - 1.0, 0.0))
	_glow.mesh = surface.commit()
	_glow.material_override = _glow_finish
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.extra_cull_margin = 0.5
	_glow.top_level = true
	_glow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_glow)
	_glow.hide()

func ability() -> MagicAbility:
	return mastery.rules.find(chosen)

## Whether there is any magic to fight with.
func able() -> bool:
	return mastery != null and mastery.has(chosen) and ability().effect != null

## What makes the next throw special.
func traits() -> int:
	var sum := 0
	if ability().wide_at(mastery.reach()):
		sum |= Trait.WIDE
	if _runner.form != null:
		sum |= Trait.ASTRAL
	return sum

## The energy that the next throw takes.
func price() -> float:
	if endless:
		return 0.0
	return ability().cost * (_runner.form.cost_factor if _runner.form != null else 1.0)

func turn(on: bool) -> void:
	on = on and able()
	if on == active:
		return
	active = on
	_held = false
	mode_changed.emit(on)

## Draws everything once behind the title screen, so the first cast is smooth.
func rehearse(view: Node3D) -> void:
	var bolts: Array[MagicBolt] = []
	for id: String in _pools:
		bolts.append(_pools[id][0])
	for i in 4:
		for bolt in bolts:
			if not bolt.flying:
				bolt.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), view.global_position - view.global_basis.z * 3.5)
				bolt.show()
		await get_tree().process_frame
	for bolt in bolts:
		if not bolt.flying:
			bolt.global_transform = Transform3D.IDENTITY
			bolt.hide()

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not able() or blocked.call():
		_held = false
		return
	if event.is_action_pressed("magic_mode") and not event.is_echo():
		turn(not active)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cast_magic") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# The first click only raises the hand.
		if active:
			_held = true
			cast()
		else:
			turn(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("cast_magic"):
		_held = false

## Starts a throw. Returns false when it is too early or the energy is gone.
func cast() -> bool:
	var what := ability()
	if not active or not able() or cooldown > 0.0 or _pending >= 0.0 or _runner.carried or blocked.call():
		return false
	if energy < price():
		_say(DRY_SOUND, -6.0)
		cooldown = 0.35
		short_of_energy.emit()
		return false
	energy -= price()
	cooldown = what.cooldown
	_since_cast = 0.0
	_pending = WIND_UP
	var way := _aim_point(what) - _runner.global_position - Vector3.UP * 1.3
	_runner.aim_at(atan2(-way.x, -way.z))
	_runner.visual.cast(atan2(way.y, Vector2(way.x, way.z).length()))
	_charge = 1.0
	return true

func _physics_process(delta: float) -> void:
	if _runner == null:
		return
	cooldown = maxf(0.0, cooldown - delta)
	_since_cast += delta
	if _since_cast > mastery.rules.recovery_delay:
		energy = minf(mastery.rules.energy, energy + mastery.rules.recovery * flow * delta)
	if active and not able():
		turn(false)
	if _pending >= 0.0:
		_pending -= delta
		if _pending < 0.0:
			_throw()
	elif _held and active and cooldown <= 0.0 and energy >= price():
		cast()
	for bolt: MagicBolt in _flying.duplicate():
		_advance(bolt, delta)

func _throw() -> void:
	var what := ability()
	var from := _runner.visual.hand_place()
	var body := _runner.global_position + Vector3.UP * 1.25
	# Never starts on the other side of a wall.
	var arm := _ray(body, from)
	if not arm.is_empty():
		from = body
	var goal := _aim_point(what)
	var way := (goal - from).normalized()
	var bolt := _take(what)
	bolt.borrowed = false
	var special := traits()
	_charge_up(bolt, special)
	bolt.launch(from, way)
	_goals[bolt] = goal if _near_target(goal) else Vector3.INF
	_flying.append(bolt)
	_say(CAST_SOUND, -3.0)
	_runner.mark.flare(0.7)
	thrown.emit(mastery.rules.abilities.find(what), from, way, special)

## Nothing that was thrown is still on its way.
func idle() -> bool:
	return _flying.is_empty() and _pending < 0.0

## Magic of a friend. It only has to look right.
func show_other(number: int, from: Vector3, way: Vector3, special := 0) -> void:
	if number >= mastery.rules.abilities.size() or mastery.rules.abilities[number].effect == null:
		return
	var bolt := _take(mastery.rules.abilities[number])
	bolt.borrowed = true
	_charge_up(bolt, special)
	bolt.launch(from, way)
	_goals[bolt] = Vector3.INF
	_flying.append(bolt)
	if from.distance_to(_runner.global_position) < 60.0:
		_say(CAST_SOUND, -6.0, from)

func _charge_up(bolt: MagicBolt, special: int) -> void:
	bolt.astral = special & Trait.ASTRAL != 0
	var level := maxi(mastery.reach(), bolt.ability.area_level)
	bolt.area = bolt.ability.area_at(level) if special & Trait.WIDE != 0 else 0.0
	bolt.damage = bolt.ability.damage_at(mastery.reach())
	if bolt.astral:
		bolt.area *= _form_rules().area_factor
		bolt.damage *= _form_rules().damage_factor

func _form_rules() -> MagicForm:
	for ability in mastery.rules.abilities:
		if ability is MagicForm:
			return ability
	return MagicForm.new()

## Everything around the place of a burst, except behind a wall. Whoever was
## hit directly is not hit twice.
func _blast(bolt: MagicBolt, at: Vector3, direct := {}) -> int:
	if bolt.area <= 0.0:
		return 0
	# Only the Astral Form hits everybody with all of it.
	var power := bolt.damage * (1.0 if bolt.astral else bolt.ability.area_share)
	var count := 0
	for other in field().caught(at, bolt.area):
		if direct.has("foe") and other.get("foe") == direct.foe or direct.has("crystal") and other.get("crystal") == direct.crystal:
			continue
		var wall := _ray(at, other.at)
		# The stone that a crystal grows on does not shelter it.
		if not wall.is_empty() and Vector3(wall.position).distance_to(other.at) > 0.9:
			continue
		field().scorch(other, power)
		count += 1
	return count

func _advance(bolt: MagicBolt, delta: float) -> void:
	var goal := _follow(bolt)
	if goal.is_finite():
		var wanted := (goal - bolt.global_position).normalized()
		var gap := bolt.heading.angle_to(wanted)
		if gap > 0.001 and gap < 1.2:
			bolt.heading = bolt.heading.slerp(wanted, minf(1.0, deg_to_rad(HOMING) * delta / gap)).normalized()
	var before := bolt.fly(delta)
	var after := bolt.global_position
	var found := field().touched(before, after, bolt.ability.size)
	var wall := _ray(before, after + bolt.heading * bolt.ability.size * 0.6)
	if not found.is_empty() and (wall.is_empty() or before.distance_to(found.at) <= before.distance_to(wall.position) + 0.3):
		_burst(bolt, found.at)
		if not bolt.borrowed:
			field().scorch(found, bolt.damage)
			_blast(bolt, found.at - bolt.heading * 0.25, found)
			landed_hit.emit()
	elif not wall.is_empty():
		_burst(bolt, wall.position + wall.normal * 0.08)
		if not bolt.borrowed and _blast(bolt, wall.position + wall.normal * 0.25) > 0:
			landed_hit.emit()
	elif bolt.travelled >= bolt.ability.reach:
		bolt.finish(after, false)
		_flying.erase(bolt)
		_goals.erase(bolt)

func _burst(bolt: MagicBolt, at: Vector3) -> void:
	bolt.finish(at, true)
	_flying.erase(bolt)
	_goals.erase(bolt)

## The target moves on, and so does the place the bolt is after.
func _follow(bolt: MagicBolt) -> Vector3:
	var goal: Vector3 = _goals[bolt]
	if not goal.is_finite():
		return goal
	var best := Vector3.INF
	for place in field().targets():
		if place.distance_to(goal) < 1.6 and (not best.is_finite() or place.distance_to(goal) < best.distance_to(goal)):
			best = place
	_goals[bolt] = best
	return best

func _near_target(at: Vector3) -> bool:
	for place in field().targets():
		if place.distance_to(at) < 0.8:
			return true
	return false

## What the middle of the screen points at, or somebody close to it.
func _aim_point(what: MagicAbility) -> Vector3:
	var view := _camera.view.global_transform
	var way := -view.basis.z
	# Nothing between the camera and the runner counts.
	var from := view.origin + way * _camera.arm_length
	var far := from + way * what.reach
	var hit := _ray(from, far)
	var point: Vector3 = hit.position if not hit.is_empty() else far
	var best := deg_to_rad(ASSIST_DEGREES)
	for place in field().targets():
		var gap := place - view.origin
		if gap.length() < _camera.arm_length or _runner.global_position.distance_to(place) > what.reach:
			continue
		var angle := way.angle_to(gap)
		if angle < best and (hit.is_empty() or view.origin.distance_to(place) < view.origin.distance_to(hit.position) + 2.5):
			best = angle
			point = place
	# Straight at the feet would burst in the hand.
	if point.distance_to(_runner.global_position + Vector3.UP * 1.3) < 1.2:
		point = _runner.global_position + Vector3.UP * 1.3 + way * 4.0
	return point

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, _runner.collision_mask)
	query.exclude = [_runner.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _process(delta: float) -> void:
	if _runner == null:
		return
	_runner.visual.armed = 1.0 if active and not _runner.carried else 0.0
	_charge = maxf(0.0, _charge - delta * 3.2)
	var wanted := (0.55 + 0.6 * _charge) if active and _runner.visual.visible else 0.0
	_glow.visible = wanted > 0.0
	if _glow.visible:
		_glow.global_position = _runner.visual.hand_place()
		_glow.scale = Vector3.ONE * (0.20 + 0.20 * _charge)
		_glow_finish.set_shader_parameter("power", wanted)
		_glow_finish.set_shader_parameter("astral", 1.0 if _runner.form != null else 0.0)

func _make(what: MagicAbility) -> MagicBolt:
	var bolt := what.effect.instantiate() as MagicBolt
	bolt.ability = what
	bolt.top_level = true
	add_child(bolt)
	bolt.hide()
	_pools[what.id].append(bolt)
	return bolt

## One from the pool, or a new one when friends keep all of them busy.
func _take(what: MagicAbility) -> MagicBolt:
	for bolt: MagicBolt in _pools[what.id]:
		if not bolt.flying and not bolt.visible:
			return bolt
	return _make(what)

func _say(sound: AudioStream, volume: float, at := Vector3.INF) -> void:
	_voice.global_position = at if at.is_finite() else _runner.global_position + Vector3.UP * 1.3
	_voice.stream = sound
	_voice.volume_db = volume
	_voice.pitch_scale = randf_range(0.94, 1.08)
	_voice.play()
