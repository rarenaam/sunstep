class_name TopicEar
extends RefCounted
## Finds out what a typed question is about. It is a very small model that runs
## in the game itself: every word, every pair of words and every piece of a word
## votes for the topics it was heard with. So a typing error does not matter,
## and neither does the order of the words. It only recognizes the topic. The
## answers are written by hand, in talk/voices.

const MODEL := "res://talk/topic_model.res"
const LONGEST := 24
## Below this nobody should pretend to have understood the question.
const SURE := 0.36
## What a word, a pair of words and a piece of a word are worth.
const WORD := 1.0
const PAIR := 0.75
const PIECE := 0.38
const PLAIN := {"á": "a", "à": "a", "ä": "a", "â": "a", "ã": "a", "å": "a", "é": "e", "è": "e", "ë": "e", "ê": "e", "í": "i", "ì": "i", "ï": "i", "î": "i",
	"ó": "o", "ò": "o", "ö": "o", "ô": "o", "õ": "o", "ú": "u", "ù": "u", "ü": "u", "û": "u", "ç": "c", "ñ": "n", "ß": "ss", "'": "", "’": "", "`": "", "‘": ""}

var model: TopicModel

func _init(known: TopicModel = null) -> void:
	model = known if known != null else load(MODEL) as TopicModel

## The words of a question, without capitals, accents and punctuation.
static func words(text: String) -> PackedStringArray:
	var plain := ""
	for letter in text.to_lower():
		if PLAIN.has(letter):
			plain += PLAIN[letter]
		elif letter >= "a" and letter <= "z" or letter >= "0" and letter <= "9":
			plain += letter
		else:
			plain += " "
	return plain.split(" ", false).slice(0, LONGEST)

## The same question as numbers: which buckets, and how much of each. The
## squares of all amounts add up to one, so a long question is not louder.
static func pieces(text: String, buckets: int) -> Dictionary:
	var found := {}
	var before := "^"
	for word in words(text):
		_drop(found, "w" + word, WORD, buckets)
		_drop(found, "p" + before + " " + word, PAIR, buckets)
		before = word
		var whole := "^" + word + "$"
		for size: int in [3, 4]:
			for at in maxi(1, whole.length() - size + 1):
				_drop(found, "c" + whole.substr(at, size), PIECE, buckets)
	_drop(found, "p" + before + " $", PAIR, buckets)
	var sum := 0.0
	for amount: float in found.values():
		sum += amount * amount
	var share := 1.0 / sqrt(maxf(sum, 0.0001))
	for bucket: int in found:
		found[bucket] *= share
	return found

static func _drop(found: Dictionary, piece: String, amount: float, buckets: int) -> void:
	var mixed := 2166136261
	for byte in piece.to_ascii_buffer():
		mixed = ((mixed ^ byte) * 16777619) & 0xffffffff
	var bucket := (mixed ^ (mixed >> 15)) % buckets
	found[bucket] = found.get(bucket, 0.0) + amount

## Every topic with how likely it is, the best one first.
func hear(text: String) -> Array:
	var count := model.topics.size()
	var scores := model.lean.duplicate()
	var found := pieces(text, model.buckets)
	for bucket: int in found:
		var amount: float = found[bucket] * model.scale
		var base := bucket * count
		for i in count:
			scores[i] += (model.weights[base + i] - 128) * amount
	var top := -INF
	for score in scores:
		top = maxf(top, score)
	var sum := 0.0
	for i in count:
		scores[i] = exp(scores[i] - top)
		sum += scores[i]
	var heard := []
	for i in count:
		heard.append([model.topics[i], scores[i] / sum])
	heard.sort_custom(func(one: Array, other: Array) -> bool: return one[1] > other[1])
	return heard
