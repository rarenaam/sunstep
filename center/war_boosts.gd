class_name WarBoosts
extends RefCounted
## What a runner picks up on the way through the waves. The energy that leaks
## out of the crystal settles in whoever stands their ground: three things to
## choose from after every wave, gone when the run is over. They only make
## stronger what a runner can already do.

## step: how much one pick adds. most: how often it can be picked.
const LIST := {
	"edge": {"title": "Keen edge", "words": "Your weapon hits %d%% harder.", "step": 20, "most": 8, "tone": "e9b86a"},
	"hands": {"title": "Quick hands", "words": "You swing %d%% faster.", "step": 10, "most": 5, "tone": "e9b86a"},
	"reach": {"title": "Long reach", "words": "Your swings reach %d%% further.", "step": 12, "most": 4, "tone": "e9b86a"},
	"weight": {"title": "Heavy hand", "words": "Heavy blows and plunges hit %d%% harder and throw them further.", "step": 30, "most": 5, "tone": "e9b86a"},
	"luck": {"title": "Lucky cut", "words": "%d%% more chance that a hit counts double.", "step": 8, "most": 5, "tone": "e9b86a"},
	"focus": {"title": "Burning focus", "words": "Your magic hits %d%% harder.", "step": 25, "most": 6, "tone": "b58cff", "magic": true},
	"well": {"title": "Deep well", "words": "Your magic comes back %d%% faster.", "step": 30, "most": 4, "tone": "b58cff", "magic": true},
	"body": {"title": "Burning mark", "words": "Dashing, sliding and stomping hurt them %d%% more.", "step": 50, "most": 5, "tone": "6fc3ff"},
	"skin": {"title": "Thick skin", "words": "%d more health, and it is filled at once.", "step": 25, "most": 6, "tone": "7fd6a2"},
	"breath": {"title": "Second breath", "words": "Every wave you clear gives %d%% more health back.", "step": 15, "most": 4, "tone": "7fd6a2"},
	"drink": {"title": "Take it back", "words": "Everything you defeat gives %d health back.", "step": 2, "most": 4, "tone": "7fd6a2"},
	"feet": {"title": "Light feet", "words": "You run %d%% faster, and dash more often.", "step": 7, "most": 4, "tone": "6fc3ff"},
	"grit": {"title": "Last stand", "words": "Below a third of your health you hit %d%% harder.", "step": 45, "most": 3, "tone": "ff9a7a"}
}
## When nothing else is left to pick.
const REST := {"title": "Catch your breath", "words": "Your health is filled up.", "tone": "7fd6a2"}

var taken := {}

func level(id: String) -> int:
	return int(taken.get(id, 0))

## The part that all picks of one kind add together: 0.4 after two times 20%.
func share(id: String) -> float:
	return level(id) * float(LIST[id].step) / 100.0

func amount(id: String) -> float:
	return level(id) * float(LIST[id].step)

func take(id: String) -> void:
	if LIST.has(id):
		taken[id] = mini(level(id) + 1, LIST[id].most)

func clear() -> void:
	taken.clear()

## Three different ones, as ids. "rest" stands in when there are none left.
func offer(dice: RandomNumberGenerator, knows_magic: bool) -> Array[String]:
	var left: Array[String] = []
	for id: String in LIST:
		if level(id) < int(LIST[id].most) and (knows_magic or not LIST[id].get("magic", false)):
			left.append(id)
	var found: Array[String] = []
	while found.size() < 3:
		if left.is_empty():
			found.append("rest")
			continue
		var next := dice.randi() % left.size()
		found.append(left[next])
		left.remove_at(next)
	return found

static func about(id: String) -> Dictionary:
	return LIST.get(id, REST)

static func words(id: String) -> String:
	var entry := about(id)
	return str(entry.words) % int(entry.step) if entry.has("step") else str(entry.words)
