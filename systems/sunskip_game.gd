class_name SunskipGame
extends Node3D

const TOKEN := preload("res://scenes/sun_token.tscn")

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
var village := VillageTalk.new()
var session := NetSession.new()
var _suns := Node3D.new()
var _held := false
var _quitting := false

func _ready() -> void:
	player.spawn = valley.spawn_point.global_position
	player.respawn()
	camera.attach(player)
	ambience.listener = player
	for resident in valley.residents:
		resident.watcher = player
	valley.old_route.watcher = player

	progress.name = "Progress"
	progress.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(progress)
	progress.configure(player, progress_path)
	player.progression = progress
	player.mark.grow(progress.phase, progress.essence(), false)
	progress.grown.connect(func() -> void: player.mark.grow(progress.phase, progress.essence()))
	challenges.name = "ChallengeSession"
	challenges.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(challenges)
	challenges.setup(player, progress, WillowTrials.build())
	challenges.began.connect(_begin_trial)
	challenges.completed.connect(_show_result)
	challenges.checkpoint_reached.connect(func(_number: int, _count: int) -> void: hud.play_ui())

	preferences.load_settings()
	preferences.apply(camera)
	hud.settings = preferences
	hud.developer_tools = OS.get_cmdline_user_args().has("--parkour-dev")
	hud.connect_world(player, progress, challenges, ExpansionLayout.tokens().size())
	hud.settings_changed.connect(func() -> void: preferences.apply(camera))
	hud.settings_closed.connect(_save_settings)
	hud.resume_pressed.connect(resume)
	hud.quit_pressed.connect(_quit)
	hud.retry_pressed.connect(challenges.restart)
	hud.save_pressed.connect(func() -> void: hud.save_feedback(progress.save_now()))
	hud.practice_changed.connect(_practice)
	hud.reset_confirmed.connect(_reset_progress)
	player.stamina.changed.connect(hud.set_stamina)
	player.recovered.connect(func() -> void: hud.flash(Color("#f4fbff"), 0.0))
	hud.set_stamina(player.stamina.ratio(), player.stamina.exhausted)
	player.interactions.target_changed.connect(hud.set_target)
	player.interactions.interaction_requested.connect(_open_interaction)

	journey.name = "TutorialJourney"
	journey.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(journey)
	journey.setup(player, camera, progress, hud)
	journey.moved.connect(_change_island)
	journey.lesson_learned.connect(func(id: String, count: int) -> void: hud.on_lesson(TutorialJourney.LESSONS[id][0], count))
	journey.finished.connect(hud.on_tutorial_finished)
	hud.show_island(false)
	village.name = "VillageTalk"
	village.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(village)
	village.setup(valley, progress, hud)

	_suns.name = "TrailSuns"
	_suns.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_suns)
	_place_suns()
	get_tree().auto_accept_quit = false

	session.name = "NetSession"
	add_child(session)
	session.setup(player)
	session.changed.connect(_hold)
	session.entered.connect(_enter_together)
	hud.connect_online(session)
	if show_title:
		_freeze()
		hud.online.show_title()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_delta: float) -> void:
	if _held or journey.travelling:
		return
	player.mark.resonance = maxf(journey.resonance(), valley.old_route.nearness())
	if progress.can_ascend() and hud.page.is_empty() and challenges.active == null and not hud.announcing():
		_ascend()

## The mark takes its next shape, and with it come new abilities.
func _ascend() -> void:
	var gifts: Array[String] = []
	for id in progress.ascend():
		gifts.append(str(progress.skill_info(id).name))
	hud.on_phase(progress.phase, gifts)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or journey.travelling:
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
	elif event.is_action_pressed("field_guide"):
		if hud.page in ["journal", "training"]:
			resume()
		elif hud.page.is_empty() or hud.page == "pause":
			_freeze()
			hud.play_ui()
			hud.show_journal()
	elif event.is_action_pressed("restart_trial") and (hud.page.is_empty() or hud.page == "result"):
		if challenges.active != null or hud.page == "result":
			challenges.restart()
	elif event.is_action_pressed("end_trial") and hud.page.is_empty():
		challenges.stop()
	else:
		return
	get_viewport().set_input_as_handled()

func pause() -> void:
	_freeze()
	hud.show_pause()

func resume() -> void:
	hud.hide_page()
	hud.online.at_title = false
	_held = false
	_hold()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _freeze() -> void:
	_held = true
	_hold()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## A page stops the world, but not while friends are running around in it.
func _hold() -> void:
	get_tree().paused = _held and not session.is_online()
	player.local_input.enabled = not _held

## Newcomers line up beside the start instead of inside each other.
func _enter_together() -> void:
	if not journey.at_school and player.global_position.distance_to(player.spawn) < 2.5:
		var side := Vector3.RIGHT.rotated(Vector3.UP, camera.yaw)
		var place := randi_range(1, 2) * (1 if randf() < 0.5 else -1)
		player.place_at(player.spawn + side * place * 1.1, camera.yaw)
	resume()

func _back_or_pause() -> void:
	hud.play_ui()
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
		"":
			pause()
		_:
			resume()

func _open_interaction(target: InteractionTarget) -> void:
	if target.has_meta(&"trial"):
		challenges.start(challenges.lookup(str(target.get_meta(&"trial"))))
		return
	_freeze()
	hud.play_ui()
	if target == journey.guide.target:
		journey.talk()
		return
	if target == valley.residents[0].target:
		hud.show_journal(target, village.training_advice())
	elif not village.open(target):
		hud.show_interaction(target)

func _begin_trial(route: ChallengeRoute) -> void:
	var direction := route.start_direction.normalized()
	player.place_at(route.start + Vector3.UP * 0.095, atan2(-direction.x, -direction.z))
	camera.face(direction)
	resume()
	hud.play_ui()

func _change_island(at_school: bool) -> void:
	challenges.clear()
	hud.show_island(at_school)
	resume()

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
		_suns.add_child(token)
		token.picked_up.connect(hud.on_pickup)

func _practice(enabled: bool) -> void:
	if hud.developer_tools:
		challenges.clear()
		progress.set_developer_mode(enabled)

func _reset_progress() -> void:
	if not hud.developer_tools or hud.page != "reset":
		return
	if progress.reset_progress():
		challenges.clear()
		player.mark.grow(progress.phase, progress.essence(), false)
		hud.show_island(journey.at_school)
		for token in _suns.get_children():
			_suns.remove_child(token)
			token.queue_free()
		_place_suns()
		hud.refresh_collection()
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
