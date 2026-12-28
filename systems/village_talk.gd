class_name VillageTalk
extends Node
## What the people of Willow Run have to say, and the inscription at the old
## anchor. Their words follow what the runner has done and found out.

const FINN_ROUTES := "Start the Speed Run at Stonebridge. On the far bank, the training walls lead to the high route.\n\nFor a quieter climb, take the rope bridge west of the plaza into the forest. The green ramp beside it leads up to the waterfall."
const TRAINING := {
	1: "Chain a jump, vault, and slide before your combo expires. Each new kind of move increases the multiplier.",
	2: "That mark lights up before your feet leave the ground. Trust it: dash, jump, and jump again. Each new kind of move increases the multiplier.",
	3: "There is not much left that I can teach you. Show me a line I have never seen. Wall run, kick off, dash."
}

var _hud: GameHUD
var _progress: ParkourProgress
var _route: OldRoute
var _finn: TrailNPC
var _owen: TrailNPC
## The last phase that Finn has said something about.
var _finn_noticed := 1

func setup(valley: WillowRun, progress: ParkourProgress, hud: GameHUD) -> void:
	_progress = progress
	_hud = hud
	_route = valley.old_route
	_finn = valley.resident("Finn")
	_owen = valley.resident("Owen")

## Returns false for anybody who has no conversation of their own.
func open(target: InteractionTarget) -> bool:
	if target == _finn.target:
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

# --- Finn ---

func _talk_finn() -> void:
	if _progress.story.has("anchor") and not _progress.story.has("finn_gate"):
		_say(_finn, "You went all the way across? What is up there?",
			[["A gate without a rift", _finn_gate], ["Not much", _hud.close_dialogue]])
		return
	var text := FINN_ROUTES
	var news := _progress.phase > _finn_noticed
	_finn_noticed = _progress.phase
	if news:
		text = "Is your neck glowing? No, do not tell me. I like a good mystery." if _progress.phase == 2 \
			else "I saw you from the other bank. I have walked these paths all my life, and I never saw anybody move like that."
	_say(_finn, text, [["Is there a path without a sign?", _finn_path], ["Thanks, Finn", _hud.close_dialogue]])

func _finn_path() -> void:
	_say(_finn, "One. It leaves the highland north of the tarn, through a broken arch. After that it is mostly air.\n\nThe old folk say it led somewhere, once. I turned back halfway. You might not.",
		[["I will have a look", _hud.close_dialogue]])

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
	if story.has("anchor") and not story.has("owen_gate"):
		_say(_owen, "You have been up north. There is old dust on your shoes.",
			[["I found a gate without a rift", _owen_gate], ["What are those golden suns?", _owen_suns], ["Goodbye", _hud.close_dialogue]])
	elif story.has("tharser_gate"):
		_say(_owen, "He did not know, did he?\n\nThen he is an honest one. Stay close to him, and keep your eyes open.",
			[["What are you not telling me?", _owen_silent], ["I will", _hud.close_dialogue]])
	else:
		var opening := "Look up at the village roofs. See those golden sunbursts? Every one you touch makes that light in your neck a little stronger.\n\nYes, I noticed it. I have seen that blue before."
		if _progress.phase > 1:
			opening = "That light of yours is not so small anymore. It has been a long time since I saw one that bright."
		_say(_owen, opening,
			[["What are those golden suns?", _owen_suns], ["Have you always lived here?", _owen_road], ["Goodbye", _hud.close_dialogue]])

func _owen_suns() -> void:
	_say(_owen, "Sparks. The UPPER poured their own strength into these islands to keep them from falling. Seventeen sparks never settled in the rock. They are still drifting around.",
		[["Falling? What happened here?", _owen_silent], ["I will look for them", _hud.close_dialogue]])

func _owen_road() -> void:
	_learn("wider_world")
	_say(_owen, "All my life. The houses are still the same ones.\n\nThere used to be a road behind the store. You could follow it for days, all the way to the sea. It did not end in clouds.",
		[["What happened to it?", _owen_silent], ["Goodbye", _hud.close_dialogue]])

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
