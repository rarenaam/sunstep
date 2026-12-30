extends "res://tools/update_15_test.gd"
## 1.5: questions that somebody types. How well the little model listens, what
## everybody answers in every state of the story, and the place to type.

const TEACHER := preload("res://tools/teach_topics.gd")

var _talk: Conversation

func _run() -> void:
	_save_path = "user://update_15_talk_test.json"
	_forget()
	_test_listening()
	await _begin_game()
	_journey = _game.journey
	_truth = _game.truth
	_talk = _game.talk
	_owen = _game.valley.resident("Owen")
	_test_voices()
	await _test_typing()
	await _test_escape()
	await _test_follow_ups()
	await _test_knowing()
	await _test_owen()
	await _test_others()
	print("SUNSKIP 1.5 TALK QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

# --- The model ---

func _test_listening() -> void:
	var ear := TopicEar.new()
	_check(Array(ear.model.topics) == Topics.ALL.keys(), "the model knows every topic, in the same order")
	_check(FileAccess.get_file_as_bytes(TopicEar.MODEL).size() < 1 << 20, "and it fits in a megabyte")
	var marks: Array = TEACHER.examine(ear)
	_check(marks[0] >= marks[1] * 0.92, "it understands %d of %d questions" % [marks[0], marks[1]])
	_check(marks[3] <= marks[1] * 0.05, "and is seldom sure of something wrong (%d)" % marks[3])
	_check(ear.hear("What are the HOLLOW?!")[0][0] == "hollow" and ear.hear("wath are teh hollow")[0][0] == "hollow", "capitals and typing errors do not matter")
	_check(TopicEar.words("Hé, waar ben ík?") == PackedStringArray(["he", "waar", "ben", "ik"]), "accents and punctuation are gone")
	_check(ear.hear("")[0][1] < 0.9 and ear.hear("?!?")[0][1] < 0.9, "an empty question breaks nothing")
	var begin := Time.get_ticks_usec()
	for i in 20:
		ear.hear("could you tell me what happened to this world thirty years ago")
	var each := (Time.get_ticks_usec() - begin) / 20000.0
	_check(each < 30.0, "it takes %.1f ms to listen" % each)

# --- What everybody has to say ---

func _test_voices() -> void:
	var wrong := []
	var count := 0
	for who: String in Conversation.VOICES:
		var voice: GDScript = Conversation.VOICES[who]
		for topic: String in voice.ANSWERS:
			if not Topics.ALL.has(topic.trim_prefix("why:").trim_suffix(":me")):
				wrong.append("%s does not know %s" % [who, topic])
			for part: Variant in voice.ANSWERS[topic]:
				if part is Array and not _talk._facts.has(part[0]):
					wrong.append("%s waits for %s" % [who, part[0]])
				for text: String in ([part] if part is String else part.slice(1)):
					count += 1
					for blank: String in _talk._blanks:
						text = text.replace("{%s}" % blank, "")
					if "{" in text or "}" in text or text.is_empty() or text.length() > 330:
						wrong.append("%s about %s: %s" % [who, topic, text.left(40)])
		for id: String in voice.LIKES:
			if Topics.question(id).is_empty() or not voice.ANSWERS.has(id):
				wrong.append("%s cannot suggest %s" % [who, id])
		for text: String in voice.POINT:
			if text.count("%s") != 1:
				wrong.append("%s points nowhere" % who)
		for id: String in ["hello", "bye", "thanks", "who", "work", "why", "more", "yes", "no", "next", "joke", "insult", "real"]:
			if not voice.ANSWERS.has(id):
				wrong.append("%s has nothing for %s" % [who, id])
	_check(wrong.is_empty(), "%d answers, and every one of them can be given %s" % [count, str(wrong)])
	wrong.clear()
	for id: String in Topics.ALL:
		var expert := Topics.expert(id)
		if not expert.is_empty() and not Conversation.VOICES[expert].ANSWERS.has("who" if Conversation.OWN[expert] == id else id):
			wrong.append("%s knows nothing about %s" % [expert, id])
		for other: String in Topics.near(id):
			if not Topics.ALL.has(other):
				wrong.append("%s is close to nothing" % id)
		if not Topics.need(id).is_empty() and not _talk._facts.has(Topics.need(id)):
			wrong.append("%s needs %s" % [id, Topics.need(id)])
	_check(wrong.is_empty(), "whoever is said to know something, does %s" % str(wrong))
	wrong.clear()
	for who: String in Conversation.VOICES:
		for id: String in Topics.ALL:
			for i in 4:
				if _talk.words_for(who, id).is_empty():
					wrong.append(who + " " + id)
	_check(wrong.is_empty(), "nobody is ever without words in a new game %s" % str(wrong))
	_talk._asked.clear()

# --- Typing ---

func _type(words: String) -> void:
	for letter in words:
		var press := InputEventKey.new()
		press.unicode = letter.unicode_at(0)
		press.keycode = OS.find_keycode_from_string(letter.to_upper())
		press.physical_keycode = press.keycode
		press.pressed = true
		root.push_input(press)
	await process_frame

func _enter() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_ENTER
	press.physical_keycode = KEY_ENTER
	press.pressed = true
	root.push_input(press)
	await _wait(2)

func _question(words: String) -> String:
	_game.hud.start_question()
	_game.hud._question.text = words
	_game.hud._question.text_submitted.emit(words)
	await _wait(1)
	return _said()

## The question on the page as well as the answer.
func _said() -> String:
	return _labels(_game.hud._body) if _game.hud.page == "dialogue" else ""

func _field() -> LineEdit:
	return _game.hud._question if is_instance_valid(_game.hud._question) and _game.hud._question.is_inside_tree() else null

func _test_typing() -> void:
	var finn: TrailNPC = _game.valley.resident("Finn")
	await _talk_to(finn)
	_check(_field() != null and not _field().has_focus(), "Finn has a place to type, and it does not get in the way")
	var first := _said()
	await _key(KEY_T)
	_check(_field().has_focus() and _field().text.is_empty(), "T goes there")
	await _type("where are we")
	_check(_field().text == "where are we" and _game.hud.page == "dialogue", "an E in a question does not choose an answer")
	await _enter()
	_check("where are we" in _said() and "Willow Run" in _said(), "he answers it: %s" % _said().replace("\n", " ").left(60))
	_check(_field().has_focus() and _field().text.is_empty(), "and the next question can follow at once")
	_check(Conversation.BACK in _choices(), "there is a way back to what he was saying")
	await _answer(Conversation.BACK)
	_check(_said() == first, "and it leads there")
	await _question("   ")
	_check(_said() == first, "nothing typed is nothing asked")
	await _question("x".repeat(400))
	_check(_said().length() < 500, "a very long question is cut")
	_game.resume()
	await _wait(2)
	_check(_game.hud.page.is_empty() and not _game.hud.start_question(), "afterwards there is nothing to type in")

## Escape first leaves the place to type, and then the conversation.
func _test_escape() -> void:
	await _talk_to(_game.valley.resident("Finn"))
	await _key(KEY_T)
	await _type("pep")
	_check(_field().text == "pep" and _field().is_editing() and _game.hud.page == "dialogue", "no letter does anything else while somebody types")
	_key(KEY_ESCAPE)
	await _wait(3)
	_check(_game.hud.page == "dialogue" and _field() != null and not _field().is_editing(), "Escape leaves the question")
	_key(KEY_ESCAPE)
	await _wait(3)
	_check(_game.hud.page.is_empty() and not paused, "and once more the conversation")

func _test_follow_ups() -> void:
	await _talk_to(_game.valley.resident("Finn"))
	await _question("where can i go")
	var some := _choices()
	_check(some.size() >= 3 and some.any(func(label: String) -> bool: return label.ends_with("?") and label != Conversation.BACK), "he suggests what else to ask %s" % str(some))
	var next: String = some[0]
	await _answer(next)
	_check(next in _said(), "a suggestion is a question as well")
	_check(not next in _choices(), "and it does not come back at once")
	await _question("where can i go")
	var once := _said()
	await _question("where can i go")
	_check(_said() != once, "the same question twice gets another answer")
	await _question("places")
	var before := _said()
	await _question("tell me more")
	_check(_said() != before, "there is more where that came from")
	await _question("ghdfjkghdf")
	_check(Conversation.VOICES.Finn.LOST.any(func(line: String) -> bool: return line in _said()), "he admits it when he does not understand")
	await _question("what is the null")
	_check("Tharser" in _said(), "and he knows who to ask instead: %s" % _said().replace("\n", " ").left(70))
	await _question("Finn, who are you?")
	_check("Finn." in _said() and "trails" in _said(), "his own name in a question confuses nobody")
	_game.resume()

func _test_knowing() -> void:
	await _talk_to(_game.valley.resident("Finn"))
	await _question("what should i do now")
	_check(_game.guide.words in _said() and not "{" in _said(), "everybody knows the next step: %s" % _said().replace("\n", " ").left(80))
	_game.resume()
	var tobias := _game.valley.life.person_named("Tobias")
	await _talk_to(tobias)
	await _question("how many lights came down")
	_check("Six" in _said(), "before chapter VI Tobias says six")
	_game.resume()
	_progress._apply_state(FOUR_CHAPTERS)
	for id: String in ["vi_lantern", "vi_birds", "vi_seam", "vi_order", "vi_count", "vi_seen", "vi_owen", "vi_tharser", "vi_told"]:
		_progress.chronicle.told[id] = true
	_game.guide.refresh()
	await _wait(20)
	await _talk_to(tobias)
	await _question("how many lights came down")
	_check("Seven" in _said(), "and afterwards he says seven")
	_game.resume()

func _test_owen() -> void:
	for id: String in ["vi_lantern", "vi_birds", "vi_seam", "vi_order", "vi_count", "vi_seen", "vi_owen", "vi_tharser", "vi_told"]:
		_progress.chronicle.told.erase(id)
	_progress.phase = 1
	_progress.defended = 0
	_progress.story.erase("anchor")
	_progress.story.erase("tharser_gate")
	_progress.story.erase("owen_silent")
	_truth._settled = false
	_game.guide.refresh()
	await _wait(20)
	await _talk_to(_owen)
	await _question("hoeveel kost een appel")
	_check("pples" in _said(), "Owen understands Dutch when it is about apples")
	await _question("who broke the world")
	_check(_said().begins_with("...") and _owen.is_turned_away() and _progress.story.has("owen_silent"), "but about that night he says nothing, also when it is typed")
	_check(_field() == null, "and he does not listen to anything else")
	_game.resume()
	_owen._cold_shoulder = 0.0
	_progress.chronicle.told["vi_lantern"] = true
	await _talk_to(_owen)
	await _question("who broke the world")
	_check("Four places" in _said(), "once he has given his lantern away, he does")
	_game.resume()
	_progress.chronicle.told.erase("vi_lantern")

func _test_others() -> void:
	await _place(_journey.guide.global_position + Vector3(0.6, 0.1, 2.0))
	_game._open_interaction(_journey.guide.target)
	await _wait(4)
	await _question("wat zijn de hollow")
	_check("Essence" in _said(), "Tharser knows the Hollow")
	await _question("why")
	_check("empty" in _said(), "and he knows why")
	_game.resume()
	var marcus: TrailNPC = _game.valley.resident("Marcus")
	_game._open_interaction(marcus.target)
	await _wait(4)
	if _game.hud.page == "dialogue":
		await _answer("Show me my training")
	_check(_game.hud.page == "training" and _field() != null, "Marcus takes questions on his own page")
	await _question("how do i slide")
	_check(_game.hud.page == "dialogue" and "Ctrl" in _said(), "and answers them")
	await _answer(Conversation.BACK)
	_check(_game.hud.page == "training", "his page is still there")
	_game.resume()
	var silent := []
	for person in _game.valley.life.folk:
		if not _talk.listens(person.target):
			silent.append(person.name)
	_check(silent.is_empty() and _talk.listens(_game.beyond.wizard_target()), "so can the whole village and the old man in the rain")
	_check(not _talk.listens(_game.valley.old_route.target), "stones do not")
