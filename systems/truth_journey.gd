class_name TruthJourney
extends Node3D
## Chapter VI, "Fractured Truths". Owen closes his stall and gives his lantern
## away, four places remember one evening when that light comes close, and the
## empty gate shows the rest of it (see NightRun). At the end the runner
## decides who may know. What is said stands in TruthTale.

## A scene starts or ends. Meanwhile the runner does not listen to the keys.
signal staged(on: bool)
## A page is about to open, without stopping the world.
signal speaking

const PLACES := ["vi_birds", "vi_seam", "vi_order", "vi_count"]
## Where Owen stands meanwhile, and what he looks at.
const POSTS := {"arch": [Vector2(-7.75, -43.7), Vector2(-14.7, -67.6)], "plaza": [Vector2(-5.4, 8.7), Vector2(-5.2, 14.0)]}
## The same at the gate, seen from the ring: Owen, the runner who comes back
## from that evening, and where the light goes back to.
const OWEN_AT_GATE := Vector3(-2.6, 0.0, 4.6)
const BACK_AT_GATE := Vector3(0.5, 0.1, 3.3)
const RING_SPOT := Vector3(0.0, 1.0, 1.3)
## Beyond this distance nobody notices that Owen comes or goes.
const SIGHT := 45.0
const RING_SECONDS := 6.4
const END_SECONDS := 20.4
## Mastery XP for every place that shows what it remembers, and for the end.
const PLACE_XP := 40
const CHAPTER_XP := 150
const ECHO_SOUND := preload("res://assets/audio/anchor_echo.wav")
const WAKE_SOUND := preload("res://assets/audio/mark_wake.wav")
## How the evening shines through the present while a place remembers it.
const GLIMPSE := 0.78

## "" or the scene that plays now: "stone", "ring", "told" or "kept".
var scene := ""
var clock := 0.0
var places := {}
var night := NightRun.new()
## Where Owen stands for the story: "", "arch", "gate" or "plaza".
var post := ""
## Somebody only wants to see a scene again. Nothing is told or asked.
var showing := false

var _runner: SunskipRunner
var _camera: FollowCamera
var _progress: ParkourProgress
var _hud: GameHUD
var _journey: TutorialJourney
var _valley: WillowRun
var _guide: StoryGuide
var _owen: TrailNPC
var _ring: InteractionTarget
var _place: MemoryPlace
var _asked := 0
var _step := 0
var _wait := 0.0
var _settled := false
var _reacted := {}
var _crossing := false
var _council := -1.0
var _line := 0
var _near := ""
var _after := Callable()
# The same lantern, in the hands of Owen, on the hip of the runner and in the ring.
var _in_hand: Node3D
var _on_hip: Node3D
var _in_ring: Node3D
var _lamp: Lamplight
var _flame: Node3D
var _burn := 0.0

func setup(runner: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, hud: GameHUD, journey: TutorialJourney, valley: WillowRun, guide: StoryGuide) -> void:
	_runner = runner
	_camera = camera
	_progress = progress
	_hud = hud
	_journey = journey
	_valley = valley
	_guide = guide
	_owen = valley.resident("Owen")
	for id: String in PLACES:
		var place := MemoryPlace.make(id, runner)
		add_child(place)
		place.raised.connect(_on_raised)
		place.lapsed.connect(_on_lapsed)
		place.taken.connect(_on_taken)
		places[id] = place
	night.name = "NightRun"
	add_child(night)
	night.setup(runner, camera, hud, valley)
	night.staged.connect(staged.emit)
	night.speaking.connect(speaking.emit)
	night.over.connect(_wake_up)
	journey.passage.finished.connect(_on_crossed)
	_make_ring_target()
	_make_lanterns()
	guide.truth_place = where
	guide.aside = aside
	guide.line.truth = has
	guide.line.shards = count

func _make_ring_target() -> void:
	_ring = preload("res://scenes/interaction_target.tscn").instantiate() as InteractionTarget
	_ring.title = "The empty gate"
	_ring.speaker = "The ring"
	_ring.accent = MarkEmblem.LINE
	_ring.reach = 1.9
	_ring.enabled = false
	add_child(_ring)
	_ring.global_position = _valley.old_route.beside(RING_SPOT)

func _make_lanterns() -> void:
	_in_hand = HeldThings.lantern(self, Vector3.ZERO, 1.15, HeldThings.BLUE, 1.1)
	HeldThings.give(_owen.model, HeldThings.RIGHT_HAND, _in_hand)
	_in_hand.position = Vector3(0.0, -0.34, 0.0)
	_on_hip = HeldThings.lantern(self, Vector3.ZERO, 0.78, HeldThings.BLUE, 0.6)
	HeldThings.give(_runner.visual, 0, _on_hip)
	_on_hip.position = Vector3(-0.27, -0.20, 0.05)
	for part in _on_hip.get_children():
		if part is Lamplight:
			_lamp = part
		elif part.name == &"Flame":
			_flame = part
	_in_ring = HeldThings.lantern(self, Vector3.ZERO, 1.7, HeldThings.BLUE, 1.6)
	_in_ring.global_position = _ring_place()
	for lantern: Node3D in [_in_hand, _on_hip, _in_ring]:
		lantern.hide()

func _ring_place() -> Vector3:
	return _valley.old_route.setting() + Vector3.DOWN * 0.30

# --- What has happened ---

func has(id: String) -> bool:
	return _progress.chronicle.has(id)

func _tell(id: String) -> void:
	_progress.chronicle.tell(id)
	_progress.save_now()
	_guide.refresh()

## How many of the four places have shown what they remember.
func count() -> int:
	return PLACES.filter(has).size()

## The chapters before this one are over.
func begun() -> bool:
	return _guide.line.is_open(_guide.line.chapter(6))

func is_over() -> bool:
	return has("vi_told") or has("vi_kept")

func staging() -> bool:
	return not scene.is_empty() or night.staging()

## Nothing of this may be disturbed by other news.
func busy() -> bool:
	return staging() or night.active() or _place != null

## The runner carries the lantern now.
func carries() -> bool:
	return has("vi_lantern") and not has("vi_seen")

func _learn(echo: String) -> void:
	if _progress.remember(echo):
		_hud.on_echo(echo)

## Another save counts from now on. Everybody goes to where it wants them.
func start_over() -> void:
	let_go()
	_reacted.clear()
	_council = -1.0
	_settle_down()
	_guide.refresh()

func _settle_down() -> void:
	_settled = false
	_wait = 0.0

## Ends whatever goes on here, because the runner is about to be elsewhere.
func let_go() -> void:
	_crossing = false
	if showing:
		showing = false
		_hud.title_card("", "")
		_settle_down()
	if not scene.is_empty():
		_end_scene()
	if _place != null:
		_place.showing = false
		_place.stop_playing()
		_place.lower()
		_place = null
	if night.active():
		night.leave()
	_valley.mood.memory = 0.0
	_valley.old_route.held = 0.0

# --- Seen again ---

## Plays a scene of this chapter once more: one of PLACES, "ring" for the way
## into that evening, "turn", "told" or "kept".
func show_again(which: String) -> void:
	let_go()
	showing = true
	match which:
		"ring":
			_begin("ring")
		"turn":
			night.show_turn()
		"told", "kept":
			_send_owen("plaza")
			_decide(which == "told")
		_:
			var place: MemoryPlace = places[which]
			place.lower()
			place.raise()
			place.see()
			_valley.mood.memory = GLIMPSE

# --- Where the story leads ---

## Answers StoryGuide: an island and a place on it.
func where(place: String) -> Array:
	match place:
		"arch":
			return [IslandAtlas.HOME, _head(_owen) if post == "arch" else ExpansionLayout.ground(ExpansionLayout.OLD_ARCH, 2.6)]
		"shard":
			var next := _nearest_place()
			return [] if next == null else [_island_of(next), next.goal()]
		"gate":
			return ["anchor", _valley.old_route.middle() + Vector3.UP * 1.2]
		"gate_owen":
			return ["anchor", _head(_owen) if post == "gate" else _valley.old_route.middle()]
		"plaza":
			return [IslandAtlas.HOME, _head(_owen) if post == "plaza" else ExpansionLayout.ground(POSTS.plaza[0], 2.5)]
	return []

## What goes before everything else: stones that hold for a moment, or the
## evening itself.
func aside() -> Array:
	if night.scene == "run":
		return ["Run. Stay ahead of the light", "Follow the boy with the lantern", NightLayout.at(NightLayout.GATE, 2.6)]
	if night.scene == "still":
		var next: InteractionTarget = null
		for id: String in night.targets:
			if not night.looked.has(id):
				next = night.targets[id]
		return ["Look at what he never saw   %d / %d" % [night.looked.size(), NightRun.LOOKS.size()], "Nothing moves here anymore", next.global_position if next != null else Vector3.INF]
	if night.active():
		return ["The last evening", "", Vector3.INF]
	if _place != null and not _place.is_taken:
		return ["Follow the blue stones", "They will not stay for long", _place.goal()]
	return []

func _head(who: Node3D) -> Vector3:
	return who.global_position + Vector3.UP * 2.5

func _island_of(place: MemoryPlace) -> String:
	return ValleyGround.isle_at(place.spec.at).id

func _nearest_place() -> MemoryPlace:
	var best: MemoryPlace
	for id: String in PLACES:
		var place: MemoryPlace = places[id]
		if has(id):
			continue
		if best == null or place.ground().distance_squared_to(_runner.global_position) < best.ground().distance_squared_to(_runner.global_position):
			best = place
	return best

# --- Owen comes and goes ---

func _wanted_post() -> String:
	if not begun() or is_over():
		return ""
	if has("vi_owen"):
		return "plaza"
	return "gate" if count() >= PLACES.size() else "arch"

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_arrange()
	_shine(delta)
	_glow(delta)
	_overhear(delta)
	if scene.is_empty():
		return
	clock += delta
	match scene:
		"stone":
			_show_stone()
		"ring":
			_show_ring()
		"told", "kept":
			_show_end()

## Everything stands where the story left it.
func _arrange() -> void:
	if showing:
		return
	var wanted := _wanted_post()
	if wanted != post and (not _settled or not staging() and _hud.page.is_empty() and not _sees(_owen.global_position) and not _sees(_spot_of(wanted))):
		_send_owen(wanted)
	if has("vi_tharser") and not is_over() and post == "plaza":
		if not _valley.life._gathered:
			_valley.life.gather(TruthTale.CIRCLE, POSTS.plaza[0], not _settled)
	elif scene.is_empty():
		_valley.life.disperse()
	_settled = true
	_valley.life.lantern.visible = post.is_empty() and not has("vi_lantern")
	_in_hand.visible = post == "arch" and not has("vi_lantern")
	_owen.model.carries_right = _in_hand.visible
	_on_hip.visible = carries() and scene != "ring"
	_in_ring.visible = has("vi_seen") or scene == "ring"
	if scene != "ring":
		_in_ring.global_position = _ring_place()
		_valley.old_route.whole = 0.7 if has("vi_seen") else 0.0
	for id: String in PLACES:
		(places[id] as MemoryPlace).offer(carries() and not has(id) and (_place == null or _place.is_taken and not _place.showing))
	_ring.enabled = scene.is_empty() and not _crossing and (has("vi_seen") or carries() and count() >= PLACES.size())
	_ring.prompt = "Look back at that evening" if has("vi_seen") else "Hold the lantern to the ring"
	if _ring.enabled and not has("vi_seen") and _runner.global_position.distance_to(_ring.global_position) < 42.0:
		# While the runner still has to cross the old stones.
		night.prepare()

func _spot_of(which: String) -> Vector3:
	match which:
		"":
			return ExpansionLayout.ground(VillagePaths.SPOTS[&"owen"])
		"gate":
			return _valley.old_route.beside(OWEN_AT_GATE)
	return ExpansionLayout.ground(POSTS[which][0])

func _send_owen(which: String) -> void:
	post = which
	if which.is_empty():
		_valley.life.call_home("Owen")
		return
	var at := _spot_of(which)
	var look := _valley.old_route.middle() if which == "gate" else ExpansionLayout.ground(POSTS[which][1])
	_valley.life.send("Owen", Vector2(at.x, at.z), Vector2(look.x, look.z))

## Whether the runner could see somebody disappear here.
func _sees(at: Vector3) -> bool:
	if IslandAtlas.has_own_door(_journey.place):
		return false
	var eye := _camera.view
	if eye.global_position.distance_to(at) > SIGHT:
		return false
	return [0.2, 1.0, 1.9].any(func(height: float) -> bool: return eye.is_position_in_frustum(at + Vector3.UP * height))

# --- The lantern ---

func _glow(delta: float) -> void:
	if not _on_hip.visible:
		_burn = 0.0
		return
	var near := 0.0
	var which := ""
	for id: String in PLACES:
		var place: MemoryPlace = places[id]
		if (not has(id) or place == _place) and place.nearness() > near:
			near = place.nearness()
			which = id
	_burn = lerpf(_burn, 1.0 if _place != null else near, 1.0 - exp(-4.0 * delta))
	var flicker := 1.0 + _burn * 0.22 * sin(Time.get_ticks_msec() * 0.021) * sin(Time.get_ticks_msec() * 0.013)
	_lamp.strength = lerpf(0.5, 2.6, _burn) * flicker
	_lamp.burn(1.0)
	_flame.scale = Vector3(1.0, 1.0 + 0.9 * _burn, 1.0) * lerpf(1.0, 1.35, _burn) * flicker
	# It jumps when somebody comes close, and then not again for a while.
	if near > 0.62 and which != _near and scene.is_empty():
		_near = which
		_runner.mark.flare(0.6)
		_hud.play_sound(ECHO_SOUND)
	elif near < 0.15:
		_near = ""

## The light of that evening, for as long as a stone remembers it.
func _shine(delta: float) -> void:
	var wanted := 0.0
	if _place != null and _runner.global_position.distance_to(_place.ground()) < 75.0:
		wanted = GLIMPSE if not _place.is_taken or _place.showing else GLIMPSE * 0.45
	elif scene == "ring":
		wanted = 0.55
	_valley.mood.memory = move_toward(_valley.mood.memory, wanted, delta * 0.8)

# --- The four places ---

## Whether this target belongs to the chapter. Then it has been dealt with.
func open(target: InteractionTarget) -> bool:
	if night.open(target):
		return true
	if target == _ring:
		_begin("ring")
		return true
	for id: String in PLACES:
		var place: MemoryPlace = places[id]
		if target == place.target:
			if _place != null and _place != place:
				# The other stones only waited for somebody to come back.
				_place.lower()
			place.raise()
			return true
	return false

func _on_raised(place: MemoryPlace) -> void:
	_place = place
	_hud.play_sound(ECHO_SOUND)
	_runner.mark.flare(1.0)
	# A fall leads back to where the lantern was raised.
	_runner.secure(place.ground(0.12))
	_guide.refresh()

func _on_lapsed(place: MemoryPlace) -> void:
	if place == _place:
		_place = null
	if not place.is_taken:
		_hud.notify("The stones have forgotten it again   ·   Raise the lantern once more", MarkEmblem.LINE, 3)
	_wait = 0.0
	_guide.refresh()

func _on_taken(place: MemoryPlace) -> void:
	_place = place
	_begin("stone")

func _begin(which: String) -> void:
	scene = which
	clock = 0.0
	_step = 0
	_hud.set_scene(true)
	staged.emit(true)
	if which == "stone":
		_asked = 0
		_place.showing = true
		_hud.play_sound(WAKE_SOUND)
	elif which == "ring":
		night.prepare()
		_in_ring.show()
		_on_hip.hide()

func _end_scene() -> void:
	scene = ""
	_camera.shot_share = 0.0
	_hud.narrator.hush()
	_hud.set_scene(false)
	staged.emit(false)

func skip() -> void:
	if night.staging():
		night.skip()
		return
	match scene:
		"stone":
			_stone_over()
		"ring":
			_cross()
		"told", "kept":
			_hud.title_card("", "")
			_finish_chapter()

func _speak_lines(lines: Array) -> void:
	while _step < lines.size() and clock >= lines[_step][0]:
		_hud.narrator.say(lines[_step][1], lines[_step][2])
		_step += 1

func _show_stone() -> void:
	_place.play(clock)
	_speak_lines(_place.spec.words)
	var shot: Array = _place.shot(clock)
	_camera.compose(shot[0], shot[1], shot[2])
	_camera.shot_share = minf(smoothstep(0.0, 0.9, clock), 1.0 - smoothstep(_place.spec.seconds - 0.8, _place.spec.seconds, clock))
	if clock >= _place.spec.seconds:
		_stone_over()

func _stone_over() -> void:
	if showing:
		let_go()
		return
	_place.stop_playing()
	_end_scene()
	if _place.id == "vi_count":
		_ask(TruthTale.COUNTS[_asked][0], TruthTale.COUNTS[_asked])
	else:
		_remember()

## The lantern wants to know whether somebody really looked.
func _ask(words: String, question: Array) -> void:
	var answers := []
	for i in question[1].size():
		answers.append([question[1][i], _answer.bind(i == question[2])])
	speaking.emit()
	_hud.show_dialogue(_place.target, words, answers)

func _answer(right: bool) -> void:
	if not right:
		_hud.show_dialogue(_place.target, TruthTale.MISCOUNTED, [["Show me again", func() -> void:
			_hud.close_dialogue()
			_begin("stone")]])
		return
	_asked += 1
	if _asked < TruthTale.COUNTS.size():
		_ask(TruthTale.COUNTS[_asked][0], TruthTale.COUNTS[_asked])
		return
	_hud.close_dialogue()
	_remember()

func _remember() -> void:
	var place := _place
	place.showing = false
	place.left = MemoryPlace.AFTER
	var first := not has(place.id)
	_tell(place.id)
	# What Owen could have told about it, the stone has told now.
	_progress.remember(place.spec.old)
	_learn(place.spec.echo)
	if first:
		_progress.reward(PLACE_XP)
		_hud.notify("A splinter remembers   ·   %d of %d" % [count(), PLACES.size()], MarkEmblem.LINE, 4)

# --- Conversations ---

## Whether the story has something to say here. Then it has been dealt with.
func talk(target: InteractionTarget) -> bool:
	if target == _owen.target:
		return _talk_owen()
	if target == _journey.guide.target and has("vi_owen") and not has("vi_tharser") and _journey.place != TutorialJourney.WELL:
		_page(target, "tharser")
		return true
	return false

func _talk_owen() -> bool:
	if not begun() or is_over():
		return false
	match post:
		"":
			_page(_owen.target, "closing")
		"arch":
			_page(_owen.target, _next_reaction() if has("vi_lantern") else "arch")
		"gate":
			_page(_owen.target, "pale" if has("vi_seen") else "gate")
		"plaza":
			_page(_owen.target, "choice" if has("vi_tharser") else "bench")
	return true

## One word about everything that the runner brings back.
func _next_reaction() -> String:
	for id: String in PLACES:
		if has(id) and not _reacted.has(id):
			_reacted[id] = true
			return id
	return "all" if count() >= PLACES.size() else "where"

func _page(who: InteractionTarget, id: String) -> void:
	var page: Array = TruthTale.PAGES[id]
	if who == _journey.guide.target:
		_hud.play_voice(GameHUD.REPLY if _hud.page == "dialogue" else GameHUD.GREET)
	var answers := []
	for answer: Array in page[1]:
		answers.append([answer[0], _go_on.bind(who, answer[1])])
	_hud.show_dialogue(who, page[0], answers)

func _go_on(who: InteractionTarget, next: String) -> void:
	match next:
		"!close":
			_hud.close_dialogue()
		"!next":
			_page(who, _next_reaction())
		"!lantern":
			_tell("vi_lantern")
			_wait = 0.0
			_arrange()
			_hud.close_dialogue()
			_hud.notify("Owen's lantern   ·   It burns brighter where something happened", MarkEmblem.LINE, 5)
			_hud.play_sound(WAKE_SOUND)
		"!owen":
			_tell("vi_owen")
			_hud.close_dialogue()
		"!journey":
			_journey.talk()
		"!tharser":
			_tell("vi_tharser")
			_learn("truth_list")
			_hud.close_dialogue()
			_council = 0.0
			_line = 0
		"!tell", "!keep":
			_hud.close_dialogue()
			_decide(next == "!tell")
		_:
			_page(who, next)

## Owen still wonders about it, after a promise to keep it quiet.
func asides() -> Array:
	if has("vi_kept") and not has("vi_told"):
		return [["Do they still not know?", _page.bind(_owen.target, "again")]]
	return []

## Two voices that nobody was supposed to hear. The mark lets them through.
func _overhear(delta: float) -> void:
	if _council < 0.0 or not _hud.page.is_empty() or _hud.announcing() or staging() or _journey.travelling:
		return
	if _council == 0.0:
		_runner.mark.flare(1.4)
		_hud.play_sound(ECHO_SOUND)
	_council += delta
	_runner.mark.resonance = maxf(_runner.mark.resonance, 0.8)
	while _line < TruthTale.COUNCIL.size() and _council >= TruthTale.COUNCIL[_line][0]:
		_hud.narrator.say(TruthTale.COUNCIL[_line][1], TruthTale.COUNCIL[_line][2])
		_line += 1
	if _council > 19.5:
		_council = -1.0

# --- The ring, and the evening behind it ---

func _show_ring() -> void:
	var route := _valley.old_route
	var t := clock
	var again := has("vi_seen") and not showing
	var fly := smoothstep(0.9, 3.1, t)
	if not again:
		var hand := _runner.global_position + Vector3.UP * 1.05
		var way := hand.lerp(_ring_place(), fly)
		_in_ring.global_position = way + Vector3.UP * sin(fly * PI) * 0.55
		_in_ring.scale = Vector3.ONE * lerpf(0.8, 1.7, fly)
		route.whole = smoothstep(3.0, 4.0, t) * 0.7
	if _step == 0 and t > (0.6 if again else 3.0):
		_step = 1
		_hud.play_sound(preload("res://assets/audio/awakening_rise.wav"))
		_runner.mark.flare(1.4)
	route.held = smoothstep(1.0, 2.4, t) if again else smoothstep(3.3, 4.8, t)
	var near := smoothstep(0.0, 5.0, t)
	# Tharser and Owen stand on the left, so this looks past them.
	_camera.compose(route.beside(Vector3(3.3 - 0.5 * near, 2.1, 6.3 - 0.9 * near)), route.beside(Vector3(-0.3, 1.7, 0.0)), 50.0)
	var seconds := RING_SECONDS - (2.2 if again else 0.0)
	_camera.shot_share = minf(smoothstep(0.0, 0.8, t), 1.0 - smoothstep(seconds - 0.9, seconds, t))
	if t >= seconds:
		_cross()

func _cross() -> void:
	_end_scene()
	var route := _valley.old_route
	route.held = 1.0
	_in_ring.global_position = _ring_place()
	_in_ring.scale = Vector3.ONE * 1.7
	_crossing = true
	_ring.enabled = false
	var foot := route.beside(Vector3.ZERO)
	foot.y = _runner.global_position.y
	if not _journey.pass_through(foot, NightLayout.spot(), RiftPassage.LIGHT, 1.5, night.enter):
		_crossing = false
		route.held = 0.0

func _on_crossed() -> void:
	if not _crossing:
		return
	_crossing = false
	_valley.old_route.held = 0.0
	if _journey.place == NightLayout.ID:
		night.showing = showing
		night.begin()

func _wake_up() -> void:
	if showing:
		let_go()
	else:
		_come_back(true)

## Out of the evening. Nothing is lost by leaving it early.
func leave_night() -> void:
	if night.active():
		_come_back(false)

func _come_back(seen: bool) -> void:
	night.leave()
	_hud.flash(Color(0.74, 0.90, 1.0, 1.0))
	var route := _valley.old_route
	var back := route.beside(BACK_AT_GATE)
	var toward := route.beside(OWEN_AT_GATE) - back
	_runner.place_at(back, atan2(-toward.x, -toward.z))
	_runner.secure(back)
	_camera.face((toward * Vector3(1, 0, 1)).normalized())
	_camera.settle(back)
	_journey.tracker.set_island("anchor")
	if not seen:
		return
	if not has("vi_seen"):
		_tell("vi_seen")
		_learn("truth_held")
		_progress.remember("owen_back")
		_progress.reward(PLACE_XP)
	_wait = 0.0

# --- Who may know ---

func _decide(told: bool) -> void:
	_valley.life.gather(TruthTale.CIRCLE, POSTS.plaza[0], true)
	var beside := ExpansionLayout.ground(POSTS.plaza[0] + Vector2(1.35, -0.25), 0.05)
	_runner.place_at(beside, PI)
	_camera.face(Vector3.BACK)
	_camera.settle(beside)
	_owen.set_rest(PI)
	_begin("told" if told else "kept")

func _show_end() -> void:
	var t := clock
	_speak_lines(TruthTale.TOLD if scene == "told" else TruthTale.KEPT)
	var middle := ExpansionLayout.ground(VillagePaths.SPOTS[&"plaza"])
	var owen := _owen.global_position
	if t < 4.4:
		var near := smoothstep(0.0, 4.4, t)
		_camera.compose(middle + Vector3(2.3 - 0.5 * near, 2.15, 6.6 - 0.8 * near), owen + Vector3(0.1, 1.15, 0.0), 44.0)
	elif t < 8.0:
		var slide := (t - 4.4) * 0.10
		_camera.compose(owen + Vector3(-1.3 + slide, 1.95, -2.5), middle + Vector3(0.2 + slide, 0.95, 2.2), 52.0)
	elif t < 11.8:
		var tobias := ExpansionLayout.ground(VillagePaths.SPOTS[&"ring_tobias"])
		var near := smoothstep(8.0, 11.8, t)
		_camera.compose(tobias + Vector3(0.75, 1.62, -2.5 + 0.35 * near), tobias + Vector3(0.0, 1.46, 0.0), 38.0)
	else:
		var rise := smoothstep(11.8, END_SECONDS, t)
		_camera.compose(middle + Vector3(-1.5, 2.6 + 6.5 * rise, 9.5 + 6.0 * rise), middle + Vector3(-1.5, 1.2 + 5.5 * rise, -14.0), 54.0)
	if _step == 4 and t > 15.8:
		_step = 5
		_hud.title_card("CHAPTER VII", "The Forsaken God   ·   To be continued", GameTheme.HONEY)
		_hud.play_sound(GameHUD.WAKE_SOUND)
	_camera.shot_share = 1.0 - smoothstep(END_SECONDS - 0.9, END_SECONDS, t)
	if t >= END_SECONDS:
		_finish_chapter()

func _finish_chapter() -> void:
	if showing:
		let_go()
		return
	var told := scene == "told"
	var first := not is_over()
	_end_scene()
	_tell("vi_told" if told else "vi_kept")
	if first:
		_progress.reward(CHAPTER_XP)
	_wait = 0.0
