class_name SceneActs
extends RefCounted
## Everything that ScenePlayer can show: the scenes of the story, moments that
## normally come once, the effects of the Arcane library and the runner's moves.

const Act := ScenePlayer.Act
const Clip := RunnerAnimator.Clip

const BEYOND := "The Beyond"
const START := "The beginning"
const WORLD := "Islands and rifts"
const TRUTH := "Fractured Truths"
const CENTER := "The Center"
const MARK := "Mark and magic"
const EFFECTS := "Effects"
const MOVES := "Moves"

## Title of a look in ArcaneShow, its size and how long it takes. Those with a
## 0 go on until the picture changes.
const LOOKS := {
	"growth": ["Light opens like a flower", 1.0, 3.6], "ritual": ["The circle of the awakening", 1.35, 0.0],
	"astral_rise": ["Out of the body", 1.4, 2.6], "astral_wings": ["Wings of light", 1.0, 0.0], "astral_leave": ["Back into the body", 1.2, 2.6],
	"fire_flight": ["Fireball in flight", 1.0, 0.0], "fire_flight_wide": ["Greater Fireball in flight", 1.0, 0.0],
	"fire_hit": ["A Fireball hits", 1.0, 1.6], "fire_ring": ["The ring around a hit", 1.0, 1.9],
	"rift_opening": ["A rift tears open", 1.0, 3.0], "rift_beyond": ["The violet rift", 1.0, 0.0], "rift_tharser": ["Tharser's rift", 1.0, 0.0],
	"rift_departure": ["Into a rift", 1.0, 2.2], "rift_arrival": ["Out of a rift", 1.0, 2.2],
	"hollow_coming": ["The Hollow come through", 1.0, 2.8], "hollow_hit": ["A hit on the Hollow", 1.0, 1.6],
	"hollow_herald": ["The Herald falls", 1.2, 2.6], "hollow_crystal": ["A dark crystal breaks", 1.2, 2.2],
	"anchor_lit": ["An anchor is lit", 1.4, 3.0], "well_held": ["The well is saved", 1.8, 3.4]
}
## Looks that float at the height of a chest instead of standing on the ground.
const CHEST := 1.25

static func list(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var acts: Array[ScenePlayer.Act] = []
	acts.append_array(_beyond(show))
	acts.append_array(_start(show))
	acts.append_array(_world(show))
	acts.append_array(_truth(show))
	acts.append_array(_center(show))
	acts.append_array(_mark(show))
	acts.append_array(_effects(show))
	acts.append_array(_moves(show))
	return acts

static func _act(group: String, id: String, title: String, seconds: float, begin: Callable, tail := 0.0) -> ScenePlayer.Act:
	var act := ScenePlayer.Act.new()
	act.group = group
	act.id = id
	act.title = title
	act.seconds = seconds
	act.begin = begin
	act.tail = tail
	return act

# --- The Beyond ---

static func _beyond(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var ritual := _act(BEYOND, "beyond_ritual", "The awakening", 0.0, func() -> void:
		var circle := BeyondLayout.CIRCLE
		show.stand(BeyondLayout.ID, BeyondLayout.at(circle + Vector2(1.5, 2.6), 0.04), 0.35)
		show.beyond.show_again("ritual"), 2.6)
	ritual.busy = show.beyond.busy
	var arrival := _act(BEYOND, "beyond_arrival", "The first sight of it", 0.0, func() -> void:
		show.stand_at(IslandAtlas.spot(BeyondLayout.ID))
		show.beyond.show_again("arrival"), 0.3)
	arrival.busy = show.beyond.busy
	var opening := _act(BEYOND, "beyond_rift", "The violet rift tears open", 5.6, func() -> void:
		var door := BeyondLayout.DOOR
		var step := (BeyondLayout.DOORSTEP - door).normalized()
		var at := door + step * 5.2 + step.orthogonal() * 1.3
		show.stand(IslandAtlas.HOME, ExpansionLayout.ground(at, 0.05), atan2(step.x, step.y))
		show.hold()
		show.beyond.show_opening())
	opening.shot = func(t: float) -> Array:
		var door := ExpansionLayout.ground(BeyondLayout.DOOR)
		var step := (BeyondLayout.DOORSTEP - BeyondLayout.DOOR).normalized()
		var side := step.orthogonal()
		var near := smoothstep(0.0, 5.6, t)
		var from := step * (8.6 - 2.0 * near) - side * (2.6 - 1.4 * near)
		return [door + Vector3(from.x, 2.3 - 0.4 * near, from.y), door + Vector3(0.0, 1.55, 0.0), 46.0]
	var crossing := _act(BEYOND, "beyond_crossing", "Through the rift", 0.0, func() -> void:
		var step := (BeyondLayout.DOORSTEP - BeyondLayout.DOOR).normalized()
		show.stand(IslandAtlas.HOME, ExpansionLayout.ground(BeyondLayout.DOOR + step * 2.9, 0.05), atan2(step.x, step.y))
		show.beyond.show_crossing(), 0.3)
	crossing.busy = func() -> bool: return show.beyond.busy() or show.journey.travelling
	return [ritual, arrival, opening, crossing]

# --- The evening it began ---

static func _start(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var acts: Array[ScenePlayer.Act] = []
	for part: Array in [["born", "Born with a blue mark", 2.2], ["rift", "A crack in time", 0.4], ["leave", "Follow him, and arrive", 0.4]]:
		var act := _act(START, "start_" + part[0], part[1], 0.0, func() -> void:
			show.opening.show_again(part[0]), part[2])
		act.busy = func() -> bool: return show.opening.active() or show.journey.travelling
		acts.append(act)
	return acts

# --- Islands and rifts ---

static func _world(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var travel := _act(WORLD, "world_travel", "Through Tharser's rift", 0.0, func() -> void:
		show.stand_at(IslandAtlas.spot(IslandAtlas.HOME))
		show.journey.pass_through(show.journey.rift_place(), IslandAtlas.spot(IslandAtlas.SCHOOL), RiftPassage.LIGHT, 1.4), 1.6)
	travel.busy = func() -> bool: return show.journey.travelling
	var fall := _act(WORLD, "world_fall", "A fall, and the rift that catches you", 0.0, func() -> void:
		var back := IslandAtlas.spot(IslandAtlas.HOME, 1)
		var isle := ValleyGround.isle_at(back.arrival)
		var out := Vector2(1.0, -0.25).normalized()
		var edge := back.arrival
		while isle.margin(edge) > -7.0:
			edge += out * 0.5
		show.stand(IslandAtlas.HOME, Vector3(edge.x, isle.lift - 1.0, edge.y), atan2(out.x, out.y))
		show.runner.velocity = Vector3(out.x * 2.0, -13.0, out.y * 2.0)
		show.runner.mode = RunnerMotor.Mode.AIR
		show.journey.passage.catch_fall(back.arrival_point(), back.heading), 1.2)
	fall.busy = travel.busy
	var piece := _act(WORLD, "world_home", "A piece of the world comes home", 13.5, func() -> void:
		show.stand_at(IslandAtlas.spot(IslandAtlas.HOME))
		var place := show.valley.homecoming.show_again(Chronicle.LANDS.pick_random())
		show.set_meta(&"place", place))
	piece.shot = func(t: float) -> Array:
		var place: Vector4 = show.get_meta(&"place")
		var middle := Vector3(place.x, place.z, place.y)
		var inward := -Vector3(place.x, 0.0, place.y).normalized()
		var side := inward.cross(Vector3.UP)
		var from := middle + inward * lerpf(58.0, 44.0, smoothstep(0.0, 13.0, t)) + side * lerpf(-9.0, 9.0, t / 13.5) + Vector3.UP * 5.0
		return [from, show.valley.homecoming.newest().lerp(middle, 0.35), 52.0]
	var gate := _act(WORLD, "world_gate", "The empty gate stirs", 5.0, func() -> void:
		var route := show.valley.old_route
		var at := route.beside(Vector3(-1.5, 0.3, 3.6))
		var way := route.middle() - at
		# Tharser would stand right in front of the camera.
		show.journey.guide.visible = false
		show.stand("anchor", at, atan2(-way.x, -way.z)))
	gate.run = func(t: float) -> void:
		if t > 0.9 and not show.get_meta(&"stirred", false):
			show.set_meta(&"stirred", true)
			show.valley.old_route.stir()
	gate.end = func() -> void:
		show.set_meta(&"stirred", false)
		show.journey.guide.visible = true
	gate.shot = func(t: float) -> Array:
		var route := show.valley.old_route
		var near := smoothstep(0.0, 5.0, t)
		return [route.beside(Vector3(1.5 - 0.5 * near, 2.1, 8.6 - 1.5 * near)), route.beside(Vector3(0.1, 1.85, 0.0)), 50.0]
	var acts: Array[ScenePlayer.Act] = [piece, travel, fall, gate]
	for part: Array in [["waking", "The Hollow come for the well", 9.5], ["herald", "The Herald arrives", 7.5], ["saved", "Wellspring lives", 7.0], ["lost", "The well runs dry", 4.0]]:
		var act := _act(WORLD, "well_" + part[0], part[1], part[2], func() -> void:
			var well := Wellspring.WELL
			var at := well + Vector2(3.4, 4.6)
			show.stand(IslandAtlas.WELL, Vector3(at.x, Wellspring.floor_at(at) + 0.05, at.y), atan2(at.x - well.x, at.y - well.y))
			show.hold()
			show.defense.show_again(part[0])
			show.valley.mood.arrive(IslandAtlas.WELL, show.defense.gloom()))
		act.shot = _film_well.bind(show, part[0])
		acts.append(act)
	return acts

static func _film_well(t: float, show: ScenePlayer, which: String) -> Array:
	var light := show.defense.well_light()
	match which:
		"waking":
			# First the well, then the stone where they come out.
			var stone := show.defense.perch(IslandDefense.WAVES[0][0])
			var out := ((stone - light) * Vector3(1, 0, 1)).normalized()
			var side := out.cross(Vector3.UP)
			var over := smoothstep(3.0, 5.0, t)
			return [(light - out * 9.5 + side * 3.0 + Vector3.UP * 1.6).lerp(stone - out * 6.5 + side * 2.2 + Vector3.UP * 2.4, over),
				(light + Vector3.DOWN * 0.8).lerp(stone + Vector3.UP * 1.2, over), 52.0]
		"herald":
			var foe := show.defense.herald()
			var at := foe.middle() if foe != null else light
			return [light + Vector3(-9.5, 1.4, 9.0).rotated(Vector3.UP, t * 0.05), at.lerp(light, 0.35), 56.0]
	var turn := t * 0.07
	return [light + Vector3(9.0, 4.2, 12.5).rotated(Vector3.UP, turn), light + Vector3.DOWN * 0.3, 56.0]

# --- Chapter VI ---

static func _truth(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var acts: Array[ScenePlayer.Act] = []
	for id: String in TruthJourney.PLACES:
		var act := _act(TRUTH, id, MemoryPlace.PLACES[id].title, 0.0, func() -> void:
			var place: MemoryPlace = show.truth.places[id]
			show.stand(ValleyGround.isle_at(place.spec.at).id, place.top() + Vector3.UP * 0.04, 0.0)
			show.hold()
			show.truth.show_again(id), 0.3)
		act.busy = show.truth.staging
		acts.append(act)
	var ring := _act(TRUTH, "vi_ring", "Into the last evening", 0.0, func() -> void:
		var route := show.valley.old_route
		var at := route.beside(Vector3(0.2, 0.3, 2.2))
		var way := route.middle() - at
		show.stand("anchor", at, atan2(-way.x, -way.z))
		show.truth.show_again("ring"), 0.3)
	ring.busy = func() -> bool: return show.truth.showing
	acts.append(ring)
	var turn := _act(TRUTH, "vi_turn", "Somebody turns around", 0.0, func() -> void:
		show.stand(NightLayout.ID, NightLayout.at(Vector2(0.5, -209.5), 0.05), 0.0)
		show.hold()
		show.truth.show_again("turn"), 0.3)
	turn.busy = ring.busy
	acts.append(turn)
	var council := _act(TRUTH, "vi_council", "Two voices of the council", 19.6, func() -> void:
		show.stand_at(IslandAtlas.spot(IslandAtlas.HOME))
		show.hold()
		show.set_meta(&"line", 0)
		show.hud.play_sound(TruthJourney.ECHO_SOUND)
		show.runner.mark.flare(1.4))
	council.run = func(t: float) -> void:
		show.runner.mark.resonance = 0.9
		var line: int = show.get_meta(&"line", 0)
		if line < TruthTale.COUNCIL.size() and t >= TruthTale.COUNCIL[line][0]:
			show.hud.narrator.say(TruthTale.COUNCIL[line][1], TruthTale.COUNCIL[line][2])
			show.set_meta(&"line", line + 1)
	council.shot = func(t: float) -> Array:
		return show.seen(Vector3(sin(t * 0.09 - 0.5) * 2.6, 1.85, 2.5), Vector3(0.0, 1.45, 0.0), 40.0)
	acts.append(council)
	for part: Array in [["told", "Tell the village"], ["kept", "Keep it between the two of you"]]:
		var act := _act(TRUTH, "vi_" + part[0], part[1], 0.0, func() -> void:
			show.stand_at(IslandAtlas.spot(IslandAtlas.HOME))
			show.truth.show_again(part[0]), 0.4)
		act.busy = show.truth.staging
		acts.append(act)
	return acts

# --- What a runner earns ---

static func _mark(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var acts: Array[ScenePlayer.Act] = []
	for phase in range(2, AstralPath.PHASES.size() + 1):
		var act := _act(MARK, "mark_%d" % phase, "Phase %s   ·   %s" % [AstralPath.numeral(phase), AstralPath.info(phase).name], 7.4, func() -> void:
			show.stay_here()
			var gifts: Array[String] = []
			for id: String in AstralPath.info(phase).get("gifts", []):
				gifts.append(str(show.progress.skill_info(id).name))
			show.runner.mark.grow(phase - 1, (phase - 1) / 7.0, false)
			show.runner.mark.grow(phase, phase / 7.0)
			show.hud.on_phase(phase, gifts)
			ArcaneShow.play("growth", show.spot + Vector3.UP * 0.03, 1.0, Vector3.RIGHT, "mark", Vector3.UP, true))
		act.shot = _film_growth.bind(show)
		act.news = true
		acts.append(act)
	for level: int in [5, 10]:
		var act := _act(MARK, "level_%d" % level, "Magic Mastery %d" % level, 11.4 if level == 10 else 6.6, func() -> void:
			show.stay_here()
			show.hud.on_magic_level(level)
			if level == 10:
				show.hud.on_magic_ability(show.progress.magic.rules.find(AstralForm.ID))
			ArcaneShow.play("growth", show.spot + Vector3.UP * 0.03, 1.0, Vector3.RIGHT, "violet", Vector3.UP, true))
		act.shot = _film_growth.bind(show)
		act.news = true
		acts.append(act)
	var form := _act(MARK, "astral", "Astral Form", 0.0, func() -> void:
		show.stay_here()
		show.runner.automatic_simulation = true
		show.astral.essence = 1.0
		show.astral.take())
	form.busy = func() -> bool: return show.astral.active
	form.tail = 1.0
	form.run = func(t: float) -> void:
		# A slow circle upwards, as somebody would fly it.
		if show.astral.active:
			var wanted := Vector3(cos(t * 1.25), 0.10 + 0.16 * sin(t * 1.4), sin(t * 1.25)) * 5.0
			show.runner.velocity = show.runner.velocity.lerp(wanted, 0.12)
	form.shot = func(t: float) -> Array:
		var at := show.runner.get_global_transform_interpolated().origin + Vector3.UP * 1.0
		# Stays close, so that no tree comes in between.
		return show.clear_view(show.beside(Vector3(2.2 + 1.2 * sin(t * 0.4), 2.2, 5.0)), at, 60.0)
	acts.append(form)
	for part: Array in [["fire", "Fireball", 0], ["fire_wide", "Fireball from Mastery 5", MagicCaster.Trait.WIDE], ["fire_astral", "Fireball in the Astral Form", MagicCaster.Trait.WIDE | MagicCaster.Trait.ASTRAL]]:
		acts.append(_fireball(show, part[0], part[1], part[2]))
	return acts

static func _film_growth(t: float, show: ScenePlayer) -> Array:
	# The neck first, and then somebody in the middle of all that light.
	var away := smoothstep(0.8, 3.4, t)
	return show.seen(Vector3(lerpf(0.55, 2.4, away), lerpf(1.95, 2.25, away), lerpf(1.7, 4.6, away)), Vector3(0.0, lerpf(1.5, 1.15, away), 0.0), lerpf(38.0, 50.0, away))

## Thrown at a dark crystal that was put there for it.
static func _fireball(show: ScenePlayer, id: String, title: String, traits: int) -> ScenePlayer.Act:
	const AWAY := 8.0
	var act := _act(MARK, id, title, 4.2, func() -> void:
		show.stay_here()
		var at := show.beside(Vector3(0.0, 0.0, -AWAY))
		var floor_there := ArcaneShow.ground(at + Vector3.UP * 3.0, 9.0)
		if not floor_there.is_empty():
			at = floor_there[0]
		var crystal := NullCrystal.new()
		show.add_prop(crystal)
		crystal.global_position = at
		crystal.grow()
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.8, NullCrystal.HEIGHT, 0.8)
		shape.shape = box
		shape.position.y = NullCrystal.HEIGHT * 0.5
		body.add_child(shape)
		crystal.add_child(body)
		if traits & MagicCaster.Trait.ASTRAL:
			show.runner.astral.turn(true)
		show.set_meta(&"crystal", crystal)
		show.set_meta(&"step", 0))
	act.run = func(t: float) -> void:
		var crystal: NullCrystal = show.get_meta(&"crystal")
		var step: int = show.get_meta(&"step")
		if step == 0 and t > 1.0:
			show.set_meta(&"step", 1)
			show.runner.visual.cast(0.0)
		elif step == 1 and t > 1.08:
			show.set_meta(&"step", 2)
			var from := show.runner.visual.hand_place()
			var number := show.progress.magic.rules.abilities.find(show.progress.magic.rules.find("fireball"))
			show.magic.show_other(number, from, (crystal.global_position + Vector3.UP * 1.0 - from).normalized(), traits)
		elif step == 2 and show.magic.idle():
			show.set_meta(&"step", 3)
			ArcaneShow.play("hollow_crystal", crystal.global_position + Vector3.UP, 1.0, Vector3.RIGHT, "", Vector3.UP, true)
			show.hud.play_sound(HollowField.SOUNDS.crystal)
			crystal.shatter()
	act.end = func() -> void: show.runner.astral.turn(false)
	act.shot = func(t: float) -> Array:
		return show.seen(Vector3(6.4 - 0.5 * t, 2.3, 2.6), Vector3(0.0, 1.1, -AWAY * 0.52), 54.0)
	return act

# --- The library ---

static func _effects(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var acts: Array[ScenePlayer.Act] = []
	for look: String in LOOKS:
		var spec: Array = LOOKS[look]
		var goes_on: bool = spec[2] == 0.0
		var high: bool = ArcaneShow.LOOKS[look].has("middle")
		var place := Vector3(0.0, CHEST if high else 0.03, -3.6)
		var act := _act(EFFECTS, "look_" + look, spec[0], 6.0 if goes_on else 0.4 + spec[2] * 2.0, func() -> void:
			show.stay_here()
			show.set_meta(&"times", 0)
			if goes_on:
				show.lend(look, show.beside(place), spec[1], Vector3.LEFT.rotated(Vector3.UP, show.yaw)))
		if not goes_on:
			act.run = func(t: float) -> void:
				var times: int = show.get_meta(&"times")
				if t >= 0.4 + times * spec[2] and times < 2:
					show.set_meta(&"times", times + 1)
					ArcaneShow.play(look, show.beside(place), spec[1], Vector3.LEFT.rotated(Vector3.UP, show.yaw), "", Vector3.UP, true)
		act.shot = func(t: float) -> Array:
			var turn := lerpf(-0.30, 0.30, t / act.seconds)
			return show.seen(Vector3(6.6 * cos(turn), 2.3, -2.6 + 6.6 * sin(turn)), Vector3(0.0, 1.15, -2.4), 50.0)
		acts.append(act)
	return acts

# --- The Center ---

static func _center(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var acts: Array[ScenePlayer.Act] = []
	var sight := _act(CENTER, "center_sight", "The great crystal", 16.0, func() -> void:
		show.stand_at(CenterLayout.spot())
		show.hold())
	sight.shot = func(t: float) -> Array:
		var part := smoothstep(0.0, 16.0, t)
		var from := Vector2.from_angle(lerpf(1.95, 0.35, part)) * lerpf(38.0, 25.0, part)
		return [CenterLayout.at(from, lerpf(2.6, 12.0, part)), CenterLayout.at(Vector2.ZERO, lerpf(12.0, CenterLayout.HEART, part)), 70.0]
	acts.append(sight)
	for id: String in Armory.ids():
		acts.append(_weapon(show, id))
	return acts

## Every blow of a weapon after another, on the spot.
static func _weapon(show: ScenePlayer, id: String) -> ScenePlayer.Act:
	var about := Armory.about(id)
	var names: Array = about.combo + [about.heavy]
	var starts: Array[float] = []
	var whole := 0.6
	for name: String in names:
		starts.append(whole)
		whole += Armory.clip(name).seconds() / float(about.pace) * 0.86 + 0.12
	var act := _act(CENTER, "weapon_" + id, about.title, whole + 0.5, func() -> void:
		show.stay_here()
		show.set_meta(&"blow", 0)
		show.set_meta(&"weapon", [show.blade.weapon, show.blade.drawn])
		show.blade.take(id)
		show.blade.draw(true)
		show.runner.posing = func(delta: float) -> void:
			show.runner.visual.animate(Clip.IDLE, 0.0, 0.0, 0.0, delta, 0.0, 0.0))
	act.run = func(t: float) -> void:
		var blow: int = show.get_meta(&"blow")
		if blow < names.size() and t >= starts[blow]:
			show.set_meta(&"blow", blow + 1)
			show.blade.show_move(names[blow])
	act.end = func() -> void:
		var before: Array = show.get_meta(&"weapon")
		show.runner.visual.drop_swing()
		show.blade.draw(false)
		show.blade.take(before[0])
		show.blade.draw(before[1])
	act.shot = func(t: float) -> Array:
		var turn := PI - 0.7 + 1.0 * t / act.seconds
		return show.seen(Vector3(sin(turn) * 4.3, 1.75, -cos(turn) * -4.3), Vector3(0.0, 1.05, 0.0), 48.0)
	return act

# --- Moves ---

## Every move over and over, on the spot. A move is a function of the seconds
## since it began and gives a clip, a speed, how far it is, a side and a height.
static func _moves(show: ScenePlayer) -> Array[ScenePlayer.Act]:
	var steady := func(clip: Clip, speed: float) -> Callable:
		return func(_t: float) -> Array: return [clip, speed, 0.0, 0.0, 0.0]
	var acts: Array[ScenePlayer.Act] = []
	for move: Array in [
		["idle", "Standing", steady.call(Clip.IDLE, 0.0)], ["walk", "Walking", steady.call(Clip.WALK, 1.9)],
		["run", "Running", steady.call(Clip.RUN, 5.2)], ["sprint", "Sprinting", steady.call(Clip.SPRINT, 8.4)],
		["crouch", "Crouching", steady.call(Clip.CROUCH, 0.0)], ["sneak", "Sneaking", steady.call(Clip.CROUCH_WALK, 1.7)],
		["slide", "Sliding", func(t: float) -> Array: return [Clip.SLIDE, 7.0, 0.0, 0.0, 0.0] if fmod(t, 1.9) > 0.8 else [Clip.SPRINT, 8.0, 0.0, 0.0, 0.0]],
		["jump", "Jump and land", _hop.bind(1.7, Clip.JUMP, false)], ["double_jump", "Double jump", _double_hop],
		["wall_jump", "Wall jump", _hop.bind(1.7, Clip.WALL_JUMP, false)], ["fall_hard", "A hard landing", _hop.bind(2.2, Clip.JUMP, true)],
		["vault", "Vaulting", func(t: float) -> Array: return _part(t, 1.5, 0.52, Clip.VAULT, Clip.RUN, 5.2, 0.55)],
		["mantle", "Climbing up", func(t: float) -> Array: return _part(t, 1.9, 0.85, Clip.MANTLE, Clip.IDLE, 0.0, 0.0)],
		["dash", "Dashing", func(t: float) -> Array: return _part(t, 1.4, 0.30, Clip.DASH, Clip.RUN, 5.2, 0.0)],
		["wall_left", "Wall run, wall on the left", func(_t: float) -> Array: return [Clip.WALL_RUN, 7.2, 0.0, 1.0, 0.6]],
		["wall_right", "Wall run, wall on the right", func(_t: float) -> Array: return [Clip.WALL_RUN, 7.2, 0.0, -1.0, 0.6]],
		["soar", "Flying as light", func(t: float) -> Array: return [Clip.SOAR, 9.0, 0.5 - 0.5 * cos(t * 1.1), 0.5 * sin(t * 0.8), 0.9]],
		["cast", "Throwing magic", steady.call(Clip.IDLE, 0.0)]]:
		acts.append(_move(show, move[0], move[1], move[2]))
	return acts

static func _move(show: ScenePlayer, id: String, title: String, pose: Callable) -> ScenePlayer.Act:
	var act := _act(MOVES, "move_" + id, title, 7.0, func() -> void:
		show.stay_here()
		show.set_meta(&"airborne", false)
		if id == "soar":
			show.runner.astral.turn(true)
		show.runner.posing = func(delta: float) -> void:
			var now: Array = pose.call(show.clock)
			var lifted: bool = now[4] > 0.001
			if show.get_meta(&"airborne") and not lifted and now[0] in [Clip.IDLE, Clip.RUN]:
				show.runner.visual.mark_landing(15.0 if id == "fall_hard" else 6.0, id == "fall_hard")
			show.set_meta(&"airborne", lifted)
			show.runner.global_position.y = show.spot.y + now[4]
			show.runner.reset_physics_interpolation()
			show.runner.visual.armed = 1.0 if id == "cast" else 0.0
			show.runner.visual.animate(now[0], now[1], 0.0, 0.0, delta, now[2], now[3]))
	if id == "cast":
		act.run = func(t: float) -> void:
			var number := int(t / 1.3)
			if number != show.get_meta(&"casts", 0):
				show.set_meta(&"casts", number)
				show.runner.visual.cast(0.0)
	act.end = func() -> void:
		show.runner.visual.armed = 0.0
		if id == "soar":
			show.runner.astral.turn(false)
	act.shot = func(t: float) -> Array:
		var turn := 0.7 + t * 0.55
		# Goes along with somebody who is in the air, but not all the way.
		var lift := show.runner.global_position.y - show.spot.y
		return show.seen(Vector3(sin(turn) * 4.1, 1.55 + lift * 0.4, -cos(turn) * 4.1), Vector3(0.0, 1.0 + lift * 0.72, 0.0), 46.0)
	return act

## Up and down again, and then standing for the rest of the `every` seconds.
static func _hop(t: float, every: float, up: Clip, _hard: bool) -> Array:
	const PUSH := 6.4
	const WEIGHT := 14.0
	var now := fmod(t, every) - 0.35
	if now < 0.0 or now > 2.0 * PUSH / WEIGHT:
		return [Clip.IDLE, 0.0, 0.0, 0.0, 0.0]
	var speed := PUSH - WEIGHT * now
	return [up if speed > 0.55 else Clip.FALL, 0.0, 0.0, 0.0, maxf(0.002, PUSH * now - WEIGHT * 0.5 * now * now)]

static func _double_hop(t: float) -> Array:
	const AGAIN := 0.42
	var now := fmod(t, 2.3) - 0.35
	if now < 0.0:
		return [Clip.IDLE, 0.0, 0.0, 0.0, 0.0]
	if now < AGAIN:
		return [Clip.JUMP, 0.0, 0.0, 0.0, 6.4 * now - 7.0 * now * now + 0.002]
	var from := 6.4 * AGAIN - 7.0 * AGAIN * AGAIN
	now -= AGAIN
	var height := from + 5.6 * now - 7.0 * now * now
	if height <= 0.0:
		return [Clip.IDLE, 0.0, 0.0, 0.0, 0.0]
	return [Clip.DOUBLE_JUMP if 5.6 - 14.0 * now > 0.55 else Clip.FALL, 0.0, 0.0, 0.0, height]

## A move that takes a part of every round, with something else before it.
static func _part(t: float, every: float, takes: float, clip: Clip, before: Clip, speed: float, height: float) -> Array:
	var now := fmod(t, every) - (every - takes)
	if now < 0.0:
		return [before, speed, 0.0, 0.0, 0.0]
	var share := now / takes
	return [clip, speed, share, 0.0, height * sin(share * PI)]
