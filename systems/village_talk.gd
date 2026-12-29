class_name VillageTalk
extends Node
## What the people of Willow Run have to say, and the inscription at the old
## anchor. Their words follow what the runner has done and found out.

const FINN_ROUTES := "Start the Speed Run at Stonebridge. On the far bank, the training walls lead to the high route.\n\nFor a quieter climb, take the rope bridge west of the plaza into the forest. The green ramp beside it leads up to the waterfall."
const TRAINING := {
	1: "Chain a jump, vault, and slide before your combo expires. Each new kind of move increases the multiplier.",
	2: "That mark lights up before your feet leave the ground. Trust it: dash, jump, and jump again. Each new kind of move increases the multiplier.",
	3: "There is not much left that I can teach you. Show me a line I have never seen. Wall run, kick off, dash.",
	4: "Hold Space while you fall, and the air holds you back. I cannot teach you that. I would like to know how it feels, though."
}

## What Owen still remembers, in this order. For each: how many pieces have to
## be home, a moment that counts as well, and his words.
const MEMORIES := {
	"owen_birds": [1, "", "The morning before it happened, the birds left. All of them at once, to the north, against the wind.\n\nI thought: it is going to snow. That is what I thought. Snow."],
	"owen_crack": [3, "", "Land breaks like bread. Crumbs, corners, never where you expect it.\n\nOurs broke in one line. Straight as the seam in this awning. I stood right next to it."],
	"owen_north": [5, "wellspring", "Everybody says that the Hollow came and that the ground went. I was there.\n\nFirst there was a light in the north. Then the ground went. The Hollow came after that. In that order."],
	"owen_lights": [8, "herald", "That night your kind came to help us. Blue lights, a whole row of them, coming down. I counted them. I am a merchant, I count things.\n\nWhen they left I counted again. It was not the same number."],
	"owen_back": [12, "", "Somebody stood at the gate in the north, with their back to us. I could not see a face.\n\nThe ground was coming down behind me, and I called out. They heard me. I know they heard me.\n\nThey did not turn around."]
}

var _hud: GameHUD
var _progress: ParkourProgress
var _route: OldRoute
var _finn: TrailNPC
var _owen: TrailNPC
var _marcus: TrailNPC
## The last phase that Finn has said something about.
var _finn_noticed := 1
var _finn_saw_green := false

func setup(valley: WillowRun, progress: ParkourProgress, hud: GameHUD) -> void:
	_progress = progress
	_hud = hud
	_route = valley.old_route
	_finn = valley.resident("Finn")
	_owen = valley.resident("Owen")
	_marcus = valley.resident("Marcus")

## Returns false for anybody who has no conversation of their own.
func open(target: InteractionTarget) -> bool:
	if target == _marcus.target:
		_talk_marcus()
	elif target == _finn.target:
		_talk_finn()
	elif target == _owen.target:
		_talk_owen()
	elif target == _route.target:
		_read_stone()
	else:
		return false
	return true

func training_advice() -> String:
	return TRAINING[mini(_progress.phase, TRAINING.size())]

## What somebody has to say about the newest deed. After that it is old news.
func _news(who: String) -> String:
	var words := VillageNews.pick(who, _progress.chronicle)
	_progress.chronicle.hear(who)
	return words

# --- Marcus ---

func _talk_marcus() -> void:
	var words := _news("Marcus")
	if words.is_empty():
		_show_training()
	else:
		_say(_marcus, words, [["Show me my training", _show_training], ["Thanks, Marcus", _hud.close_dialogue]])

func _show_training() -> void:
	_hud.show_journal(_marcus.target, training_advice())

# --- Finn ---

func _talk_finn() -> void:
	if _progress.story.has("anchor") and not _progress.story.has("finn_gate"):
		_say(_finn, "You went all the way across? What is up there?",
			[["A gate without a rift", _finn_gate], ["Not much", _hud.close_dialogue]])
		return
	if _progress.defended > 0 and not _finn_saw_green:
		_finn_saw_green = true
		_progress.chronicle.hear("Finn")
		_say(_finn, "The grey island in the east is green again. I put it back on my map this morning.\n\nI will not ask how. But I know who came back with mud on their shoes.",
			[["Somebody had to", _hud.close_dialogue]])
		return
	var text := FINN_ROUTES
	var news := _progress.phase > _finn_noticed
	_finn_noticed = _progress.phase
	if news:
		text = "Is your neck glowing? No, do not tell me. I like a good mystery." if _progress.phase == 2 \
			else "I saw you from the other bank. I have walked these paths all my life, and I never saw anybody move like that."
	else:
		var words := _news("Finn")
		if not words.is_empty():
			text = words
	var choices := [["Is there a path without a sign?", _finn_path], ["Thanks, Finn", _hud.close_dialogue]]
	if _progress.phase >= 2 and _progress.defended == 0:
		choices.insert(1, ["What is that grey island?", _finn_grey])
	_say(_finn, text, choices)

func _finn_path() -> void:
	_say(_finn, "One. It leaves the highland north of the tarn, through a broken arch. After that it is mostly air.\n\nThe old folk say it led somewhere, once. I turned back halfway. You might not.",
		[["I will have a look", _hud.close_dialogue]])

func _finn_grey() -> void:
	_say(_finn, "Wellspring. You can see it from the bench at the far end of the East Meadow. It was green this morning. Now nobody wants to look at it.\n\nThere is no bridge that goes there. Maybe your red friend knows a way.",
		[["I will ask him", _hud.close_dialogue]])

func _finn_gate() -> void:
	_learn("finn_gate")
	_say(_finn, "A gate. And here I was, telling visitors that it was an old well.\n\nI will keep it off my map. Owen goes quiet whenever somebody asks about the north.",
		[["Good idea", _hud.close_dialogue]])

# --- Owen ---

func _talk_owen() -> void:
	if _owen.is_turned_away():
		_say(_owen, "Not now. I have a stall to set up.", [["Leave him alone", _hud.close_dialogue]])
		return
	var story := _progress.story
	var words := ""
	if not story.has("anchor") or story.has("owen_gate"):
		words = _news("Owen")
	if story.has("anchor") and not story.has("owen_gate"):
		_say(_owen, "You have been up north. There is old dust on your shoes.",
			[["I found a gate without a rift", _owen_gate], ["What are those golden suns?", _owen_suns], ["Goodbye", _hud.close_dialogue]])
	elif story.has("tharser_gate") and not (words.is_empty() and _memory().is_empty()):
		_say(_owen, words if not words.is_empty() else "I was just thinking of something. It is nothing.\n\nIt is a long time ago.",
			_with_memory([["What are those golden suns?", _owen_suns], ["Goodbye", _hud.close_dialogue]]))
	elif story.has("tharser_gate"):
		_say(_owen, "He did not know, did he?\n\nThen he is an honest one. Stay close to him, and keep your eyes open.",
			[["What are you not telling me?", _owen_silent], ["I will", _hud.close_dialogue]])
	else:
		var opening := "Look up at the village roofs. See those golden sunbursts? Every one you touch makes that light in your neck a little stronger.\n\nYes, I noticed it. I have seen that blue before."
		if _progress.phase > 1:
			opening = "That light of yours is not so small anymore. It has been a long time since I saw one that bright."
		var choices := [["What are those golden suns?", _owen_suns], ["Have you always lived here?", _owen_road], ["Goodbye", _hud.close_dialogue]]
		if _progress.phase >= 2:
			choices.insert(2, ["Have you seen the grey island?", _owen_grey] if _progress.defended == 0 else ["Wellspring is green again", _owen_green])
		_say(_owen, opening if words.is_empty() else words, _with_memory(choices))

## The next thing he has never told anybody. One at a time: something has to
## happen in between before he can bring himself to say more.
func _memory() -> String:
	if _progress.chronicle.count <= _progress.chronicle.last_memory:
		return ""
	for id: String in MEMORIES:
		if _progress.story.has(id):
			continue
		var traits: Array = MEMORIES[id]
		var ready: bool = _progress.missions_done >= traits[0] or traits[1] == "wellspring" and _progress.defended > 0 or traits[1] == "herald" and _progress.chronicle.has("herald")
		return id if ready else ""
	return ""

func _with_memory(choices: Array) -> Array:
	if not _memory().is_empty():
		choices.push_front(["You want to say something", _owen_remembers])
	return choices

func _owen_remembers() -> void:
	var id := _memory()
	if id.is_empty():
		_hud.close_dialogue()
		return
	_learn(id)
	_progress.chronicle.remembered()
	_owen.turn_away(45.0)
	_say(_owen, MEMORIES[id][2], [["Leave him alone" if id != "owen_back" else "Who was it?", _hud.close_dialogue if id != "owen_back" else _owen_silent]])

func _owen_suns() -> void:
	_say(_owen, "Sparks. The UPPER poured their own strength into these islands to keep them from falling. Seventeen sparks never settled in the rock. They are still drifting around.",
		[["Falling? What happened here?", _owen_silent], ["I will look for them", _hud.close_dialogue]])

func _owen_road() -> void:
	_learn("wider_world")
	_say(_owen, "All my life. The houses are still the same ones.\n\nThere used to be a road behind the store. You could follow it for days, all the way to the sea. It did not end in clouds.",
		[["What happened to it?", _owen_silent], ["Goodbye", _hud.close_dialogue]])

func _owen_grey() -> void:
	_say(_owen, "I have. First the color goes, then the birds, and then the ground under your feet.\n\nThat is how it began the last time, too.",
		[["The last time?", _owen_silent], ["I will stop it", _hud.close_dialogue]])

func _owen_green() -> void:
	_say(_owen, "I saw it come back. I stood here for an hour, just looking.\n\nNobody did that for us, back then. Thank you.",
		[["What happened back then?", _owen_silent], ["You are welcome", _hud.close_dialogue]])

func _owen_gate() -> void:
	_learn("owen_gate")
	_say(_owen, "So it is still standing.\n\nAsk your red friend who closed it. He will not know. That is what keeps me awake.",
		[["Do you know who closed it?", _owen_silent], ["I will ask him", _hud.close_dialogue]])

## As soon as the attack comes up, Owen ends the conversation.
func _owen_silent() -> void:
	_learn("owen_silent")
	_owen.turn_away(45.0)
	_say(_owen, "...\n\nThe stall will not set itself up. Good day.", [["Leave him alone", _hud.close_dialogue]])

# --- The empty anchor ---

func _read_stone() -> void:
	var text := "Most of the words are worn away.\n\n“... gate to the first world ... closed by our own hand ... let no one ask ...”\n\nBelow them is a symbol, broken in two. It looks like the mark in your neck."
	if _progress.story.has("anchor"):
		text = "“... closed by our own hand ... let no one ask ...”\n\nThe stone is quiet. Your mark is not."
	_hud.show_dialogue(_route.target, text, [["Touch the symbol", _touch_stone], ["Step back", _hud.close_dialogue]])

func _touch_stone() -> void:
	_hud.close_dialogue()
	_route.stir()
	await get_tree().create_timer(1.9, false).timeout
	_learn("anchor")

func _learn(id: String) -> void:
	if _progress.remember(id):
		_hud.on_echo(id)

func _say(who: TrailNPC, text: String, choices: Array) -> void:
	_hud.show_dialogue(who.target, text, choices)
