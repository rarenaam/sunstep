class_name VillageLife
extends Node3D
## Everybody who walks around in Willow Run: who they are, where they go and
## what they call out when somebody runs by. The world of every player has its
## own village, so friends may meet the same person somewhere else.

const PERSON := preload("res://scenes/trail_npc.tscn")
const FOLK := [preload("res://resources/folk/nell.tres"), preload("res://resources/folk/tobias.tres"),
	preload("res://resources/folk/ada.tres"), preload("res://resources/folk/jory.tres"), preload("res://resources/folk/pim.tres")]
## Seconds before the same person calls out again.
const QUIET := Vector2(38.0, 70.0)
const NIGHT := 0.55
## The corner of Owen's counter.
const ON_THE_STALL := Vector3(1.287, 1.025, 5.626)
const PACES := {"Nell": 1.32, "Tobias": 0.82, "Ada": 1.12, "Jory": 3.15, "Pim": 3.05, "Finn": 1.3, "Owen": 1.05, "Marcus": 1.45}
## Where they go. The first one is home.
const DAYS := {
	"Nell": [{"spot": &"mill", "look": Vector2(3.2, -18.0), "rest": Vector2(14, 26)}, {"spot": &"bridge", "look": Vector2(14.0, -4.0), "rest": Vector2(6, 12)},
		{"spot": &"stall", "look": Vector2(0.4, 6.6), "rest": Vector2(9, 16)}, {"spot": &"store", "look": Vector2(-17.2, 20.0), "rest": Vector2(7, 12)},
		{"spot": &"mill_path", "look": Vector2(-8.0, -9.0), "rest": Vector2(4, 8)}],
	"Tobias": [{"spot": &"west", "look": Vector2(-12.2, 8.8), "rest": Vector2(9, 15)}, {"spot": &"garden", "look": Vector2(2.3, 11.6), "rest": Vector2(9, 15)},
		{"spot": &"finn_path", "look": Vector2(5.9, 1.1), "rest": Vector2(9, 15)}, {"spot": &"store_path", "look": Vector2(-11.6, 15.1), "rest": Vector2(9, 15)},
		{"spot": &"behind_bench", "look": Vector2(-5.4, 10.1), "rest": Vector2(12, 24)}],
	"Ada": [{"spot": &"cottage", "look": Vector2(8.2, 13.6), "rest": Vector2(12, 22), "tend": true}, {"spot": &"lodge", "look": Vector2(-18.0, 11.6), "rest": Vector2(10, 18), "tend": true},
		{"spot": &"south", "look": Vector2(-4.0, 20.6), "rest": Vector2(8, 16), "tend": true}, {"spot": &"plaza_east", "look": Vector2(-0.4, 13.6), "rest": Vector2(7, 12), "tend": true},
		{"spot": &"mill_path", "look": Vector2(2.0, -8.0), "rest": Vector2(8, 14), "tend": true}, {"spot": &"store_front", "look": Vector2(-15.0, 26.6), "rest": Vector2(8, 14)}],
	"Finn": [{"spot": &"finn", "look": Vector2(0.6, 3.0), "rest": Vector2(34, 55)}, {"spot": &"bridge", "look": Vector2(16.0, -3.4), "rest": Vector2(10, 18)},
		{"spot": &"plaza_west", "look": Vector2(-3.4, 11.0), "rest": Vector2(8, 14)}, {"spot": &"finn", "look": Vector2(0.6, 3.0), "rest": Vector2(34, 55)}],
	"Owen": [{"spot": &"owen", "look": Vector2(-3.0, 10.0), "rest": Vector2(45, 80)}, {"spot": &"stall", "look": Vector2(0.5, 4.9), "rest": Vector2(6, 11)},
		{"spot": &"owen", "look": Vector2(-1.0, 12.0), "rest": Vector2(45, 80)}, {"spot": &"plaza_east", "look": Vector2(-4.4, -30.0), "rest": Vector2(9, 16)}],
	"Marcus": [{"spot": &"marcus", "look": Vector2(-117.6, 60.0), "rest": Vector2(24, 40)}, {"spot": &"school_rail", "look": Vector2(-111.0, 47.0), "rest": Vector2(8, 14)},
		{"spot": &"school_path", "look": Vector2(-121.0, 47.0), "rest": Vector2(8, 14)}, {"spot": &"school_arrival", "look": Vector2(-116.6, 64.0), "rest": Vector2(6, 11)}]
}
const PLAYGROUND := [&"plaza_west", &"plaza_south", &"plaza_east", &"garden", &"south", &"east", &"behind_bench", &"store_side", &"fence_end", &"lawn"]
## Where everybody goes when it gets dark. Owen, Finn and Tobias stay up.
const BEDS := {"Nell": &"mill", "Ada": &"cottage", "Jory": &"lodge", "Pim": &"lodge"}
const CALLS := {
	"Nell": ["Careful, flour.", "Shoes off my awning!", "Wind from the west. Good wind.", "Bread at sundown."],
	"Tobias": ["Good evening. Or morning.", "That one flickers again.", "No hurry. I have four of them.", "Mind the step."],
	"Ada": ["Mind the daisies!", "On the path, please.", "Look, it came up overnight.", "They turn toward you. Every time."],
	"Jory": ["You are it!", "Race you!", "Too slow!", "Cannot catch me!"],
	"Pim": ["Wait for me!", "Blue neck! Blue neck!", "I am faster than Jory!", "Do that jump again!"],
	"Finn": ["Lost? Good.", "Try the other bank.", "You are not on my map."],
	"Owen": ["Apples. Fresh ones.", "Hm.", "You are standing in my light."],
	"Marcus": ["Soft knees!", "Eyes on the landing!", "Again. A little faster."]
}

const JUMPS := ["Whoa!", "Hey!", "Easy!", "Watch it!", "Runners..."]

var folk: Array[TrailNPC] = []
var lantern: Node3D
var _runner: Node3D
var _hud: GameHUD
var _mood: SkyMood
var _everybody: Array[TrailNPC] = []
var _next_call := {}
var _next_jump := {}
var _luck := RandomNumberGenerator.new()
var _guest: TrailNPC
var _dark := false
## Whoever the story needs somewhere else, with the walks they come back to.
var _sent := {}
## Everybody stands around Owen now, also at night.
var _gathered := false
# The children play tag. One runs, the other one comes after.
var _hare: TrailNPC
var _hound: TrailNPC
var _head_start := 0.0
var _breath := 4.0

func setup(valley: WillowRun, runner: Node3D, hud: GameHUD) -> void:
	_runner = runner
	_hud = hud
	_mood = valley.mood
	_luck.randomize()
	for profile: NpcProfile in FOLK:
		var person := PERSON.instantiate() as TrailNPC
		person.name = profile.speaker
		person.profile = profile
		add_child(person)
		folk.append(person)
	_everybody.append_array(folk)
	_everybody.append_array(valley.residents)
	for person in _everybody:
		person.watcher = runner
		var who := person.profile.speaker
		var stroll := Stroll.new()
		stroll.pace = PACES[who]
		stroll.ground = ExpansionLayout.ground
		var day: Array = DAYS.get(who, [])
		if day.is_empty():
			day = [{"spot": PLAYGROUND[_luck.randi() % PLAYGROUND.size()], "rest": Vector2(3, 6)}]
			stroll.wanders = false
		else:
			stroll.home = day[0].spot
		stroll.setup(person, day, _luck.randi())
		if who in ["Finn", "Owen", "Marcus"]:
			# People expect them at their place, and look for them.
			stroll.stand_at(day[0])
			stroll.modesty = 0.5
		person.stroll = stroll
		stroll.others = _everybody
		stroll.has_room = person.has_room
		stroll.dodged.connect(_jump.bind(person))
		stroll.noticed.connect(_call_out.bind(person))
		_next_call[who] = _luck.randf_range(0.0, 12.0)
	_hare = person_named("Jory")
	_hound = person_named("Pim")
	_hound.stroll.stand_at({"spot": _hare.stroll.here, "rest": Vector2(3, 6)})
	_hound.position = ExpansionLayout.ground(VillagePaths.SPOTS[_hare.stroll.here] + Vector2(1.1, 0.7))
	_spread_out()
	_give_things()

## Two people can have the same favorite place. The day begins somewhere else
## for one of them.
func _spread_out() -> void:
	for person in _everybody:
		for place: Dictionary in person.stroll.places:
			if not person.stroll.is_taken(Vector2(person.position.x, person.position.z)):
				break
			person.stroll.stand_at(place)

func person_named(who: String) -> TrailNPC:
	for person in _everybody:
		if person.profile.speaker == who:
			return person
	return null

func _give_things() -> void:
	var tobias := person_named("Tobias")
	var pole := HeldThings.pole(self)
	HeldThings.give(tobias.model, HeldThings.RIGHT_HAND, pole)
	pole.rotation = Vector3(-1.32, 0.0, 0.0)
	pole.position = Vector3(0.0, 0.0, 0.0)
	tobias.model.carries_right = true
	var ada := person_named("Ada")
	var basket := HeldThings.basket(self)
	HeldThings.give(ada.model, HeldThings.LEFT_HAND, basket)
	basket.rotation = Vector3(-1.32, 0.0, 0.0)
	ada.model.carries_left = true
	# It has always stood there, and nobody ever sees Owen fill it.
	lantern = HeldThings.lantern(self, ON_THE_STALL, 1.05)

## Stops for a conversation and looks at whoever speaks, also while the world
## stands still.
func attend(target: InteractionTarget) -> void:
	release()
	for person in _everybody:
		if person.target == target:
			_guest = person
			_hold(person, true)
			person.process_mode = Node.PROCESS_MODE_ALWAYS

func release() -> void:
	if _guest != null:
		_hold(_guest, false)
		_guest.process_mode = Node.PROCESS_MODE_INHERIT
	_guest = null

func _hold(person: TrailNPC, on: bool) -> void:
	if person.stroll != null:
		person.stroll.held = on

# --- When the story needs them ---

## Puts somebody down where no path leads. They stay there until call_home().
func send(who: String, at: Vector2, look: Vector2) -> void:
	var person := person_named(who)
	if not _sent.has(who):
		_sent[who] = person.stroll
		person.stroll = null
		person.target.passing = 0.0
	person.position = ExpansionLayout.ground(at)
	person.set_rest(atan2(at.x - look.x, at.y - look.y))
	person.reset_physics_interpolation()

func call_home(who: String) -> void:
	if not _sent.has(who):
		return
	var person := person_named(who)
	person.stroll = _sent[who]
	_sent.erase(who)
	person.stroll.stand_at(person.stroll.places[0])
	person.reset_physics_interpolation()

func is_sent(who: String) -> bool:
	return _sent.has(who)

## Everybody walks to their own spot and looks at one point. `at_once` skips
## the walk, for when nobody is looking.
func gather(spots: Dictionary, look: Vector2, at_once := false) -> void:
	_gathered = true
	for who: String in spots:
		var person := person_named(who)
		if person.stroll.arrived.is_connected(_go_inside):
			person.stroll.arrived.disconnect(_go_inside)
		person.fade(true, 0.0 if at_once else 0.6)
		person.target.enabled = true
		person.stroll.wanders = false
		var place := {"spot": spots[who], "look": look, "rest": Vector2(5, 9)}
		if at_once:
			person.stroll.stand_at(place)
			person.reset_physics_interpolation()
		elif person.stroll.goal() != spots[who]:
			person.stroll.walk_to(spots[who], place)

## And they go back to whatever they were doing.
func disperse() -> void:
	if not _gathered:
		return
	_gathered = false
	for person in _everybody:
		if person.stroll != null:
			person.stroll.wanders = DAYS.has(person.profile.speaker)
	_dark = false
	_breath = 4.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _guest != null and _hud.page.is_empty():
		release()
	for who: String in _next_call:
		_next_call[who] = maxf(0.0, _next_call[who] - delta)
	if _gathered:
		return
	_follow_the_sun()
	if not _dark:
		_play(delta)

# --- Night ---

func _follow_the_sun() -> void:
	# A night that the player keeps would leave them in bed for good.
	var dark := _mood.moves and _mood.night_share() > (NIGHT - 0.1 if _dark else NIGHT)
	if dark == _dark:
		return
	_dark = dark
	for who: String in BEDS:
		var person := person_named(who)
		if dark:
			person.stroll.wanders = false
			if not person.stroll.arrived.is_connected(_go_inside):
				person.stroll.arrived.connect(_go_inside.bind(person), CONNECT_ONE_SHOT)
			if not person.stroll.walk_to(BEDS[who], {"rest": Vector2(5, 9)}):
				_go_inside(&"", person)
		else:
			if person.stroll.arrived.is_connected(_go_inside):
				person.stroll.arrived.disconnect(_go_inside)
			person.fade(true, 0.6)
			person.target.enabled = true
			person.stroll.wanders = DAYS.has(who)
	_breath = 6.0

func _go_inside(_spot: StringName, person: TrailNPC) -> void:
	if _dark:
		person.fade(false, 0.7)
		person.target.enabled = false

func is_dark() -> bool:
	return _dark

# --- The children ---

func _play(delta: float) -> void:
	if _hare.stroll.held or _hound.stroll.held:
		return
	if _head_start > 0.0:
		_head_start -= delta
		if _head_start <= 0.0:
			_hound.stroll.walk_to(_hare.stroll.goal())
		return
	if _hare.stroll.doing != Stroll.Doing.RESTING or _hound.stroll.doing != Stroll.Doing.RESTING:
		return
	_breath -= delta
	if _breath > 0.0:
		return
	# Caught. Now it is the other one's turn.
	var before := _hare
	_hare = _hound
	_hound = before
	_breath = _luck.randf_range(3.5, 8.0)
	var next: StringName = PLAYGROUND[_luck.randi() % PLAYGROUND.size()]
	if next != _hare.stroll.here and _hare.stroll.walk_to(next):
		_head_start = 0.9

# --- Calling out ---

## Somebody had to jump aside, and has an opinion about it.
func _jump(person: TrailNPC) -> void:
	var who := person.profile.speaker
	if _hud.page.is_empty() and _next_jump.get(who, 0.0) < Time.get_ticks_msec():
		_next_jump[who] = Time.get_ticks_msec() + 9000.0
		person.call_out(JUMPS[_luck.randi() % JUMPS.size()], 1.4)

func _call_out(person: TrailNPC) -> void:
	var who := person.profile.speaker
	if _next_call[who] > 0.0 or _gathered or not _hud.page.is_empty() or _hud.announcing() or _dark and BEDS.has(who):
		return
	_next_call[who] = _luck.randf_range(QUIET.x, QUIET.y)
	var calls: Array = CALLS[who]
	person.call_out(calls[_luck.randi() % calls.size()])
