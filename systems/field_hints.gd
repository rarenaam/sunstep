class_name FieldHints
extends Node
## Teaches the game one short tip at a time, when it is of use. A tip goes away
## when the runner has done what it says, and never returns after that.

signal learned(id: String)

## What somebody with an older save has long found out.
const BASICS := ["move", "look", "jump", "sprint", "guide", "suns", "slide", "crouch", "tired", "guidebook"]
## In your own room only these come up.
const AT_HOME := ["move", "look", "home", "jump", "sprint"]
const ABILITIES := {"dash": "ground_dash", "double_jump": "double_jump", "wall_jump": "wall_jump", "wall_run": "wall_run", "float": "levitation"}

## Seconds between two tips, and before the first one.
@export var pause_between := 3.0
@export var first_wait := 1.2
## A tip that is not followed steps aside for a while. After a few times it
## does not come back.
@export var patience := 16.0
@export var rest := 45.0
@export var tries := 3
## Tips that only tell something stay this long.
@export var reading := 7.5

class Hint:
	var id := ""
	var keys: Array = []
	var words := ""
	## When it is of use, and when it is done. Without the last it is only read.
	var useful: Callable
	var done: Callable
	var shown := 0
	var ready_at := 0.0

var current: Hint
var _all: Array[Hint] = []
var _runner: SunskipRunner
var _camera: FollowCamera
var _progress: ParkourProgress
var _settings: SunskipPreferences
var _hud: GameHUD
var _journey: TutorialJourney
var _trials: ChallengeSession
var _magic: MagicCaster
var _clock := 0.0
var _quiet_until := 0.0
var _since := 0.0
var _seen := {}
var _walked := 0.0
var _turned := 0.0
var _sprinted := 0.0
var _yaw := 0.0
## How many things in the room somebody has looked at.
var looked := func() -> int: return 0
var _last := Vector3.ZERO

func setup(runner: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, settings: SunskipPreferences,
		hud: GameHUD, journey: TutorialJourney, trials: ChallengeSession, magic: MagicCaster) -> void:
	_runner = runner
	_camera = camera
	_progress = progress
	_settings = settings
	_hud = hud
	_journey = journey
	_trials = trials
	_magic = magic
	_quiet_until = first_wait
	_yaw = camera.yaw
	_last = runner.global_position
	_write_hints()
	_runner.jumped.connect(_note.bind("jump"))
	_runner.slide_started.connect(_note.bind("slide"))
	_runner.parkour_action.connect(_note)
	_runner.recovered.connect(_note.bind("fall"))
	_runner.hopped.connect(func(chain: int) -> void:
		if chain >= 2:
			_note("hop"))
	_magic.thrown.connect(func(_number: int, _from: Vector3, _way: Vector3, _traits: int) -> void: _note("cast"))
	_runner.repositioned.connect(func() -> void: _last = _runner.global_position)

## In order of importance: the first one that is of use comes up.
func _write_hints() -> void:
	_add("rift", [], "Falling is safe. A rift catches you and brings you back.", _has.bind("fall"))
	_add("tired", [], "Out of breath. Let go of Shift for a moment, and your stamina fills up again.",
		func() -> bool: return _runner.stamina.exhausted)
	_add("move", ["W", "A", "S", "D"], "Walk around", func() -> bool: return true, func() -> bool: return _walked > 4.0)
	_add("look", ["MOUSE"], "Look around", func() -> bool: return true, func() -> bool: return _turned > 1.1)
	_add("home", ["E"], "Look at the things in your room", func() -> bool: return _known("move") and _at_home(), func() -> bool: return looked.call() > 0)
	_add("jump", ["SPACE"], "Jump", _known.bind("move"), _has.bind("jump"))
	_add("sprint", ["SHIFT"], "Hold to sprint", _known.bind("jump"), func() -> bool: return _sprinted > 1.0)
	_add("guide", ["E"], "Talk to Tharser, beside the blue rift", _known.bind("sprint"), func() -> bool: return _progress.met_guide)
	for id: String in ABILITIES:
		_add(id, _keys_of(id), _words_of(id), _own.bind(ABILITIES[id]), _has.bind(id))
	_add("crystal", ["E"], "Put your hand on the splinter under the crystal. Your mark lights up, and they come for it", func() -> bool: return _at_center(),
		func() -> bool: return _progress.war_runs > 0 or _journey.center.war.fighting())
	_add("rack", ["E"], "Another weapon has opened up on the rack beside Tharser's rift", func() -> bool: return _at_center() and _progress.best_wave() >= 3,
		func() -> bool: return _progress.weapon != CenterDesk.FIRST and not _progress.weapon.is_empty())
	_add("swim", ["CTRL"], "Hold to dive.   SPACE brings you up, and at the surface you leap out of the water",
		func() -> bool: return _runner.mode == RunnerMotor.Mode.SWIM, func() -> bool: return _runner.mode == RunnerMotor.Mode.SWIM and _runner.traversal_fraction() > 0.9)
	_add("trial", ["R"], "Start the trial again.   X stops it. A good time earns a medal.", func() -> bool: return _trials.active != null)
	_add("suns", [], "Golden suns feed your mark. Run through one.", _sun_nearby, func() -> bool: return not _progress.collected.is_empty())
	_add("slide", ["SHIFT", "CTRL"], "Slide while you sprint", func() -> bool: return _known("sprint") and not _in_lessons(), _has.bind("slide"))
	_add("hop", ["SPACE"], "Jump again right when you land, to keep your speed",
		func() -> bool: return _known("slide") and _runner.ground_speed > _runner.tuning.run_speed, _has.bind("hop"))
	_add("crouch", ["C"], "Sneak below something low.   C again to stand up",
		func() -> bool: return _known("hop") and not _in_lessons(), func() -> bool: return _runner.stance.kind == RunnerStance.Kind.CROUCH)
	_add("report", ["E"], "Five lessons done. Tell Tharser about it, beside the blue rift", func() -> bool: return _progress.tutorial_done() and not _progress.magic.rift_open and not _progress.magic.awakened,
		func() -> bool: return _progress.chronicle.has("sent"))
	_add("violet", [], "A violet rift stands open beside Owen's stall. Step into it when you dare.",
		func() -> bool: return _progress.magic.rift_open and not _progress.magic.arrived and not _journey.at_school)
	_add("magic", ["1"], "Raise your hand for magic, or put it away", func() -> bool: return _progress.magic.explained, func() -> bool: return _magic.active)
	_add("fireball", ["LEFT MOUSE"], "Throw a Fireball at what you look at", func() -> bool: return _known("magic") and _magic.active, _has.bind("cast"))
	_add("back", ["E"], "Show Tharser what woke up in you", func() -> bool: return _progress.magic.explained and _journey.place == TutorialJourney.HOME,
		func() -> bool: return _progress.chronicle.has("pieces"))
	_add("blast", [], "Since Mastery 5 whoever stands close to where your Fireball lands feels half of it.",
		func() -> bool: return _known("fireball") and _progress.magic.owns("fireball") and _progress.magic.rules.find("fireball").wide_at(_progress.magic.level))
	_add("astral", ["2"], "Leave your body behind. You fly where you look, for a few seconds.",
		func() -> bool: return _progress.magic.owns(AstralForm.ID) and _trials.active == null, func() -> bool: return _runner.form != null)
	_add("anchor", [], "Follow the way to the last piece of land and light the ring there.   X takes you back to Tharser",
		func() -> bool: return _journey.place == Drift.ID)
	_add("mission", ["E"], "Ask Tharser for a mission. No two of them are the same",
		func() -> bool: return _progress.tutorial_done() and _progress.met_guide and _progress.can_fight() and _progress.chronicle.has("pieces") and _journey.place != Drift.ID,
		func() -> bool: return _journey.place == Drift.ID or _progress.missions_done > 0)
	_add("travel", [], "Tharser follows you to every island. His rift takes you wherever you have been.", func() -> bool: return _progress.visited.size() > 1 and _known("guide"))
	_add("guidebook", ["P"], "See your training, trials and the mark in the Field guide",
		func() -> bool: return not _progress.collected.is_empty() or _progress.attribute("mastery").level > 1, func() -> bool: return _hud.page in ["journal", "training"])

func _at_center() -> bool:
	return _journey.place == CenterLayout.ID and not _journey.travelling and _journey.center.war.stage in [CenterWar.Stage.IDLE, CenterWar.Stage.OVER]

func _add(id: String, keys: Array, words: String, useful: Callable, done := Callable()) -> void:
	var hint := Hint.new()
	hint.id = id
	hint.keys = keys
	hint.words = words
	hint.useful = useful
	hint.done = done
	_all.append(hint)

func _keys_of(id: String) -> Array:
	match id:
		"dash": return ["Q"]
		"wall_run": return ["SHIFT"]
	return ["SPACE"]

func _words_of(id: String) -> String:
	match id:
		"dash": return "Dash forward"
		"double_jump": return "Jump once more in the air"
		"wall_jump": return "Kick off from a wall in the air"
		"wall_run": return "Hold it and jump along a wall to run on it"
	return "Hold it while you fall, to float down"

func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(_runner) or _progress.frozen or not _settings.hints:
		if current != null:
			_put_away()
		return
	_measure(delta)
	if current != null:
		_follow(delta)
	elif _clock >= _quiet_until and _calm():
		_choose()

func _measure(delta: float) -> void:
	if _runner.carried:
		_last = _runner.global_position
		return
	_walked += minf(1.0, Vector2(_runner.global_position.x - _last.x, _runner.global_position.z - _last.z).length())
	_last = _runner.global_position
	_turned += absf(angle_difference(_yaw, _camera.yaw))
	_yaw = _camera.yaw
	_sprinted += delta if _runner.sprinting else 0.0
	if _runner.floating:
		_note("float")

func _follow(delta: float) -> void:
	if current.done.is_valid() and current.done.call():
		_finish()
		return
	if not _hud.page.is_empty():
		return
	_since += delta
	if not current.done.is_valid():
		if _since >= reading:
			_finish()
	elif _since >= patience or _hud.announcing():
		if not _hud.announcing():
			current.shown += 1
			current.ready_at = _clock + rest
			if current.shown >= tries:
				_progress.know(current.id)
		_put_away()

func _choose() -> void:
	for hint in _all:
		if _known(hint.id) or hint.ready_at > _clock or _at_home() and not hint.id in AT_HOME or _journey.place == NightLayout.ID:
			continue
		# Whoever already does it needs no words about it.
		if hint.done.is_valid() and hint.done.call():
			_progress.know(hint.id)
			continue
		if hint.useful.call():
			current = hint
			_since = 0.0
			_hud.hint.present(hint.keys, hint.words)
			return

func _finish() -> void:
	_progress.know(current.id)
	learned.emit(current.id)
	if current.done.is_valid():
		_hud.hint.complete()
		current = null
		_quiet_until = _clock + pause_between
	else:
		_put_away()

func _put_away() -> void:
	_hud.hint.dismiss()
	current = null
	_quiet_until = _clock + pause_between

func _calm() -> bool:
	return _hud.page.is_empty() and not _hud.announcing() and not _journey.travelling and (_trials.active == null or not _known("trial"))

func _at_home() -> bool:
	return _journey.place == HomeLayout.ID

func _known(id: String) -> bool:
	return _progress.hints.has(id)

func _note(id: String) -> void:
	_seen[id] = true

func _has(id: String) -> bool:
	return _seen.get(id, false)

func _own(skill: String) -> bool:
	return _progress.has_skill(skill)

## Dawn Isle has its own list of lessons on the screen.
func _in_lessons() -> bool:
	return _journey.at_school and not _progress.tutorial_done()

func _sun_nearby() -> bool:
	if not _known("sprint"):
		return false
	for token: Node3D in get_tree().get_nodes_in_group(&"suns"):
		if token.global_position.distance_to(_runner.global_position) < 26.0:
			return true
	return false
