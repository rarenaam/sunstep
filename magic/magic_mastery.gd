class_name MagicMastery
extends RefCounted
## How far a runner has come with magic. Apart from Parkour Mastery: only magic
## that hits something in a fight counts. Every ability shares this one track.

signal experienced(amount: int, reason: String)
signal level_reached(level: int)
signal ability_unlocked(ability: MagicAbility)
signal awoke
## Anything a page or a save would want to know.
signal changed
signal restored

const EVENTS_KEPT := 160

var rules: MagicRules = preload("res://resources/magic/mastery_rules.tres")
## The violet rift has opened, the wizard has been met, the magic is awake.
var rift_open := false
var arrived := false
var met := false
var awakened := false
var explained := false
var level := 1
var xp := 0
## Developer mode: nothing is earned.
var practice := false
## The Mastery level that the Developer Tools lend, with every ability that
## works, or 0 when a runner has to do with their own.
var lent := 0
var _unlocked := {}
var _paid := {}

func has(id: String) -> bool:
	if lent > 0:
		var ability := rules.find(id)
		return ability != null and ability.usable()
	return _unlocked.has(id)

func owns(id: String) -> bool:
	return _unlocked.has(id)

func top() -> int:
	return rules.top_level

## The level that counts for how strong magic is.
func reach() -> int:
	return lent if lent > 0 else level

func needed() -> int:
	return rules.needed(level) if level < rules.top_level else 0

func share() -> float:
	return float(xp) / needed() if needed() > 0 else 1.0

func open_rift() -> bool:
	return _note(&"rift_open")

func arrive() -> bool:
	return _note(&"arrived")

func meet() -> bool:
	return _note(&"met")

func explain() -> bool:
	return _note(&"explained")

## Happens once in the life of a save.
func awaken() -> bool:
	if practice or awakened:
		return false
	awakened = true
	met = true
	_unlock_reached()
	awoke.emit()
	changed.emit()
	return true

## XP for something magic did in a fight. The event names what happened, so the
## same foe or crystal never counts twice.
func award(event: String, reason: String) -> int:
	var amount := int(rules.rewards.get(reason, 0))
	if practice or not awakened or amount <= 0 or event.is_empty() or _paid.has(event):
		return 0
	_paid[event] = true
	if _paid.size() > EVENTS_KEPT:
		_paid.erase(_paid.keys()[0])
	if level >= rules.top_level:
		return 0
	xp += amount
	var gained: Array[int] = []
	while level < rules.top_level and xp >= rules.needed(level):
		xp -= rules.needed(level)
		level += 1
		gained.append(level)
	if level >= rules.top_level:
		xp = 0
	experienced.emit(amount, reason)
	for number in gained:
		level_reached.emit(number)
	if not gained.is_empty():
		_unlock_reached()
	changed.emit()
	return amount

func snapshot() -> Dictionary:
	return {"rift_open": rift_open, "arrived": arrived, "met": met, "awakened": awakened, "explained": explained,
		"level": level, "xp": xp, "unlocked": _unlocked.keys()}

## Takes whatever a save holds. Saves from before magic hold nothing.
func restore(state: Dictionary) -> void:
	awakened = _told(state, "awakened")
	met = awakened or _told(state, "met")
	arrived = met or _told(state, "arrived")
	rift_open = arrived or _told(state, "rift_open")
	explained = awakened and _told(state, "explained")
	level = _whole(state.get("level"), 1, rules.top_level) if awakened else 1
	xp = _whole(state.get("xp"), 0, maxi(0, needed() - 1)) if awakened else 0
	_unlocked.clear()
	_paid.clear()
	var saved: Variant = state.get("unlocked")
	if awakened and saved is Array:
		for id: Variant in saved:
			if id is String and rules.find(id) != null:
				_unlocked[id] = true
	_unlock_reached(false)
	restored.emit()

func _unlock_reached(announce := true) -> void:
	if not awakened:
		return
	for ability in rules.abilities:
		if _unlocked.has(ability.id) or not (ability.from_awakening or level >= ability.mastery_level):
			continue
		_unlocked[ability.id] = true
		if announce:
			ability_unlocked.emit(ability)

func _note(what: StringName) -> bool:
	if practice or get(what):
		return false
	set(what, true)
	changed.emit()
	return true

func _told(state: Dictionary, what: String) -> bool:
	var value: Variant = state.get(what)
	return value is bool and value

func _whole(value: Variant, low: int, high: int) -> int:
	if not (value is int or value is float) or not is_finite(float(value)):
		return low
	return int(clampf(float(value), low, high))
