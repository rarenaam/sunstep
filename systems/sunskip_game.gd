class_name SunskipGame
extends Node3D

const TOKEN := preload("res://scenes/sun_token.tscn")
const OMEN_WAIT := 2.5

@export var progress_path := ParkourProgress.DEFAULT_SAVE
@export var show_title := true

@onready var valley: WillowRun = $WillowRun
@onready var player: SunskipRunner = $Runner
@onready var camera: FollowCamera = $FollowCamera
@onready var hud: GameHUD = $HUD
@onready var ambience: WorldAmbience = $Ambience

var preferences := SunskipPreferences.new()
var progress := ParkourProgress.new()
var challenges := ChallengeSession.new()
var journey := TutorialJourney.new()
var defense := IslandDefense.new()
var missions := MissionRun.new()
var desk := MissionDesk.new()
var war := CenterWar.new()
var center := CenterDesk.new()
var blade := BladeFighter.new()
var village := VillageTalk.new()
var talk := Conversation.new()
var session := NetSession.new()
var quality := PictureQuality.new()
var soundtrack := Soundtrack.new()
var developer := DeveloperMode.new()
var hints := FieldHints.new()
var magic := MagicCaster.new()
var astral := AstralForm.new()
var beyond := BeyondJourney.new()
var opening := OpeningJourney.new()
var guide := StoryGuide.new()
var truth := TruthJourney.new()
var blur := MotionBlur.new()
var underwater := UnderwaterView.new()
var show := ArcaneShow.new()
var _suns := Node3D.new()
var _held := false
## A conversation in a place where the world may go on.
var _living := false
var _omen_wait := OMEN_WAIT
var _quitting := false

func _ready() -> void:
	# First, because others borrow from it.
	show.name = "ArcaneShow"
	show.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(show)
	player.spawn = valley.spawn_point.global_position
	player.respawn()
	camera.attach(player)
	ambience.listener = player
	for resident in valley.residents:
		resident.watcher = player
	valley.old_route.watcher = player
	valley.night.walker = player
	valley.beyond.visitor = player

	progress.name = "Progress"
	progress.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(progress)
	progress.configure(player, progress_path)
	player.progression = progress
	player.mark.grow(progress.phase, progress.essence(), false)
	progress.grown.connect(func() -> void: player.mark.grow(progress.phase, progress.essence()))
	valley.homecoming.setup(progress.chronicle)
	valley.homecoming.watched = func() -> bool: return not journey.travelling and journey.place in [TutorialJourney.HOME, "forest", "ridge"] and hud.page.is_empty()
	valley.homecoming.came_home.connect(func(_land: String, way: String) -> void:
		hud.notify("A piece of the world comes home   ·   Look %s" % way, MarkEmblem.LINE, 4))
	challenges.name = "ChallengeSession"
	challenges.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(challenges)
	challenges.setup(player, progress, WillowTrials.build())
	challenges.began.connect(_begin_trial)
	challenges.completed.connect(_show_result)
	challenges.completed.connect(func(done: Dictionary) -> void:
		if not str(done.rating).is_empty():
			progress.chronicle.note("trial", {"title": done.title, "rating": done.rating}))
	challenges.checkpoint_reached.connect(func(_number: int, _count: int) -> void: hud.play_ui())

	preferences.load_settings()
	preferences.apply(camera)
	quality.name = "PictureQuality"
	add_child(quality)
	quality.setup(valley)
	quality.shown.connect(show.set_tier)
	quality.changed.connect(_on_quality)
	hud.frames.quality = quality
	_show_picture()
	hud.settings = preferences
	hud.rift_veil.settings = preferences
	hud.developer_tools = OS.get_cmdline_user_args().has("--parkour-dev")
	hud.connect_world(player, progress, challenges, ExpansionLayout.tokens().size())
	hud.settings_changed.connect(func() -> void: preferences.apply(camera))
	hud.picture_changed.connect(_show_picture)
	hud.settings_closed.connect(_save_settings)
	hud.resume_pressed.connect(_play)
	hud.quit_pressed.connect(_quit)
	hud.retry_pressed.connect(challenges.restart)
	hud.save_pressed.connect(func() -> void: hud.save_feedback(progress.save_now()))
	hud.practice_changed.connect(_practice)
	hud.reset_confirmed.connect(_reset_progress)
	player.stamina.changed.connect(hud.set_stamina)
	hud.set_stamina(player.stamina.ratio(), player.stamina.exhausted)
	player.interactions.target_changed.connect(hud.set_target)
	player.interactions.interaction_requested.connect(_open_interaction)

	defense.name = "IslandDefense"
	defense.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(defense)
	defense.setup(player, valley.wellspring, progress.defended, progress.phase >= 2)
	defense.foe_fell.connect(func(_kind: HollowCreature.Kind, _way: String) -> void: progress.strike())
	defense.runner_hurt.connect(hud.on_hurt)
	defense.held.connect(func(level: int) -> void:
		hud.on_island_held(progress.defend(level))
		progress.chronicle.note("wellspring", {"level": level, "count": progress.defended}))
	defense.stage_changed.connect(_follow_attack)
	hud.connect_defense(player, defense)
	soundtrack.name = "Soundtrack"
	soundtrack.mood = valley.mood
	soundtrack.defense = defense
	add_child(soundtrack)
	defense.rehearse(camera.view)

	journey.name = "TutorialJourney"
	journey.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(journey)
	journey.setup(player, camera, progress, hud, defense)
	journey.departing.connect(resume)
	journey.moved.connect(func(_place: String) -> void: challenges.clear())
	journey.entered.connect(_enter_island)
	journey.lesson_learned.connect(func(id: String, count: int) -> void: hud.on_lesson(TutorialJourney.LESSONS[id][0], count))
	journey.finished.connect(hud.on_tutorial_finished)
	journey.finished.connect(func() -> void: progress.chronicle.note("school"))
	missions.name = "Missions"
	missions.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(missions)
	missions.setup(player, journey, progress, valley)
	missions.foe_fell.connect(func(_kind: HollowCreature.Kind, _way: String) -> void: progress.strike())
	missions.runner_hurt.connect(hud.on_hurt)
	missions.scorched.connect(progress.magic.award)
	missions.ended.connect(_remember_mission)
	missions.ended.connect(func(_result: MissionRun.Result) -> void: hud.on_mission_done())
	missions.invited.connect(_on_invitation)
	missions.went_on.connect(func() -> void: _enter_island(Drift.ID))
	hud.connect_missions(player, missions)
	hud.mission_left.connect(func() -> void:
		resume()
		if missions.stage == MissionRun.Stage.OPEN and missions.is_known(missions.plan):
			progress.chronicle.note("gave_up", {"level": missions.plan.level})
		missions.leave())
	hud.mission_restarted.connect(func() -> void:
		resume()
		missions.restart())
	desk.name = "MissionDesk"
	desk.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(desk)
	desk.setup(missions, journey, progress, hud)
	desk.opened.connect(_freeze)
	magic.name = "Magic"
	magic.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(magic)
	magic.setup(player, camera, defense, progress.magic)
	magic.missions = missions
	magic.blocked = func() -> bool: return _held or journey.travelling or beyond.staging() or opening.active() or truth.staging() or truth.night.active() or player.flying or not player.local_input.enabled
	defense.scorched.connect(progress.magic.award)
	_open_center()
	astral.name = "AstralForm"
	astral.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(astral)
	astral.setup(player, progress.magic)
	astral.blocked = _why_no_flight
	hud.connect_magic(magic, astral)
	magic.rehearse(camera.view)
	player.astral.rehearse(camera.view)
	show.rehearse(camera.view)
	progress.magic.level_reached.connect(func(level: int) -> void:
		_celebrate("violet")
		progress.chronicle.note("mastery", {"level": level}))
	beyond.name = "BeyondJourney"
	beyond.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(beyond)
	beyond.setup(player, camera, progress, hud, journey, valley)
	beyond.staged.connect(func(on: bool) -> void:
		_hold()
		if not on and progress.magic.awakened and not progress.magic.explained and not developer.scenes.playing():
			magic.turn(true))
	beyond.speaking.connect(_speak)
	opening.name = "OpeningJourney"
	opening.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(opening)
	opening.setup(player, camera, progress, hud, journey, valley)
	opening.staged.connect(func(_on: bool) -> void: _hold())
	opening.speaking.connect(_speak)
	hud.opening = opening.active
	hud.opening_wanted.connect(_begin_story)
	hud.opening_left.connect(func() -> void:
		resume()
		opening.leave_out())
	valley.life.setup(valley, player, hud)
	guide.name = "StoryGuide"
	guide.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(guide)
	guide.setup(player, progress, journey, valley, beyond, hud)
	guide.held_up = func() -> bool: return progress.can_ascend() or _east_is_news() or truth.busy() or developer.scenes.playing()
	hud.connect_story(player, guide)
	truth.name = "TruthJourney"
	truth.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(truth)
	truth.setup(player, camera, progress, hud, journey, valley, guide)
	truth.staged.connect(func(_on: bool) -> void: _hold())
	truth.speaking.connect(_speak)
	journey.memory = truth.night
	hud.remembering = truth.night.active
	hud.memory_left.connect(func() -> void:
		resume()
		truth.leave_night())
	astral.began.connect(func() -> void: progress.chronicle.tell("flew"))
	blur.setup(camera, player, preferences)
	hud.screen.add_child(blur)
	hud.screen.move_child(blur, 0)
	underwater.setup(camera, preferences)
	hud.screen.add_child(underwater)
	hud.screen.move_child(underwater, 1)
	hud.show_island(journey.place)
	_set_mood()
	_set_up_tools()
	hints.name = "FieldHints"
	hints.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hints)
	hints.setup(player, camera, progress, preferences, hud, journey, challenges, magic)
	hints.looked = func() -> int: return opening.looked.size()
	village.name = "VillageTalk"
	village.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(village)
	village.setup(valley, progress, hud)
	village.asides = truth.asides
	village.knows = truth.has
	talk.name = "Conversation"
	add_child(talk)
	_start_talking()

	_suns.name = "TrailSuns"
	_suns.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_suns)
	_place_suns()
	get_tree().auto_accept_quit = false

	session.name = "NetSession"
	add_child(session)
	session.setup(player)
	session.share(defense)
	session.share_missions(missions)
	session.share_magic(magic)
	session.share_center(war, blade)
	session.changed.connect(_hold)
	session.changed.connect(func() -> void:
		valley.mood.together = session.is_online()
		if session.is_online():
			# What everybody shares goes at its own pace again.
			developer.speed = 1.0
			developer.frozen = false
			valley.mood.stopped = false)
	session.changed.connect(func() -> void:
		defense.lead(session.state != NetSession.State.PLAYING, progress.defended, progress.phase >= 2)
		missions.lead(session.state not in [NetSession.State.PLAYING, NetSession.State.RECONNECTING])
		war.lead(session.state not in [NetSession.State.PLAYING, NetSession.State.RECONNECTING]))
	session.entered.connect(_enter_together)
	hud.connect_online(session)
	if show_title:
		_freeze()
		hud.online.show_title()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## The war at The Center, and the weapon to fight it with.
func _open_center() -> void:
	war.name = "CenterWar"
	war.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(war)
	war.setup(player, valley.center)
	war.runner_hurt.connect(hud.on_hurt)
	war.scorched.connect(progress.magic.award)
	war.went_down.connect(func() -> void:
		journey.passage.catch_fall(CenterLayout.spot().arrival_point(), 0.0))
	player.fell.connect(war.fell_off)
	magic.war = war
	blade.name = "BladeFighter"
	blade.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(blade)
	blade.setup(player, camera, magic)
	blade.war = war
	blade.field = magic.field
	blade.blocked = magic.blocked
	blade.might = progress.might
	center.name = "CenterDesk"
	add_child(center)
	center.setup(war, blade, player, camera, progress, hud, journey)
	center.opened.connect(_freeze)
	center.busy = func() -> bool: return _held or developer.scenes.playing()
	center.story_waits = opening.wanted
	hud.connect_center(player, center)
	hud.center_wanted.connect(func() -> void:
		center.start_here()
		resume())
	if not progress.weapon.is_empty():
		blade.take(progress.weapon)

## Whoever makes this game can see and change everything.
func _set_up_tools() -> void:
	developer.name = "DeveloperMode"
	add_child(developer)
	developer.setup(player, camera, progress, journey, {"guide": guide, "truth": truth, "opening": opening, "beyond": beyond,
		"defense": defense, "missions": missions, "war": war, "blade": blade, "magic": magic, "astral": astral, "valley": valley, "hud": hud, "preferences": preferences,
		"together": session.is_online})
	hud.developer = developer
	developer.changed.connect(func(_on: bool) -> void: _hold())
	developer.going_on.connect(resume)
	developer.retold.connect(_show_save)
	developer.scenes.staged.connect(func(on: bool) -> void:
		if on:
			challenges.clear()
		session.alone = on or journey.place in [HomeLayout.ID, NightLayout.ID]
		_hold())
	developer.scenes.over.connect(_open_tools)

## Everybody with something to say can be asked something else as well.
func _start_talking() -> void:
	talk.setup(hud, TalkFacts.known(progress, truth, valley.life), TalkFacts.blanks(progress, guide))
	for person: TrailNPC in valley.residents + valley.life.folk:
		talk.introduce(person.target, person.profile.speaker, person.is_turned_away)
	talk.introduce(journey.guide.target, "Tharser", opening.active, hud.play_voice.bind(GameHUD.REPLY))
	talk.introduce(beyond.wizard_target(), "The wizard", beyond.staging, hud.play_voice.bind(GameHUD.REPLY, 0.62))
	talk.instead = village.keeps_quiet
	talk.errand = func(who: String, words: String) -> bool: return who == "Tharser" and journey.asked_to_travel(words)
	talk.awaited = TalkFacts.awaited.bind(guide)

func _process(delta: float) -> void:
	valley.mood.wanted = _gloom()
	RenderingServer.global_shader_parameter_set(&"walker", player.get_global_transform_interpolated().origin)
	if progress.phase >= 2 or session.somebody_awakened():
		defense.invade()
	if _held and not opening.active() or journey.travelling:
		return
	player.mark.resonance = maxf(opening.resonance(), maxf(journey.resonance(), valley.old_route.nearness()))
	if not opening.active() and not truth.busy() and not developer.scenes.playing() and hud.page.is_empty() and challenges.active == null and not hud.announcing() and not _in_battle():
		if progress.can_ascend():
			_ascend()
		elif progress.phase >= 2:
			_watch_the_east(delta)

## A trial is a run on foot, and a scene belongs to whoever is telling it.
func _why_no_flight() -> String:
	if developer.scenes.playing():
		return "" if developer.scenes.act.id == "astral" else "."
	if _held or journey.travelling or beyond.staging() or opening.active() or truth.staging():
		return "."
	if truth.night.active():
		return "This is a memory   ·   Your body is somewhere else already"
	return "Trials are run on foot   ·   X ends this one" if challenges.active != null else ""

func _gloom() -> float:
	if developer.gloom >= 0.0:
		return developer.gloom
	if journey.place == Drift.ID:
		return missions.gloom()
	return defense.gloom() if journey.place == TutorialJourney.WELL else 0.0

func _set_mood() -> void:
	valley.mood.choose(preferences.day_moves, preferences.hour)

## Everything the player chose about the picture.
func _show_picture() -> void:
	quality.choose(preferences.quality, preferences.fitting_quality)
	hud.frames.turn(preferences.show_fps)
	_set_mood()

## Tells once that Wellspring needs help, as soon as nothing else is going on.
func _watch_the_east(delta: float) -> void:
	if _omen_wait <= 0.0:
		return
	_omen_wait -= delta
	if _omen_wait <= 0.0 and progress.defended == 0 and journey.place != TutorialJourney.WELL:
		hud.on_omen()

func _east_is_news() -> bool:
	return _omen_wait > 0.0 and progress.phase >= 2 and progress.defended == 0 and journey.place != TutorialJourney.WELL

func _in_battle() -> bool:
	return missions.inside or war.here() and war.stage != CenterWar.Stage.IDLE or defense.fighting() and defense.on_island(player.global_position)

## The mark takes its next shape, and with it come new abilities.
func _ascend() -> void:
	var gifts: Array[String] = []
	for id in progress.ascend():
		gifts.append(str(progress.skill_info(id).name))
	hud.on_phase(progress.phase, gifts)
	progress.chronicle.note("phase", {"level": progress.phase})
	_celebrate("mark")

## Light opens like a flower around whoever has grown.
func _celebrate(colors: String) -> void:
	ArcaneShow.play("growth", player.global_position + Vector3.UP * 0.03, 1.0, Vector3.RIGHT, colors)

## The keys of the Developer Tools. They also work halfway through a scene, and
## then no other key does. Returns true when the event has been dealt with.
func _take_tool_key(event: InputEvent) -> bool:
	if not developer.on or not hud.page.is_empty() or not (event is InputEventKey and event.pressed):
		return false
	var scenes := developer.scenes
	if scenes.playing():
		if event.is_action_pressed("pause_game"):
			_thaw()
			scenes.stop()
			return true
		if event.is_action_pressed("interact"):
			_thaw()
			scenes.next()
			return true
		if event.is_action_pressed("restart_trial"):
			_thaw()
			scenes.again()
			return true
	match (event as InputEventKey).physical_keycode:
		KEY_K:
			developer.frozen = not developer.frozen and not session.is_online()
		KEY_V:
			camera.let_loose(not camera.loose)
		KEY_H:
			hud.bare = not hud.bare
		KEY_L:
			if scenes.playing():
				scenes.looped = not scenes.looped
			else:
				_thaw()
				scenes.play(scenes.last if not scenes.last.is_empty() else ["beyond_ritual"], DeveloperPage.repeats)
		KEY_O:
			_thaw()
			if scenes.playing():
				scenes.stop()
			else:
				_open_tools()
		_:
			return scenes.playing()
	_hold()
	return true

func _thaw() -> void:
	developer.frozen = false
	_hold()

func _open_tools() -> void:
	_freeze()
	hud.play_page()
	hud.show_development()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if _take_tool_key(event):
		get_viewport().set_input_as_handled()
		return
	if journey.travelling:
		return
	if beyond.staging():
		if event.is_action_pressed("pause_game") or event.is_action_pressed("interact"):
			beyond.skip()
			get_viewport().set_input_as_handled()
		return
	if opening.staging():
		if event.is_action_pressed("pause_game") or event.is_action_pressed("interact"):
			opening.skip()
			get_viewport().set_input_as_handled()
		return
	if truth.staging():
		if event.is_action_pressed("pause_game") or event.is_action_pressed("interact"):
			truth.skip()
			get_viewport().set_input_as_handled()
		return
	if hud.page == "primer" and hud.primer.take(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause_game"):
		_back_or_pause()
	elif event.is_action_pressed("interact"):
		if hud.page in ["conversation", "training"]:
			resume()
		elif hud.page == "dialogue":
			hud.choose_focused()
		elif hud.page.is_empty():
			player.interactions.request()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_T and hud.start_question():
		pass
	elif event.is_action_pressed("field_guide"):
		if hud.page in ["journal", "training"]:
			resume()
		elif hud.page.is_empty() or hud.page == "pause":
			_freeze()
			hud.play_page()
			hud.show_journal()
	elif event.is_action_pressed("restart_trial") and (hud.page.is_empty() or hud.page == "result"):
		if challenges.active != null or hud.page == "result":
			challenges.restart()
	elif event.is_action_pressed("end_trial") and hud.page.is_empty():
		if missions.inside and challenges.active == null:
			_freeze()
			hud.play_page()
			hud.show_leave()
		elif war.taking_part():
			_freeze()
			hud.play_page()
			center.show_leave()
		elif truth.night.active():
			truth.leave_night()
		else:
			challenges.stop()
	elif event.is_action_pressed("join_mission") and hud.page.is_empty() and missions.can_follow() and not opening.active():
		missions.go()
	else:
		return
	get_viewport().set_input_as_handled()

func pause() -> void:
	_freeze()
	hud.show_pause()

## The first thing a new player does is live through the evening it all began.
func _play() -> void:
	if hud.online.at_title and opening.wanted():
		_begin_story()
	else:
		resume()

func _begin_story() -> void:
	resume()
	opening.begin()

func resume() -> void:
	hud.hide_page()
	hud.online.at_title = false
	missions.forget_offer()
	_held = false
	_living = false
	_hold()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _freeze() -> void:
	_held = true
	_hold()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## A page stops the world, but not while friends are running around in it.
func _hold() -> void:
	get_tree().paused = (_held and not _living or developer.frozen) and not session.is_online()
	camera.waiting = _held
	player.local_input.enabled = not _held and not beyond.staging() and not opening.staging() and not truth.staging() and not developer.scenes.playing() and not camera.loose

## Nothing in The Beyond is in a hurry, so talking there stops nobody.
func _speak() -> void:
	_living = true
	_freeze()

## Newcomers line up beside the start instead of inside each other.
func _enter_together() -> void:
	if journey.place == TutorialJourney.HOME and player.global_position.distance_to(player.spawn) < 2.5:
		var side := Vector3.RIGHT.rotated(Vector3.UP, camera.yaw)
		var place := randi_range(1, 2) * (1 if randf() < 0.5 else -1)
		player.place_at(player.spawn + side * place * 1.1, camera.yaw)
	_play()

func _back_or_pause() -> void:
	hud.play_page()
	match hud.page:
		"settings":
			hud.leave_settings()
		"reset":
			hud.show_development()
		"development":
			hud.show_pause()
		"title":
			pass
		"together", "join", "host", "lobby":
			hud.online.back()
		"", "boost":
			pause()
		_:
			resume()

func _open_interaction(target: InteractionTarget) -> void:
	if target == valley.wellspring.target:
		defense.wake()
		return
	if target.has_meta(&"anchor"):
		if missions.inside and desk.touch_anchor():
			_freeze()
		return
	if center.open(target):
		return
	if target.has_meta(&"trial"):
		challenges.start(challenges.lookup(str(target.get_meta(&"trial"))))
		return
	if opening.open(target) or beyond.open(target) or truth.open(target):
		return
	if beyond.is_wizard(target):
		hud.play_page()
		beyond.talk()
		return
	valley.life.attend(target)
	_freeze()
	hud.play_page()
	if truth.talk(target):
		return
	if target == journey.guide.target:
		journey.talk()
		return
	if not village.open(target):
		hud.show_interaction(target)

func _begin_trial(route: ChallengeRoute) -> void:
	var direction := route.start_direction.normalized()
	player.place_at(route.start + Vector3.UP * 0.095, atan2(-direction.x, -direction.z))
	camera.face(direction)
	resume()
	hud.play_ui()

func _enter_island(place: String) -> void:
	var heart := BeyondLayout.CENTER
	if place == Drift.ID:
		heart = missions.plan.middle
	elif place == NightLayout.ID:
		heart = NightLayout.heart()
	elif place == CenterLayout.ID:
		heart = CenterLayout.CENTER
	valley.show_world(place, heart)
	soundtrack.away = place in [BeyondLayout.ID, CenterLayout.ID, HomeLayout.ID, NightLayout.ID]
	# A room and a memory belong to one person.
	session.alone = place in [HomeLayout.ID, NightLayout.ID]
	ambience.away = soundtrack.away
	if journey.travelling:
		valley.mood.arrive(place, _gloom())
	else:
		valley.mood.enter(place)
	hud.show_island(place)
	if place == Drift.ID:
		hud.mission.open(missions.plan)

func _on_invitation() -> void:
	if opening.active():
		return
	hud.notify("Your friends opened mission %d   ·   J  Go there" % missions.plan.level, MarkEmblem.LINE, 4)

func _on_quality(level: int) -> void:
	preferences.fitting_quality = level
	preferences.save_settings()
	hud.on_quality(PictureQuality.NAMES[level])

func _follow_attack(stage: IslandDefense.Stage) -> void:
	if defense.showing:
		return
	var here := defense.on_island(player.global_position)
	if stage == IslandDefense.Stage.LOST and here:
		progress.chronicle.note("well_lost")
		journey.regroup()
	elif stage == IslandDefense.Stage.WAKING and not here:
		hud.on_attack_elsewhere()

## The people at home hear about it, and the piece comes back.
func _remember_mission(result: MissionRun.Result) -> void:
	var plan := missions.plan
	if plan.goal == MissionPlan.Goal.HERALD:
		progress.chronicle.tell("herald")
	progress.chronicle.bring_home(plan.land)
	progress.chronicle.note("mission", {"level": plan.level, "title": plan.title, "land": plan.land, "goal": int(plan.goal),
		"stars": result.stars, "falls": result.falls, "hits": result.hits})

func _show_result(result: Dictionary) -> void:
	_freeze()
	hud.play_ui()
	hud.show_trial_result(result)

func _place_suns() -> void:
	var locations := ExpansionLayout.tokens()
	for id: String in locations:
		if progress.collected.has(id):
			continue
		var placement: Array = locations[id]
		var token := TOKEN.instantiate() as SunToken
		token.name = id.replace("-", "_")
		token.identifier = id
		token.kind = placement[1]
		token.position = placement[0]
		token.progress = progress
		token.runner = player
		token.add_to_group(&"suns")
		_suns.add_child(token)
		token.picked_up.connect(hud.on_pickup)
		token.picked_up.connect(func(_id: String, _kind: String, _xp: int) -> void:
			if progress.collected.size() in [5, 10, 17]:
				progress.chronicle.note("suns", {"count": progress.collected.size()}))

func _practice(enabled: bool) -> void:
	challenges.clear()
	_thaw()
	developer.turn(enabled)

## Another save counts from now on. Everything shows what stands in it.
func _show_save() -> void:
	challenges.clear()
	player.mark.grow(progress.phase, progress.essence(), false)
	if not session.is_online():
		# With friends around it is their fight as well.
		defense.remember(progress.defended, progress.phase >= 2)
	valley.homecoming.start_over()
	truth.start_over()
	_omen_wait = OMEN_WAIT
	hud.show_island(journey.place)
	for token in _suns.get_children():
		_suns.remove_child(token)
		token.queue_free()
	_place_suns()
	hud.refresh_collection()

func _reset_progress() -> void:
	if not hud.developer_tools or hud.page != "reset":
		return
	if progress.reset_progress():
		_show_save()
		hud.show_development()
	else:
		hud.show_reset(true)

func _save_settings() -> void:
	if preferences.save_settings() != OK:
		push_warning("Sunskip could not save its local settings.")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_quit()

func _quit() -> void:
	if _quitting:
		return
	_quitting = true
	session.leave()
	progress.save_now()
	_save_settings()
	get_tree().quit()
