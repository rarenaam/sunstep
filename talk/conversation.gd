class_name Conversation
extends Node
## What happens when somebody types a question instead of choosing an answer.
## TopicEar finds out what it is about. The voice of whoever was asked has the
## words (see talk/voices), and what has happened so far decides which of them.
## Whoever does not know something, knows who does.

const LONGEST := 90
const VOICES := {
	"Finn": preload("res://talk/voices/finn.gd"),
	"Marcus": preload("res://talk/voices/marcus.gd"),
	"Owen": preload("res://talk/voices/owen.gd"),
	"Tharser": preload("res://talk/voices/tharser.gd"),
	"The wizard": preload("res://talk/voices/wizard.gd"),
	"Nell": preload("res://talk/voices/nell.gd"),
	"Tobias": preload("res://talk/voices/tobias.gd"),
	"Ada": preload("res://talk/voices/ada.gd"),
	"Jory": preload("res://talk/voices/jory.gd"),
	"Pim": preload("res://talk/voices/pim.gd")
}
## The topic that is about somebody, for who asks them about themselves.
const OWN := {"Finn": "finn", "Marcus": "marcus", "Owen": "owen", "Tharser": "tharser", "The wizard": "wizard", "Nell": "nell", "Tobias": "tobias", "Ada": "ada", "Jory": "kids", "Pim": "kids"}
const BACK := "Where were we?"
## In front of a subject that no story is about. See OddSubjects.
const ODD := "odd:"

var ear := TopicEar.new()
## Whether something has happened, per word that voices use. See _known.
var _facts := {}
## Words that stand between braces in an answer.
var _blanks := {}
var _hud: GameHUD
var _names := {}
## Moments in which somebody has no ears for questions, per target.
var _deaf := {}
## The sound somebody makes before they answer, per target.
var _voices := {}
## Takes a question out of somebody's hands: who and which topic. Says whether
## it did.
var instead := func(_who: String, _topic: String) -> bool: return false
## Somebody may be asked to do something instead of to tell something: who, and
## the words as they were typed. Says whether that is what happens now.
var errand := func(_who: String, _words: String) -> bool: return false
## Who the story leads to now. They need not send anybody to themselves.
var awaited := func() -> String: return ""
var _last := ""
## The word that gave an odd subject away, as it was typed.
var _word := ""
var _speaker := ""
var _asked := {}
## What the last question may have been about, when nobody was sure.
var _guesses: Array[String] = []
## Shows the page that a question interrupted. GameHUD sets it.
var interrupted := Callable()

func setup(hud: GameHUD, facts: Dictionary, blanks: Dictionary) -> void:
	_hud = hud
	_facts = facts
	_blanks = blanks
	hud.conversation = self

## From now on somebody answers questions, except while `deaf` holds.
func introduce(target: InteractionTarget, who: String, deaf := Callable(), voice := Callable()) -> void:
	_names[target] = who
	_deaf[target] = deaf
	_voices[target] = voice

func listens(target: InteractionTarget) -> bool:
	return _names.has(target) and not (_deaf[target].is_valid() and _deaf[target].call())

func ask(target: InteractionTarget, words: String) -> void:
	words = words.strip_edges().left(LONGEST)
	if words.is_empty() or not listens(target):
		return
	var who: String = _names[target]
	if who != _speaker:
		_speaker = who
		_last = ""
	if errand.call(who, words):
		return
	_reply(target, understand(who, words), words)

## The topic of a question for this person, or "" when nobody could tell.
func understand(who: String, words: String) -> String:
	_guesses.clear()
	var plain := " ".join(TopicEar.words(words))
	# "Owen, who did this?" is not a question about Owen.
	var own := who.to_lower().trim_prefix("the ")
	if plain != own:
		plain = (" " + plain + " ").replace(" " + own + " ", " you ").strip_edges()
	if plain.is_empty():
		return ""
	var heard := ear.hear(plain)
	var topic: String = heard[0][0]
	var odd := OddSubjects.find(words)
	if not odd.is_empty() and OddSubjects.matters(topic, heard[0][1]):
		_word = odd[1]
		return ODD + str(odd[0])
	if heard[0][1] < TopicEar.SURE or topic == "none":
		for guess: Array in heard.slice(0, 3):
			if guess[1] > 0.1:
				_guesses.append(guess[0])
		return ""
	return "who" if topic == OWN[who] and not who in ["Jory", "Pim"] else topic

## What somebody says about it, now.
func words_for(who: String, topic: String) -> String:
	var voice: GDScript = VOICES[who]
	if topic.begins_with(ODD):
		_last = ""
		var line := _next(who, topic, voice.ODD[topic.trim_prefix(ODD)])
		return line.replace("{word}", _word.capitalize()).replace("{sum}", _word)
	if topic == "why" and voice.ANSWERS.has("why:" + _last):
		topic = "why:" + _last
	elif topic == "next" and awaited.call() == who and voice.ANSWERS.has("next:me"):
		topic = "next:me"
	elif topic == "more":
		if not _last.is_empty() and _asked.get(who + ":" + _last, 0) < _options(voice, _last).size():
			topic = _last
	else:
		_last = topic if not topic in ["", "why", "yes", "no", "thanks", "sorry"] else _last
	var options := _options(voice, topic)
	var expert := Topics.expert(topic) if Topics.ALL.has(topic) else ""
	if options.is_empty() and not expert.is_empty() and expert != who:
		return _next(who, "?point", voice.POINT) % expert
	if options.is_empty():
		return _next(who, "?lost", voice.LOST)
	return _next(who, topic, options)

## One after the other, and then from the beginning.
func _next(who: String, topic: String, options: Array) -> String:
	var key := who + ":" + topic
	var times: int = _asked.get(key, 0)
	_asked[key] = times + 1
	var text: String = options[times % options.size()]
	for blank: String in _blanks:
		if text.contains("{%s}" % blank):
			text = text.replace("{%s}" % blank, str(_blanks[blank].call()))
	return text

## Every answer that fits what has happened. In a voice, a list with a fact in
## front goes before everything that is always true.
func _options(voice: GDScript, topic: String) -> Array:
	var always := []
	for part: Variant in voice.ANSWERS.get(topic, []):
		if part is String:
			always.append(part)
		elif _known(part[0]):
			return part.slice(1)
	return always

func _known(fact: String) -> bool:
	if fact.begins_with("!"):
		return not _known(fact.substr(1))
	return fact.is_empty() or _facts[fact].call()

## What else somebody could ask now: what they may have meant, and then what
## lies close to the last question.
func follow_ups(who: String, topic: String, most := 2) -> Array[String]:
	var voice: GDScript = VOICES[who]
	var found: Array[String] = []
	var close: Array = OddSubjects.NEAR[topic.trim_prefix(ODD)] if topic.begins_with(ODD) else Topics.near(topic) if Topics.ALL.has(topic) else []
	for id: String in _guesses + close + voice.LIKES:
		if found.size() >= most:
			break
		if id in found or id == topic or id == OWN[who] or Topics.question(id).is_empty() or _asked.has(who + ":" + id) and not id in _guesses:
			continue
		if _known(Topics.need(id)) and not _options(voice, id).is_empty():
			found.append(id)
	return found

func _reply(target: InteractionTarget, topic: String, words: String) -> void:
	var who: String = _names[target]
	_speaker = who
	if instead.call(who, topic):
		return
	if _voices[target].is_valid():
		_voices[target].call()
	var text := words_for(who, topic)
	var choices := []
	for id in follow_ups(who, _last if topic in ["", "why", "more"] else topic):
		choices.append([Topics.question(id), _reply.bind(target, id, Topics.question(id))])
	if topic == "bye":
		choices.clear()
	elif interrupted.is_valid():
		choices.append([BACK, interrupted])
	choices.append([VOICES[who].GOODBYE, _hud.close_dialogue])
	_hud.show_answer(target, words, text, choices)
