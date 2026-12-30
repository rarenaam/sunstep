extends SceneTree
## Teaches TopicEar what questions are about, and writes what it learned to
## talk/topic_model.res. It takes a few minutes, and nothing has to be installed:
##
##   godot --headless --path . --script res://tools/teach_topics.gd
##
## Add sentences to tools/topic_examples.gd first. Afterwards it asks itself the
## questions of tools/topic_exam.gd, which it has never seen.

const Examples := preload("res://tools/topic_examples.gd")
const Exam := preload("res://tools/topic_exam.gd")
const BUCKETS := 8192
const ROUNDS := 26
## Sentences per topic in one round.
const SHARE := 70
const FIRST_STEP := 5.0
const FORGET := 0.00002
const FILLERS := ["hey", "so", "ok", "well", "uhm", "tell me", "please", "hoi", "zeg", "eh", "maar", "hello", "listen", "say", "and", "but"]
const TAILS := ["please", "then", "exactly", "here", "now", "dan", "eigenlijk", "precies", "you know", "hier", "man", "nu"]

var _luck := RandomNumberGenerator.new()
var _topics := PackedStringArray()
var _weights := PackedFloat32Array()
var _lean := PackedFloat32Array()

func _initialize() -> void:
	_luck.seed = 11
	for id: String in Topics.ALL:
		_topics.append(id)
	var known := _gather()
	_weights.resize(BUCKETS * _topics.size())
	_lean.resize(_topics.size())
	print("%d topics, %d sentences" % [_topics.size(), known.map(func(some: Array) -> int: return some.size()).reduce(func(sum: int, more: int) -> int: return sum + more, 0)])
	var begin := Time.get_ticks_msec()
	for lap in ROUNDS:
		var missed := _study(known, FIRST_STEP / (1.0 + lap * 0.35))
		print("round %d   wrong %.1f %%   %d s" % [lap + 1, missed * 100.0, (Time.get_ticks_msec() - begin) / 1000])
	var model := _pack()
	var failed := ResourceSaver.save(model, TopicEar.MODEL, ResourceSaver.FLAG_COMPRESS)
	print("saved %s   %d KB" % [error_string(failed), FileAccess.get_file_as_bytes(TopicEar.MODEL).size() / 1024])
	examine(TopicEar.new(model))
	quit()

## Every topic with everything somebody could say about it.
func _gather() -> Array:
	var known := []
	for id in _topics:
		var some := PackedStringArray()
		if Examples.SAID.has(id):
			some.append_array((Examples.SAID[id] as String).split("|"))
		for part: Array in [[Examples.NAMES, Examples.PEOPLE], [Examples.CALLED, Examples.THINGS]]:
			if part[0].has(id):
				for name in (part[0][id] as String).split("|"):
					for frame in (part[1] as String).split("|"):
						some.append(frame.replace("@", name))
		for tongue in 2:
			if Examples.DOES.has(id):
				for deed in (Examples.DOES[id][tongue] as String).split("|"):
					for frame in (Examples.HOW[tongue] as String).split("|"):
						some.append(frame.replace("@", deed))
		known.append(some)
	return known

func _study(known: Array, step: float) -> float:
	var order := []
	for i in _topics.size():
		for j in SHARE:
			order.append(i)
	_shuffle(order)
	var count := _topics.size()
	var missed := 0
	var scores := PackedFloat32Array()
	scores.resize(count)
	for right: int in order:
		var some: PackedStringArray = known[right]
		# What was written for this topic alone counts for more than a frame with a name in it.
		var own := mini(some.size(), (Examples.SAID[_topics[right]] as String).count("|") + 1 if Examples.SAID.has(_topics[right]) else some.size())
		var text := some[_luck.randi() % (own if _luck.randf() < 0.6 else some.size())]
		if _topics[right] == "none" and _luck.randf() < 0.45:
			text = _gibberish()
		var found := TopicEar.pieces(_spoil(text), BUCKETS)
		for i in count:
			scores[i] = _lean[i]
		for bucket: int in found:
			var amount: float = found[bucket]
			var base := bucket * count
			for i in count:
				scores[i] += _weights[base + i] * amount
		var top := -INF
		var best := 0
		for i in count:
			if scores[i] > top:
				top = scores[i]
				best = i
		missed += int(best != right)
		var sum := 0.0
		for i in count:
			scores[i] = exp(scores[i] - top)
			sum += scores[i]
		for i in count:
			var off := (1.0 if i == right else 0.0) - scores[i] / sum
			if absf(off) < 0.002:
				continue
			_lean[i] += step * 0.02 * off
			for bucket: int in found:
				var at := bucket * count + i
				_weights[at] += step * (off * found[bucket] - FORGET * _weights[at])
	return float(missed) / order.size()

## A cat on the keyboard.
func _gibberish() -> String:
	var text := ""
	for i in _luck.randi_range(4, 14):
		text += "abcdefghijklmnopqrstuvwxyz"[_luck.randi() % 26] if _luck.randf() < 0.93 else " "
	return text

## People type fast.
func _spoil(text: String) -> String:
	if _luck.randf() < 0.14:
		text = FILLERS[_luck.randi() % FILLERS.size()] + " " + text
	if _luck.randf() < 0.10:
		text += " " + TAILS[_luck.randi() % TAILS.size()]
	if _luck.randf() < 0.22 and text.length() > 6:
		var at := _luck.randi_range(1, text.length() - 3)
		match _luck.randi() % 4:
			0: text = text.erase(at)
			1: text = text.insert(at, text[at])
			2: text = text.substr(0, at) + text[at + 1] + text[at] + text.substr(at + 2)
			3: text = text.substr(0, at) + "etaoinsr"[_luck.randi() % 8] + text.substr(at + 1)
	return text

func _shuffle(some: Array) -> void:
	for i in range(some.size() - 1, 0, -1):
		var j := _luck.randi() % (i + 1)
		var kept: int = some[i]
		some[i] = some[j]
		some[j] = kept

func _pack() -> TopicModel:
	var model := TopicModel.new()
	model.topics = _topics
	model.buckets = BUCKETS
	model.lean = _lean
	var most := 0.0
	for weight in _weights:
		most = maxf(most, absf(weight))
	model.scale = most / 127.0
	model.weights.resize(_weights.size())
	for i in _weights.size():
		model.weights[i] = clampi(roundi(_weights[i] / model.scale) + 128, 0, 255)
	return model

static func examine(ear: TopicEar) -> Array:
	var asked := 0
	var right := 0
	var sure := 0
	var fooled := 0
	for topics: String in Exam.QUESTIONS:
		for text in (Exam.QUESTIONS[topics] as String).split("|"):
			asked += 1
			var heard := ear.hear(text)
			var good: bool = heard[0][0] in topics.split("|")
			var believed: bool = heard[0][1] >= TopicEar.SURE and heard[0][0] != "none"
			if topics == "none":
				good = not believed
			right += int(good)
			sure += int(good and (believed or topics == "none"))
			fooled += int(not good and believed)
			if not good:
				print("  %-9s %-58s %s %.2f, %s %.2f" % [topics, text, heard[0][0], heard[0][1], heard[1][0], heard[1][1]])
	print("exam   %d of %d right, %d also sure of it, %d wrong and still sure" % [right, asked, sure, fooled])
	return [right, asked, sure, fooled]
