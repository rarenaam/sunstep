class_name TutorialJourney
extends Node3D
## Tharser, his rift and the lessons on Dawn Isle. One guide travels along with
## the runner, so he is always waiting on the island where you are.

## Setting out through the rift, and stepping out of it on another island.
signal departing
signal moved(place: String)
## The runner is on another island, on foot or through a rift.
signal entered(place: String)
signal lesson_learned(id: String, count: int)
signal finished

const GUIDE := preload("res://scenes/warden.tscn")
const LESSONS := {
	"steps": ["Cross the six stone steps", "SPACE  Jump"],
	"vault": ["Vault a low rail", "Run straight at it"],
	"slide": ["Slide under the low gate", "SHIFT + CTRL"],
	"crouch": ["Sneak below the crouch gate", "C  Crouch"],
	"gap": ["Leap the boardwalk gap", "SHIFT + SPACE"]
}
const REWARD := 30
const HELD := "You held it. A whole island breathes because of you.\n\nI watched them come. They had a hundred islands to choose from, and they waited until the day your mark woke up."
const SEVEN_LINES := "I burned the list. Then I wrote it again from memory, with seven lines. The last one is empty.\n\nOne day somebody will tell us what belongs there."
const STEPS := [Vector2(-10.20, -4.7), Vector2(-10.34, -8.1), Vector2(-10.07, -11.9),
	Vector2(-10.58, -16.0), Vector2(-10.21, -20.3), Vector2(-10.38, -24.2)]

const HOME := IslandAtlas.HOME
const SCHOOL := IslandAtlas.SCHOOL
const WELL := IslandAtlas.WELL
## Tharser never comes or goes in sight, unless it takes longer than this.
const PATIENCE := 7.0
## Beyond this distance nobody notices him anymore.
const SIGHT := 75.0
## How somebody asks for the rift, in English and in Dutch.
const ASKING: Array[String] = ["take me", "bring me", "send me", "i want to go", "i want to travel", "can we go", "can i go", "let us go", "lets go", "travel to", "go to", "open a rift", "open the rift", "open your rift",
	"breng me", "breng mij", "stuur me", "ik wil naar", "ik wil graag naar", "kunnen we naar", "kan ik naar", "mag ik naar", "gaan we naar", "reizen naar", "open een rift", "open de rift", "rift openen", "neem me mee"]
## And without a place to go to.
const OPENING: Array[String] = ["travel", "i want to travel", "can we travel", "can i travel", "open a rift", "open the rift", "open your rift", "take me somewhere", "take me somewhere else", "reizen", "ik wil reizen", "wil reizen", "open een rift", "open de rift", "rift openen", "breng me ergens"]
## These ask how, and not for it.
const QUESTIONS: Array[String] = ["how", "why", "who", "what", "hoe", "waarom", "wie", "wat", "when", "wanneer"]
const CALLED := {
	"anchor": ["nameless isle", "the ring", "the anchor"], "forest": ["juniper walk", "the forest", "het bos"], "ridge": ["sun ridge"], "gale": ["gale meadow", "the wind island"],
	SCHOOL: ["dawn isle", "the school", "trail school", "de school", "the training island"], WELL: ["wellspring", "the well", "de bron"],
	BeyondLayout.ID: ["the beyond", "beyond", "the wizard", "de tovenaar"], CenterLayout.ID: ["the center", "center", "the centre", "centre", "the crystal", "het kristal", "the arena", "de arena", "het midden", "the waves", "de waves"],
	HOME: ["willow run", "the village", "het dorp", "take me home", "bring me home", "breng me naar huis", "breng me terug", "take me back"]
}

var place: String:
	get: return tracker.current
	set(value): tracker.set_island(value)
var at_school: bool:
	get: return place == SCHOOL
## True during any crossing, a fall included.
var travelling: bool:
	get: return passage.busy
## Set by the game: what Tharser has beyond these islands.
var missions: MissionRun
var desk: MissionDesk
var center: CenterDesk
var memory: NightRun
var tracker := IslandTracker.new()
var passage := RiftPassage.new()
var guide: TrailNPC
## Where Tharser holds his rift open now.
var post: IslandAtlas.Spot
var _rift := SkyRift.new()
var _player: SunskipRunner
var _camera: FollowCamera
var _progress: ParkourProgress
var _hud: GameHUD
var _defense: IslandDefense
var _bound_for: IslandAtlas.Spot
var _moving_on: Tween
var _wait := 0.0
var _waited := 0.0
var _steps := {}
var _gap_side := 0
var _heard_of_well := false

func setup(player: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, hud: GameHUD, defense: IslandDefense) -> void:
	_player = player
	_defense = defense
	_camera = camera
	_progress = progress
	_hud = hud
	guide = GUIDE.instantiate() as TrailNPC
	guide.watcher = player
	add_child(guide)
	_rift.name = "Rift"
	add_child(_rift)
	tracker.name = "IslandTracker"
	add_child(tracker)
	tracker.setup(player)
	tracker.changed.connect(_on_island)
	passage.name = "RiftPassage"
	add_child(passage)
	passage.setup(player, camera, hud.rift_veil)
	player.fell.connect(_catch)
	passage.started.connect(hud.set_crossing.bind(true))
	passage.finished.connect(hud.set_crossing.bind(false))
	passage.caught.connect(player.recovered.emit)
	_player.parkour_action.connect(func(id: String) -> void:
		if id == "vault":
			_learn("vault"))
	_settle(IslandAtlas.spot(HOME))

func talk() -> void:
	_hud.play_voice(GameHUD.GREET)
	if at_school:
		_talk_school()
	elif place == WELL:
		_talk_well()
	elif place == CenterLayout.ID:
		center.talk()
	elif post.island != HOME:
		_talk_outside()
	elif _defense.fighting():
		_say("Wellspring is under attack, and somebody is already out there. Go. They can use every pair of hands.",
			[["Take me to Wellspring", travel.bind(WELL)], ["Not yet", _hud.close_dialogue]])
	elif _knows_pieces_now():
		_tell_pieces()
	elif _progress.phase >= 2 and _progress.defended == 0 and not _heard_of_well and _well_open():
		_heard_of_well = true
		_say("I felt your mark wake up. I was not the only one.\n\nFollow the loop trail to the bench at the far end of the East Meadow. That grey island in the distance was green this morning. It is called Wellspring, and the Hollow have found it.",
			_with_well([["What do they want?", _tell_hunger], ["Not yet", _hud.close_dialogue]]))
	elif _progress.story.has("anchor") and not _progress.story.has("tharser_gate"):
		_say("You are quiet. Something is on your mind.",
			[["I found an anchor without a rift", _tell_gate], ["Return to Dawn Isle", travel], ["It is nothing", _hud.close_dialogue]])
	elif _knows_why_now():
		_say(HELD, [["They came for me?", _tell_hunt], ["Return to Dawn Isle", travel], ["Let me catch my breath", _hud.close_dialogue]])
	elif _progress.tutorial_done():
		if _unsent():
			_ask_for_more()
			return
		if _needs_magic() and not _progress.can_fight():
			_talk_waiting()
			return
		var news := VillageNews.pick("Tharser", _progress.chronicle)
		_progress.chronicle.hear("Tharser")
		var honest := _progress.chronicle.has("vi_tharser")
		if news.is_empty():
			news = SEVEN_LINES if honest else praise(_progress.phase)
		_say(news, _with_well([["Return to Dawn Isle", travel.bind(SCHOOL)], ["Somewhere else", _ask_where]]
			+ ([["What do you know about The Forsaken?", _tell_forsaken], ["Are you still one of them?", _tell_order]] if honest else [["What is this mark?", _tell_mark], ["What are we fighting for?", _tell_upper]])
			+ [["Stay here", _hud.close_dialogue]]))
	elif _progress.chronicle.has("chosen") and _progress.lessons.is_empty() and not _progress.met_guide:
		_progress.meet_guide()
		_say("There you are. Breathe. The first crossing is always the worst one.\n\nThis is Willow Run. It was one world once. Now it is islands, and something out there is still hungry.",
			[["What do you want me to do?", _tell_plan], ["What happened to it?", _tell_hollow], ["Not now", _hud.close_dialogue]])
	elif _progress.lessons.is_empty() and not _progress.met_guide:
		_progress.meet_guide()
		_say("Easy. Look at my neck. You know that blue mark, because you were born with the same one. That makes us the same kind.\n\nI am Tharser.",
			[["Why am I here?", _tell_upper], ["Step through the rift", travel], ["Not now", _hud.close_dialogue]])
	else:
		_say("Dawn Isle lies beyond this rift. Learn how to move there first. The monsters will not wait while you find your feet.",
			[["Step through the rift", travel], ["Why am I here?", _tell_upper], ["What is this mark?", _tell_mark], ["Not now", _hud.close_dialogue]])

func _tell_plan() -> void:
	_say("Dawn Isle first. Five lessons, so that your feet know what to do before your head does.\n\nThen come back to me. There is one thing I cannot teach you, and I will tell you who can.",
		[["Step through the rift", travel], ["Who?", _tell_first_things_first], ["Not now", _hud.close_dialogue]])

func _tell_first_things_first() -> void:
	_say("First the feet.", [["Step through the rift", travel], ["Not now", _hud.close_dialogue]])

## You held Wellspring, and he has not told you yet why it had to be held.
func _knows_why_now() -> bool:
	return _progress.defended > 0 and not _progress.story.has("hollow_hunt") and not _progress.frozen

## What the story asks him next, wherever he waits.
func _with_story(choices: Array) -> Array:
	if _knows_pieces_now():
		choices.push_front(["Look what woke up in me", _tell_pieces])
	elif _progress.story.has("anchor") and not _progress.story.has("tharser_gate"):
		choices.push_front(["I found an anchor without a rift", _tell_gate])
	elif _knows_why_now():
		choices.push_front(["Why did they come here?", _tell_hunt])
	return choices

# --- Why there is a wizard, and why there are missions ---

## Five lessons done, and still nothing that stops the Hollow.
func _needs_magic() -> bool:
	return _progress.tutorial_done() and not _progress.magic.awakened and not _progress.frozen

## And nobody has told the runner where to find it.
func _unsent() -> bool:
	return _needs_magic() and not _progress.chronicle.has("sent") and not _progress.magic.rift_open

func _way_back() -> Array:
	return ["Return to Willow Run", travel] if at_school else ["Return to Dawn Isle", travel.bind(SCHOOL)]

func _ask_for_more() -> void:
	_say("Five lessons, and your feet know the way. I am proud of you. Now the part that I do not like to say.\n\nMoving is not enough. The Hollow do not get tired. You can outrun them, but without magic you cannot end them.",
		[["Then teach me magic", _send]] + ([_way_back()] if at_school else []) + [["Not now", _hud.close_dialogue]])

func _send() -> void:
	_progress.chronicle.tell("sent")
	_say("I cannot. Nobody in the UPPER can. There is an old man, in a place that they call The Beyond. He was there before us, and he does not belong to anybody.\n\nWhen he wants to see somebody, a violet rift opens. I asked him. Look beside Owen's stall.",
		[["Why do you not go yourself?", _tell_question], ["I will find him", _hud.close_dialogue]] + ([_way_back()] if at_school else []))

func _tell_question() -> void:
	_say("I did, once. He asked me one question, and I answered it wrong. That rift has not opened for me since.\n\nDo not ask me what the question was.",
		[["What should I say to him?", _tell_truth], ["I will find him", _hud.close_dialogue]])

func _tell_truth() -> void:
	_say("The truth. That is what I forgot to do.", [["I will find him", _hud.close_dialogue]] + ([_way_back()] if at_school else []))

## He sent you to the old man, and you are still here.
func _talk_waiting() -> void:
	var words := "The violet rift beside Owen is open. I can hear the rain in it from here.\n\nHe does not wait for anybody. But I think that he is waiting for you."
	if not _progress.magic.rift_open:
		words = "Look beside Owen's stall. When the old man wants to see you, a violet rift opens there. It never takes him long."
	var choices := [["Why do I need him?", _ask_for_more], ["Return to Dawn Isle", travel.bind(SCHOOL)], ["Somewhere else", _ask_where], ["What is this mark?", _tell_mark], ["Stay here", _hud.close_dialogue]]
	if _progress.phase >= 2:
		choices.insert(1, ["What happened in the east?", _tell_east])
	_say(words, _with_mission(choices))

func _tell_east() -> void:
	_say("Wellspring. It was green this morning. The Hollow have found it, and they will sit there and drink until it falls apart.\n\nI could bring you there now, and you would stand there with empty hands. Get your magic first. Then we take it back.",
		[["I will hurry", _hud.close_dialogue]])

func _knows_pieces_now() -> bool:
	return _progress.tutorial_done() and _progress.magic.awakened and not _progress.frozen and not _progress.chronicle.has("pieces")

func _tell_pieces() -> void:
	var words := "Show me your hands. He did it. He really did it.\n\nThen you are ready for the thing I came here for."
	if _progress.missions_done > 0:
		words = "All those anchors that you lit. I never told you what they were for.\n\nYou should know. You of all people."
	_say(words, [["Tell me", _tell_broken_world], ["Not now", _hud.close_dialogue]])

func _tell_broken_world() -> void:
	_progress.chronicle.tell("pieces")
	_progress.know("drift_told")
	_say("This was one world. When it broke, the pieces did not vanish. They drift, further out than any map goes, and the Hollow go after them one by one.\n\nEvery piece has an anchor. Light it, and that piece finds its way home. You will see it in the sky above Willow Run.",
		_with_mission([["Who broke it?", _tell_who], ["What will I find out there?", desk.tell_drift], ["Not now", _hud.close_dialogue]]))

func _tell_who() -> void:
	_say("The Hollow. That is what they wrote down, and it is what I was told.\n\nOwen was here when it happened. Whenever I ask him about it, he starts to fold his awning.",
		_with_mission([["I will ask him", _hud.close_dialogue]]))

func _well_open() -> bool:
	return _progress.phase >= 2 and (_progress.can_fight() or _progress.visited.has(WELL))

## Whoever has an awakened mark, and magic to go with it, can follow him to Wellspring.
func _with_well(choices: Array) -> Array:
	_with_mission(choices)
	if _well_open():
		choices.push_front(["Take me to Wellspring", travel.bind(WELL)])
	return choices

func _with_mission(choices: Array, place_in_list := 0) -> Array:
	if desk != null and desk.is_open():
		choices.insert(place_in_list, ["Do you have a mission for me?", desk.ask])
	if center != null and center.is_open():
		choices.insert(mini(place_in_list + 1, choices.size()), ["Take me to The Center", center.ask])
	return choices

## Every other island he can open his rift to right now.
func destinations() -> Array[String]:
	var found: Array[String] = []
	for id: String in IslandAtlas.ISLANDS:
		if id == place or (id == WELL and not _well_open()) or IslandAtlas.has_own_door(id):
			continue
		if id == CenterLayout.ID:
			if center != null and center.is_open():
				found.append(id)
			continue
		if id in [HOME, SCHOOL, WELL] or (_progress.visited.has(id) and _can_reach(id)):
			found.append(id)
	return found

## Somebody asks him in their own words to open the rift. Says whether it was
## that: otherwise it is a question like any other.
func asked_to_travel(words: String) -> bool:
	if not (_progress.tutorial_done() or _progress.frozen or place == CenterLayout.ID):
		return false
	var line := " " + " ".join(TopicEar.words(words)) + " "
	var asks := ASKING.any(func(some: String) -> bool: return line.contains(" " + some + " "))
	var bare := OPENING.any(func(some: String) -> bool: return line.contains(" " + some + " ") or line.strip_edges() == some)
	if not asks and not bare or QUESTIONS.any(func(some: String) -> bool: return line.begins_with(" " + some + " ")):
		return false
	if center != null and center.war.fighting():
		center.talk()
		return true
	for id: String in CALLED:
		if not CALLED[id].any(func(some: String) -> bool: return line.contains(" " + some + " ")):
			continue
		if id in destinations():
			if id == CenterLayout.ID:
				center.ask()
			else:
				_say("%s. Say when." % IslandAtlas.title(id), [["Open the rift", travel.bind(id)], ["Somewhere else", _ask_where], ["Not now", _hud.close_dialogue]])
		elif id == place:
			_say("You are standing on it. Where else?", [["Somewhere else", _ask_where], ["Stay here", _hud.close_dialogue]])
		elif IslandAtlas.has_own_door(id):
			_say("That one is not mine to open. The violet rift beside Owen's stall goes there, when the old man wants it to.", [["Somewhere else", _ask_where], ["Stay here", _hud.close_dialogue]])
		else:
			_say("Not yet. I can only open it where one of us has stood before, and that place is not ready for you, or you are not ready for it.", [["Somewhere else", _ask_where], ["Stay here", _hud.close_dialogue]])
		return true
	if bare:
		_ask_where()
	return bare

func _can_reach(id: String) -> bool:
	var secret := str(IslandAtlas.ISLANDS[id].get("secret", ""))
	return secret.is_empty() or _progress.story.has(secret)

func _ask_where() -> void:
	var choices := []
	for id in destinations():
		choices.append([IslandAtlas.title(id), center.ask if id == CenterLayout.ID else travel.bind(id)])
	choices.append(["Stay here", _hud.close_dialogue])
	_say("The rift goes wherever I have stood before. Where to?", choices)

## Out on the smaller islands he has less to say.
func _talk_outside() -> void:
	var words := "You found your way up here without me. Good. An island you reached on your own feet is worth two that I open for you."
	match place:
		"gale":
			words = "Walls to run along, ledges to climb, and a gap that nobody crosses with a single jump. The wind does the teaching here.\n\nWhen you fall, fall forward. I will hold the rift."
		"ridge":
			words = "From here you can see how the pieces once fitted together. I try not to look for too long."
		"anchor":
			words = "So this is the gate they forgot to tell me about.\n\nI do not like standing here with an open rift. Say where you want to go, and we go."
	if _defense.fighting():
		words = "Wellspring is under attack, and somebody is already out there. They can use every pair of hands."
	var choices := [["Open the rift", _ask_where], ["Stay here", _hud.close_dialogue]]
	if _defense.fighting():
		choices.push_front(["Take me to Wellspring", travel.bind(WELL)])
	else:
		_with_story(_with_mission(choices))
	_say(words, choices)

func _tell_hunger() -> void:
	_say("The same as always. That island lives off one well of Essence. They sit around it and drink until there is nothing left, and then the island falls apart.\n\nYour mark can wake that well. Mine is known to them.",
		_with_well([["I need a moment", _hud.close_dialogue]]))

# --- Wellspring ---

func _talk_well() -> void:
	if _defense.fighting():
		_say("Do not look at me, look at the well! Break the crystals on the old stones, or they keep coming. I am holding the rift.",
			[["On my way", _hud.close_dialogue], ["Take me back to Willow Run", travel.bind(HOME)]])
	elif not _defense.healed:
		_say("They have almost drunk it dry. Touch the well in the middle, and your mark will wake it. Then they will come for it, all of them at once.\n\nI have to hold this rift open. If it closes, nobody gets home.",
			[["How do I fight them?", _tell_fight], ["I am ready", _hud.close_dialogue], ["Take me back to Willow Run", travel.bind(HOME)]])
	elif _knows_why_now():
		_say(HELD, [["They came for me?", _tell_hunt], ["Take me back to Willow Run", travel.bind(HOME)], ["Let me catch my breath", _hud.close_dialogue]])
	else:
		_say("Quiet. I had almost forgotten what that sounds like.\n\nThey will be back one day. The well knows your mark now. Touch it, if you want to meet them on your own terms.",
			_with_story(_with_mission([["I will stay a while", _hud.close_dialogue], ["How do I fight them?", _tell_fight], ["Take me back to Willow Run", travel.bind(HOME)]])))

func _tell_fight() -> void:
	_say("You do not need a weapon. Your mark burns them. Come down on top of them, dash through them, slide into the ones on the ground. Just do not let them touch you first.\n\nThey come through dark crystals on the old stones. Climb up there and break them with your bare hands.",
		[["I am ready", _hud.close_dialogue], ["Take me back to Willow Run", travel.bind(HOME)]])

func _tell_hunt() -> void:
	if _progress.remember("hollow_hunt"):
		_hud.on_echo("hollow_hunt")
	_say("They go where one of us is born. I was a child when the first of them came to my world, and nobody knew what the light in my neck meant.\n\nI was not strong enough then. You were, today.",
		[["Then what about my home?", _tell_earth], ["I am sorry", _hud.close_dialogue]])

func _tell_earth() -> void:
	_say("Time stands still there, for as long as you are here with me. They cannot reach a moment that does not pass.\n\nBut you will want to go home one day. Be ready before you do.",
		[["I will be", _hud.close_dialogue]])

## He starts as a trainer and speaks to you more and more as his equal.
static func praise(phase: int) -> String:
	match phase:
		1:
			return "You move like one of us now. Your mark is still asleep, though. Look for the golden suns: each one feeds it, and three are enough to wake it."
		2:
			return "Your mark has woken. I felt it before I saw you.\n\nThe rift to Dawn Isle stays open, should you want to sharpen your steps."
		3:
			return "Look at you. The air makes room when you move. We call that an initiate.\n\nI came here to train a recruit. It is good to have company."
	return "Guardian. That is what they call you now, and I did not even have to ask them.\n\nI have trained many. I have stood next to very few."

func _tell_upper() -> void:
	_say("Before you were born, the UPPER chose you. They made us soldiers, to guard living worlds against the monsters that hunt them.\n\nTime stands still at home. Help us, and you return to the moment you left, far stronger and without a second lost.",
		[["Step through the rift", travel], ["What kind of monsters?", _tell_hollow], ["I need a moment", _hud.close_dialogue]])

func _tell_hollow() -> void:
	_say("We call them the Hollow. Where they come from there is no Essence at all, so they drink it from living worlds, until those worlds fall apart.\n\n" +
		("They have not been seen here since this one broke. That does not mean they forgot it." if _progress.phase < 2 else "Now they are back. Sit on the bench at the far end of the East Meadow and look east."),
		[["Step through the rift", travel], ["I will be ready", _hud.close_dialogue]])

func _tell_mark() -> void:
	_say("It ties you to the Astral Realm. A newborn can bear only a little of that, so it began as a dot. The more your body can take, the more the mark lets through.\n\nThat is what you feel when you dash. And that is why it lights up.",
		[["How strong can it get?", _tell_limit], ["Step through the rift", travel], ["I see", _hud.close_dialogue]])

func _tell_limit() -> void:
	_say("Some of us became gods.\n\nThey offered me a seat as well. I stayed a soldier. My work is not done.",
		[["Then we finish it together", _hud.close_dialogue]])

func _tell_gate() -> void:
	if _progress.remember("tharser_gate"):
		_hud.on_echo("tharser_gate")
	_say("An anchor? Here?\n\nThey gave me a list of every gate the UPPER opened on these islands. There is nothing in the north on it.",
		[["Our mark is on the stone, broken", _tell_broken], ["Who would leave it out?", _tell_doubt], ["Never mind", _hud.close_dialogue]])

func _tell_broken() -> void:
	_say("Broken?\n\nA mark does not break by accident. Keep this between the two of us until I know more.",
		[["Who would leave it off your list?", _tell_doubt], ["I will", _hud.close_dialogue]])

func _tell_doubt() -> void:
	_say("I do not know. And I do not like that I do not know.\n\nKeep running. I will ask my questions in places where you cannot go yet.",
		[["Be careful", _hud.close_dialogue]])

# --- After the evening at the gate ---

func _tell_forsaken() -> void:
	_say("What they tell every recruit. That there was a god who wanted to understand the Null, and that looking at it was not enough. That it cost them half of their mark.\n\nIn the story they are a warning. In the gate they were a person. I think about that difference a lot.",
		[["So do I", _hud.close_dialogue]])

func _tell_order() -> void:
	_say("I am still a soldier. I still stand between the Hollow and whoever they want to drink.\n\nBut now I ask who gave the order, and why. You taught me that, recruit. Friend. I am not sure which word to use these days.",
		[["Friend is fine", _hud.close_dialogue]])

## Marks answer each other. From 0 far away to 1 beside him.
func resonance() -> float:
	return 1.0 - smoothstep(1.8, 6.5, _player.global_position.distance_to(guide.global_position))

func _talk_school() -> void:
	var count := _progress.lessons.size()
	if _unsent():
		_ask_for_more()
	elif _progress.tutorial_done():
		_say("Five lessons, and you carried every one of them. The mark chose well.\n\nWillow Run is waiting. The islands beyond it will ask more of you.",
			_with_story(_with_mission([["Return to Willow Run", travel], ["Train a little longer", _hud.close_dialogue]], 1)))
	elif count == 0:
		_say("This is Trail School. Five lessons: steps, rails, the low gate, the crouch gate and the gap in the boardwalk.\n\nMarcus knows every trick here. Fall off, and I will bring you back.",
			[["Start training", _hud.close_dialogue], ["Return to Willow Run", travel]])
	else:
		var next := next_lesson()
		_say("%d of %d lessons done. Your next one: %s." % [count, LESSONS.size(), str(LESSONS[next][0]).to_lower()],
			[["Keep training", _hud.close_dialogue], ["Return to Willow Run", travel]])

func _say(text: String, choices: Array) -> void:
	if _hud.page == "dialogue":
		_hud.play_voice(GameHUD.REPLY)
	_hud.show_dialogue(guide.target, text, choices)

func next_lesson() -> String:
	for id: String in LESSONS:
		if not _progress.lessons.has(id):
			return id
	return ""

## Through the rift. Without a destination it goes to Dawn Isle and back.
func travel(to := "") -> void:
	if travelling:
		return
	if not IslandAtlas.has(to):
		to = SCHOOL if place == HOME else HOME
	_bound_for = IslandAtlas.spot(to)
	departing.emit()
	_finish_moving()
	_rift.surge()
	if passage.travel(_rift.global_position, _bound_for, RiftPassage.LIGHT, _arrive):
		_hud.release_pointer()

## Through a rift that is not his, over the same crossing.
func pass_through(rift: Vector3, spot: IslandAtlas.Spot, tint: Color, slowness := 1.0, halfway := Callable()) -> bool:
	if travelling:
		return false
	departing.emit()
	_hud.release_pointer()
	return passage.travel(rift, spot, tint, func() -> void:
		if halfway.is_valid():
			halfway.call()
		_steps.clear()
		_gap_side = 0
		tracker.set_island(spot.island)
		moved.emit(spot.island), slowness)

func rift_place() -> Vector3:
	return _rift.global_position

## From wherever this is to the place where Tharser is waiting.
func come_back() -> void:
	if travelling:
		return
	_bound_for = post
	departing.emit()
	_finish_moving()
	if passage.travel(_player.global_position + Vector3.DOWN * 20.0, post, RiftPassage.LIGHT, _arrive):
		_hud.release_pointer()

func _arrive() -> void:
	_steps.clear()
	_gap_side = 0
	_settle(_bound_for)
	_rift.surge()
	tracker.set_island(_bound_for.island)
	moved.emit(_bound_for.island)

func _on_island(id: String) -> void:
	_player.spawn = IslandAtlas.nearest(id, _player.global_position).arrival_point()
	_progress.visit(id)
	_waited = 0.0
	entered.emit(id)

## Tharser pulls everybody back to the rift when the well has run dry.
func regroup() -> void:
	if place != WELL or travelling:
		return
	_rift.surge()
	# Too far away to walk, so a rift opens right below everybody.
	passage.travel(_player.global_position + Vector3.DOWN * 20.0, IslandAtlas.spot(WELL), RiftPassage.NULL_LIGHT, func() -> void: _rift.surge())

func _catch() -> void:
	var spot := _player.rescue_spot()
	if place == Drift.ID and missions != null and missions.inside:
		spot = missions.after_fall(spot)
	elif place == NightLayout.ID and memory != null:
		spot = memory.after_fall(spot)
	passage.catch_fall(spot, _player.local_input.camera_yaw)

# --- Where Tharser waits ---

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or travelling or not is_instance_valid(_player):
		return
	_wait = 0.25
	var wanted := _wanted_post()
	if wanted == null or (wanted.island == post.island and wanted.number == post.number):
		_waited = 0.0
		return
	if _moving_on != null and _moving_on.is_valid():
		return
	_waited += 0.25
	var there := ExpansionLayout.ground(wanted.rift)
	if not _in_sight(guide.global_position) and not _in_sight(there):
		_settle(wanted)
	elif _waited >= PATIENCE:
		_move_on(wanted)

## The landing spot closest to the runner, on the island where they are. He
## does not follow to a place he has never heard of.
func _wanted_post() -> IslandAtlas.Spot:
	if IslandAtlas.has_own_door(place) or not _can_reach(place) or _hud.page == "dialogue":
		return null
	var nearest := IslandAtlas.nearest(place, _player.global_position)
	if nearest.island == post.island and nearest.number != post.number:
		# Only when it saves a real walk, so he does not go back and forth.
		var at := Vector2(_player.global_position.x, _player.global_position.z)
		if at.distance_to(post.arrival) - at.distance_to(nearest.arrival) < 14.0:
			return post
	return nearest

## Tharser stands here from now on.
func settle_at(spot: IslandAtlas.Spot) -> void:
	_finish_moving()
	_settle(spot)

func _in_sight(at: Vector3) -> bool:
	var eye := _camera.view
	if eye.global_position.distance_to(at) > SIGHT:
		return false
	for height: float in [0.2, 2.0, 4.4]:
		if eye.is_position_in_frustum(at + Vector3.UP * height):
			return true
	return false

func _settle(spot: IslandAtlas.Spot) -> void:
	post = spot
	_rift.position = ExpansionLayout.ground(spot.rift)
	guide.position = ExpansionLayout.ground(spot.stand())
	var toward := spot.arrival - spot.rift
	guide.set_rest(atan2(-toward.x, -toward.y))
	guide.reset_physics_interpolation()

## In plain sight he leaves the way he always does: his rift closes behind him
## and opens again at the new spot.
func _move_on(spot: IslandAtlas.Spot) -> void:
	guide.target.enabled = false
	_rift.surge()
	_moving_on = create_tween()
	_moving_on.tween_interval(0.25)
	_moving_on.tween_callback(guide.fade.bind(false, 0.35))
	_moving_on.tween_interval(0.4)
	_moving_on.tween_callback(_rift.set_width.bind(0.0, 0.4))
	_moving_on.tween_interval(0.5)
	_moving_on.tween_callback(_settle.bind(spot))
	_moving_on.tween_callback(_rift.set_width.bind(1.0, 0.6))
	_moving_on.tween_interval(0.45)
	_moving_on.tween_callback(_rift.surge)
	_moving_on.tween_callback(guide.fade.bind(true, 0.45))
	_moving_on.tween_callback(func() -> void: guide.target.enabled = true)

## Skips to the end of a move, because somebody needs him now.
func _finish_moving() -> void:
	if _moving_on == null or not _moving_on.is_valid():
		return
	_moving_on.kill()
	_rift.set_width(1.0, 0.0)
	guide.fade(true, 0.0)
	guide.target.enabled = true

func _physics_process(_delta: float) -> void:
	if not at_school or _progress.tutorial_done() or not is_instance_valid(_player):
		return
	var at := _player.global_position - ValleyGround.DAWN_ORIGIN
	var grounded := _player.is_on_floor()
	match _player.stance.kind:
		RunnerStance.Kind.SLIDE:
			if absf(at.x + 2.8) < 1.6 and absf(at.z + 14.4) < 0.8:
				_learn("slide")
		RunnerStance.Kind.CROUCH:
			if absf(at.x + 2.8) < 1.4 and absf(at.z + 24.6) < 0.5:
				_learn("crouch")
	if not grounded:
		return
	if at.y > 0.55:
		for i in STEPS.size():
			if Vector2(at.x, at.z).distance_to(STEPS[i]) < 1.35 and not _steps.has(i):
				_steps[i] = true
				if _steps.size() == STEPS.size():
					_learn("steps")
	# Jumping the gap counts from either side, as long as no foot touches grass.
	var side := 0
	if at.y > 1.2 and absf(at.x + 19.1) < 1.6:
		side = 1 if at.z > -24.95 else (2 if at.z < -26.5 else 0)
	if side != 0 and _gap_side != 0 and side != _gap_side:
		_learn("gap")
	_gap_side = side

func _learn(id: String) -> void:
	if not at_school or not _progress.learn(id):
		return
	lesson_learned.emit(id, _progress.lessons.size())
	if _progress.tutorial_done():
		_progress.reward(REWARD)
		finished.emit()
