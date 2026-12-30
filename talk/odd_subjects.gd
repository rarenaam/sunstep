class_name OddSubjects
extends RefCounted
## Ordinary things that somebody may bring up and that no story is about:
## cookies, dogs, phones, sums. TopicEar only knows topics of this world, so it
## used to guess. Here a few plain lists of words find the subject, and every
## voice has an answer to it (ODD in talk/voices).

## Per subject: the words that belong to it, in English and in Dutch. More than
## one word means that they have to stand next to each other.
const WORDS := {
	"sweets": "cookie|cookies|biscuit|biscuits|cake|cakes|cupcake|cupcakes|pancake|pancakes|candy|candies|chocolate|sweets|donut|donuts|ice cream|cheesecake|pie|muffin|brownie|koek|koekje|koekjes|koeken|taart|taartje|taarten|cakeje|pannenkoek|pannenkoeken|snoep|snoepje|snoepjes|chocola|chocolade|ijsje|ijsjes|stroopwafel|stroopwafels|wafel|wafels|gebak|gebakje",
	"drink": "coffee|tea|milk|juice|beer|wine|lemonade|cola|coke|soda|thirsty|koffie|thee|melk|sap|bier|wijn|limonade|frisdrank|dorst",
	"animals": "dog|dogs|cat|cats|horse|horses|cow|cows|pig|pigs|rabbit|rabbits|spider|spiders|snake|snakes|mouse|mice|chicken|chickens|sheep|goat|goats|pet|pets|puppy|kitten|dinosaur|dinosaurs|snail|snails|elephant|lion|tiger|bear|wolf|monkey|animal|animals|hond|honden|hondje|kat|katten|poes|poesje|paard|paarden|koe|koeien|varken|konijn|konijnen|spinnen|slang|slangen|muis|muizen|kip|kippen|schaap|schapen|geit|huisdier|huisdieren|dier|dieren|slak|olifant|leeuw|tijger|beer|aap",
	"machine": "phone|telephone|iphone|computer|laptop|internet|wifi|minecraft|fortnite|roblox|playstation|xbox|nintendo|youtube|tiktok|instagram|snapchat|whatsapp|netflix|spotify|facebook|google|tv|television|movie|movies|car|cars|a train|the train|trains|bus|airplane|airplanes|plane|helicopter|bike|printer|bitcoin|algorithm|python|telefoon|mobiel|televisie|film|films|auto|autos|trein|vliegtuig|vliegtuigen|fiets|brommer|scooter",
	"faraway": "france|spain|germany|belgium|england|london|paris|holland|netherlands|amsterdam|rotterdam|america|china|japan|italy|africa|europe|australia|russia|new york|president|messi|ronaldo|mbappe|trump|taylor swift|drake|capital|mount everest|eiffel tower|world war|frankrijk|spanje|duitsland|belgie|engeland|londen|parijs|nederland|amerika|italie|afrika|europa|rusland|hoofdstad|eiffeltoren|wereldoorlog|sinterklaas|santa claus",
	"sport": "football|soccer|basketball|tennis|volleyball|hockey|baseball|judo|boxing|world cup|sport|sports|gym|voetbal|voetballen|voetbalclub|voetbalt|volleybal|basketbal|boksen|sporten|ajax|feyenoord|psv|wk|sportschool",
	"homework": "homework|essay|math|maths|exam|spelling|grammar|bad grade|book report|square root|huiswerk|wiskunde|rekenen|toets|proefwerk|examen|werkstuk|onvoldoende|spreekbeurt",
	"money": "money|cash|dollar|dollars|euro|euros|coins|millionaire|rich|salary|geld|centen|munten|miljonair|rijk|salaris|zakgeld",
	"clock": "what time is it|what day|which day|what year|what date|birthday|christmas|new year|halloween|easter|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday|hoe laat|welke dag|wat voor dag|welk jaar|welke datum|jarig|verjaardag|kerst|kerstmis|nieuwjaar|pasen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag",
	"color": "color|colour|colors|colours|kleur|kleuren|lievelingskleur",
	"sick": "sick|headache|stomach ache|tummy ache|fever|doctor|hospital|medicine|vomit|ziek|hoofdpijn|buikpijn|koorts|dokter|ziekenhuis|medicijn|medicijnen|misselijk|overgeven"
}
## What to talk about next.
const NEAR := {
	"sweets": ["food", "mill"], "drink": ["food", "water"], "animals": ["kids", "flowers"], "machine": ["earth", "work"], "faraway": ["earth", "places"], "sport": ["run", "trial"],
	"homework": ["school", "earth"], "money": ["shop", "work"], "clock": ["sky", "lamps"], "color": ["like", "flowers"], "sick": ["how", "food"], "sums": ["suns", "work"]
}
## Topics that win from an odd word in the same question, once TopicEar is sure
## enough. "Are you a computer" is not about computers.
const FIRST := ["real", "insult", "keys", "friends", "hello", "bye"]
const STRONG := ["hollow", "null", "upper", "forsaken", "lights", "lantern", "mark", "essence", "anchor", "herald", "magic", "form", "beyond", "rift", "center", "war", "blades", "suns", "missions", "earth",
	"finn", "marcus", "owen", "tharser", "wizard", "nell", "tobias", "ada"]
const PLENTY := 0.8
const NUMBERS := {"zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "twenty": 20, "hundred": 100,
	"nul": 0, "een": 1, "twee": 2, "drie": 3, "vier": 4, "vijf": 5, "zes": 6, "zeven": 7, "acht": 8, "negen": 9, "tien": 10, "elf": 11, "twaalf": 12, "twintig": 20, "honderd": 100}
const SIGNS := {"plus": "+", "en": "+", "and": "+", "minus": "-", "min": "-", "times": "*", "keer": "*", "maal": "*", "x": "*"}

static var _lists := {}

## The subject of a question and the word that gave it away: ["sweets",
## "cookies"], or an empty list.
static func find(text: String) -> Array:
	if not sum(text).is_empty():
		return ["sums", sum(text)]
	if _lists.is_empty():
		for id: String in WORDS:
			_lists[id] = (WORDS[id] as String).split("|")
	var said := TopicEar.words(text)
	var line := " " + " ".join(said) + " "
	for id: String in _lists:
		for word: String in _lists[id]:
			if line.contains(" " + word + " "):
				return [id, word]
	# A typing error in a long word is still that word.
	for id: String in _lists:
		for word: String in _lists[id]:
			if word.length() >= 6 and not " " in word:
				for heard in said:
					if heard.length() >= 6 and heard[0] == word[0] and _nearly(heard, word):
						return [id, word]
	return []

## Whether the subject counts for more than what TopicEar made of it.
static func matters(topic: String, sure: float) -> bool:
	return not (topic in FIRST and sure >= TopicEar.SURE or topic in STRONG and sure >= PLENTY)

## The answer to a small sum, or nothing when it is not one.
static func sum(text: String) -> String:
	var plain := " " + text.to_lower() + " "
	for sign: String in ["+", "*", "×", "?", "=", ",", "!"]:
		plain = plain.replace(sign, " %s " % ("*" if sign == "×" else sign))
	var parts := plain.split(" ", false)
	for i in range(1, parts.size() - 1):
		var sign: String = SIGNS.get(parts[i], parts[i])
		if not sign in ["+", "-", "*"] or parts[i] in ["en", "and"] and not ("is" in parts or "=" in parts):
			continue
		var left := _number(parts[i - 1])
		var right := _number(parts[i + 1])
		if left < 0 or right < 0:
			continue
		match sign:
			"+": return str(left + right)
			"-": return str(left - right)
			"*": return str(left * right)
	return ""

static func _number(word: String) -> int:
	if word.is_valid_int() and word.length() <= 6:
		return int(word)
	return NUMBERS.get(word, -1)

## Whether one letter was forgotten, added, swapped or wrong.
static func _nearly(one: String, other: String) -> bool:
	if absi(one.length() - other.length()) > 1:
		return false
	var at := 0
	while at < mini(one.length(), other.length()) and one[at] == other[at]:
		at += 1
	if one.length() == other.length():
		return one.substr(at + 1) == other.substr(at + 1) or at + 1 < one.length() and one[at] == other[at + 1] and one[at + 1] == other[at] and one.substr(at + 2) == other.substr(at + 2)
	return one.substr(at + 1) == other.substr(at) if one.length() > other.length() else one.substr(at) == other.substr(at + 1)
