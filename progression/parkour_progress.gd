class_name ParkourProgress
extends Node

signal xp_gained(id: String, amount: int)
signal level_up(id: String, level: int)
signal ability_unlocked(id: String)
signal action_scored(id: String, points: int)
signal combo_finished(score: int, xp: int)
signal save_failed(message: String)
## Suns, Mastery, lessons, records or the story changed.
signal grown

const STORE := preload("res://progression/local_store.gd")
const VERSION := 1
const DEFAULT_SAVE := "user://progress.json"
const ATTRIBUTE_IDS := ["speed", "jump_power", "agility", "endurance", "mastery"]
const ACTION_LABELS := {
	"jump": "Jump", "sprint_jump": "Sprint Jump", "slide": "Slide",
	"vault": "Vault", "mantle": "Mantle", "landing": "Platform Landing",
	"wall_run": "Wall Run", "wall_jump": "Wall Jump",
	"double_jump": "Double Jump", "dash": "Dash", "strike": "Hollow Strike"
}
const ACTION_TRAINING := {
	"jump": ["jump_power"], "sprint_jump": ["jump_power", "speed"],
	"slide": ["agility"], "vault": ["agility"], "mantle": ["agility", "jump_power"],
	"landing": ["jump_power"], "wall_run": ["endurance", "agility"],
	"wall_jump": ["jump_power"], "double_jump": ["jump_power"], "dash": ["speed", "agility"],
	"strike": ["agility"]
}
const LESSON_COUNT := 5
const SUN_COUNT := 17
## So many missions wait for another try.
const UNFINISHED := 12
const MEDALS := ["", "bronze", "silver", "gold"]

@export var rules: ParkourProgressRules = preload("res://resources/parkour_rules.tres")

var combo_score := 0
var combo_multiplier := 1.0
var combo_remaining := 0.0
var combo_duration: float:
	get: return rules.combo_seconds
var last_action := ""
var best_combo := 0
## The Developer Tools are on. From here on nothing is written, and turning
## them off brings the save back exactly as it was.
var developer_unlock := false
## On while the Developer Tools play the story on another save. Things are
## earned in it, but nobody ever writes it down.
var rehearsing := false
## A scene is only being shown again. Whatever happens in it does not count.
var still := false:
	set(value):
		still = value
		_follow_mode()
## Nothing is earned and nothing is remembered.
var frozen: bool:
	get: return developer_unlock and (still or not rehearsing)
## Lends every ability, for as long as the Developer Tools are on.
var open_skills := true:
	set(value):
		open_skills = value
		_follow_mode()
## How strong lent magic is: a level of Magic Mastery, or 0 for the highest.
var lent_level := 0:
	set(value):
		lent_level = value
		_follow_mode()
## What the Developer Tools add to an attribute: a factor for each.
var boosts := {}
var collected: Dictionary = {}
## Finished Dawn Isle lessons, and whether Tharser has introduced himself.
var lessons: Dictionary = {}
var met_guide := false
## What the runner found out about the past. Echoes lists the possible entries.
var story: Dictionary = {}
## The phase on the road to the UPPER that the runner has lived through.
var phase := 1
## How often the runner helped to keep Wellspring alive.
var defended := 0
## The mission that comes next, how many were done and the stars they gave.
var mission_level := 1
var missions_done := 0
var mission_stars := 0
## Missions that were left before the end: level to [seed, kit], so Tharser can
## send the runner back to exactly the same one.
var unfinished: Dictionary = {}
## The Center: the last wave cleared in the best run, how many runs there were,
## how many fell to this runner, and the weapon they carry.
var war_best := 0
var war_runs := 0
var war_kills := 0
var weapon := ""
## Islands the runner has stood on.
var visited: Dictionary = {}
## Tips the runner no longer needs. FieldHints lists them.
var hints: Dictionary = {}
## Magic has its own levels. Only the save is shared.
var magic := MagicMastery.new()
## The story so far. See Chronicle.
var chronicle := Chronicle.new()

var _player: SunskipRunner
var _path := ""
var _stats: Dictionary = {}
var _unlocked: Dictionary = {}
var _records: Dictionary = {}
var _dirty_since := -1.0
var _clock := 0.0
var _last_position := Vector3.ZERO
var _distance := 0.0
var _streak := 0.0
var _jump: Dictionary = {}
var _slide: Dictionary = {}
var _impulses: Dictionary = {}
var _variety: Dictionary = {}
var _recent_cells: Dictionary = {}
var _last_event: Dictionary = {}
var _last_rewarded_trial: Dictionary = {}
## The save as it was when the Developer Tools came on.
var _own := {}

func configure(player: SunskipRunner, save_file := DEFAULT_SAVE) -> void:
	_player = player
	_path = save_file
	_last_position = player.global_position
	_load()
	magic.changed.connect(_schedule_save)
	chronicle.changed.connect(_schedule_save)
	_player.jumped.connect(_on_jump)
	_player.touched_down.connect(_on_touchdown)
	_player.slide_started.connect(_on_slide_start)
	_player.slide_ended.connect(_on_slide_end)
	_player.parkour_action.connect(_on_ability)
	_player.repositioned.connect(_on_reposition)

func attribute(id: String) -> Dictionary:
	if not rules.stats.has(id):
		return {}
	var definition: Dictionary = rules.stats[id]
	var current: Dictionary = _stats.get(id, {"level": 1, "xp": 0})
	var level: int = current.level
	var limit: int = definition.max_level
	return {
		"name": definition.name, "level": level, "xp": current.xp,
		"needed": _needed(definition, level) if level < limit else 0,
		"max_level": limit, "base": definition.base, "modifier": definition.modifier
	}

func factor(id: String) -> float:
	var definition: Dictionary = rules.stats.get(id, {})
	if definition.is_empty():
		return 1.0
	var level: int = _stats[id].level if _stats.has(id) else 1
	return float(definition.base) * (1.0 + (level - 1) * float(definition.modifier)) * float(boosts.get(id, 1.0))

func skill_ids() -> Array[String]:
	var result: Array[String] = []
	for id in rules.skills:
		result.append(id)
	return result

func skill_info(id: String) -> Dictionary:
	var result: Dictionary = rules.skills.get(id, {}).duplicate()
	if not result.is_empty():
		result.unlocked = _unlocked.has(id)
	return result

func has_skill(id: String) -> bool:
	return _unlocked.has(id) or lends(id)

## An ability that only the Developer Tools give.
func lends(id: String) -> bool:
	return developer_unlock and (open_skills or still) and rules.skills.has(id) and not _unlocked.has(id)

# --- The Developer Tools ---

func set_developer_mode(enabled: bool) -> void:
	if enabled == developer_unlock:
		return
	if enabled:
		save_now()
		_own = _snapshot()
		developer_unlock = true
	else:
		boosts.clear()
		_put_back()
		developer_unlock = false
		_own = {}
	open_skills = true
	_forget_moves()

## Goes on with another save, in the form that own_save() gives.
func rehearse(state: Dictionary) -> void:
	if not developer_unlock:
		return
	rehearsing = true
	open_skills = false
	_apply_state(state)
	_forget_moves()

func end_rehearsal() -> void:
	if not rehearsing:
		return
	_put_back()
	open_skills = true
	_forget_moves()

## A copy of what is really saved, also halfway through a rehearsal.
func own_save() -> Dictionary:
	return _own.duplicate(true) if developer_unlock else _snapshot()

## A copy of what counts right now.
func present() -> Dictionary:
	return _snapshot()

func _put_back() -> void:
	rehearsing = false
	if _snapshot() != _own:
		_apply_state(_own)

func _follow_mode() -> void:
	magic.practice = frozen
	magic.lent = 0
	if developer_unlock and (open_skills or still):
		magic.lent = lent_level if lent_level > 0 else magic.top()
	chronicle.practice = frozen

func _forget_moves() -> void:
	clear_combo()
	_on_reposition()
	_recent_cells.clear()
	_last_event.clear()
	_last_rewarded_trial.clear()

# --- What the runner earns ---

func collect(id: String, xp := 8) -> bool:
	if frozen or id.is_empty() or collected.has(id):
		return false
	collected[id] = true
	_award("mastery", clampi(xp, 0, 100))
	_schedule_save()
	grown.emit()
	return true

func learn(id: String) -> bool:
	if frozen or id.is_empty() or lessons.has(id):
		return false
	lessons[id] = true
	_schedule_save()
	grown.emit()
	return true

func tutorial_done() -> bool:
	return lessons.size() >= LESSON_COUNT

func meet_guide() -> void:
	if frozen:
		return
	met_guide = true
	_schedule_save()

func visit(island: String) -> void:
	if frozen or visited.has(island) or not IslandAtlas.has(island) or island in [Drift.ID, HomeLayout.ID, NightLayout.ID]:
		return
	visited[island] = true
	_schedule_save()

func know(hint: String) -> void:
	if not frozen and not hints.has(hint):
		hints[hint] = true
		_schedule_save()

func reward(xp: int) -> void:
	_award("mastery", xp)

## How hard weapons hit, compared to what Armory says about them.
func might() -> float:
	return rules.weapon_start + rules.weapon_growth * (int(_stats.mastery.level) - 1)

## Notes something about the past. Returns true the first time.
func remember(id: String) -> bool:
	if frozen or story.has(id) or not Echoes.LIST.has(id):
		return false
	story[id] = true
	_schedule_save()
	grown.emit()
	return true

## One of the Hollow fell to a move of this runner.
func strike() -> void:
	_score_event("strike", _player.global_position, true)

## Wellspring lives, and this runner was there. Returns the Mastery XP.
func defend(level: int) -> int:
	if frozen:
		return 0
	var xp := 80 if defended == 0 else mini(25 + level * 10, 70)
	defended = mini(defended + 1, 9999)
	_award("mastery", xp)
	_award("endurance", xp / 2)
	_schedule_save()
	grown.emit()
	return xp

## This runner went into a mission. It stays theirs until the anchor burns.
func enter_mission(level: int, number: int, kit: int) -> void:
	if level > mission_level or unfinished.get(level) == [number, kit]:
		return
	unfinished.erase(level)
	if unfinished.size() >= UNFINISHED:
		unfinished.erase(unfinished.keys()[0])
	unfinished[level] = [number, kit]
	_schedule_save()

## The anchor of a mission burns. Returns the XP that came with it.
func complete_mission(level: int, stars: int, xp: int) -> int:
	unfinished.erase(level)
	# The road goes on for a developer too, only the rewards stay away.
	if level >= mission_level:
		# One step at a time, also for whoever follows a friend far ahead.
		mission_level = mini(mission_level + 1, 9999)
	if frozen:
		return 0
	missions_done = mini(missions_done + 1, 999999)
	mission_stars = mini(mission_stars + stars, 9999999)
	_award("mastery", xp)
	_award("endurance", xp / 2)
	_award("agility", xp / 2)
	_schedule_save()
	return xp

## A run at The Center is over.
func record_war(cleared: int, kills: int) -> void:
	if frozen:
		return
	war_best = maxi(war_best, mini(cleared, 9999))
	war_runs = mini(war_runs + 1, 999999)
	war_kills = mini(war_kills + kills, 9999999)
	_schedule_save()
	grown.emit()

func best_wave() -> int:
	return war_best

func choose_weapon(id: String) -> void:
	if frozen or weapon == id or not Armory.has(id):
		return
	weapon = id
	_schedule_save()

func medals() -> int:
	return _records.size()

## How much Astral Essence the mark holds, from 0 to 1.
func essence() -> float:
	var mastery: int = _stats.mastery.level
	var top: int = rules.stats.mastery.max_level
	return 0.65 * minf(1.0, collected.size() / float(SUN_COUNT)) + 0.35 * (mastery - 1.0) / (top - 1.0)

func can_ascend() -> bool:
	return not frozen and AstralPath.ready(phase + 1, self)

## Enters the next phase. The abilities that belong to it come right away.
func ascend() -> Array[String]:
	phase += 1
	var gifts: Array[String] = []
	for id: String in AstralPath.info(phase).get("gifts", []):
		if not _unlocked.has(id):
			_unlocked[id] = true
			gifts.append(id)
	_schedule_save()
	grown.emit()
	return gifts

func record(id: String) -> Dictionary:
	return _records.get(id, {}).duplicate()

func finish_challenge(id: String, value: float, rating: String, higher_is_better := false) -> Dictionary:
	if frozen or not MEDALS.has(rating) or rating.is_empty() or not is_finite(value) or value <= 0.0:
		return {"best": false, "xp": 0}
	var previous := record(id)
	var first := previous.is_empty()
	var better := first
	if not first:
		better = value > float(previous.value) if higher_is_better else value < float(previous.value)
	var rank := MEDALS.find(rating)
	var previous_rank := MEDALS.find(str(previous.get("rating", "")))
	var higher_medal := rank > previous_rank
	if better or higher_medal:
		var best_value := value if better else float(previous.value)
		_records[id] = {"value": best_value, "rating": MEDALS[maxi(rank, previous_rank)]}
		_schedule_save()
		grown.emit()

	var xp := 0
	var cooldown_clear := _clock >= float(_last_rewarded_trial.get(id, -1000.0)) + rules.replay_cooldown
	if first:
		xp = rules.first_clear_xp + int(rules.medal_xp.get(rating, 0))
	elif higher_medal:
		xp = int(rules.medal_xp.get(rating, 0)) - int(rules.medal_xp.get(previous.rating, 0)) + rules.new_best_xp
	elif better and cooldown_clear and absf(value - float(previous.value)) >= (15.0 if higher_is_better else 0.5):
		xp = rules.new_best_xp
	if xp > 0:
		_last_rewarded_trial[id] = _clock
		_award("mastery", xp)
		for stat: String in rules.challenge_attributes.get(id, []):
			_award(stat, maxi(3, xp / 3))
	return {"best": better, "xp": xp}

func clear_combo() -> void:
	combo_score = 0
	combo_multiplier = 1.0
	combo_remaining = 0.0
	last_action = ""
	_variety.clear()

func save_now() -> bool:
	if developer_unlock or _path.is_empty() or (_dirty_since < 0.0 and FileAccess.file_exists(_path)):
		return true
	return _write_state()

func reset_progress() -> bool:
	end_rehearsal()
	var previous := _snapshot()
	var previous_dirty := _dirty_since
	_apply_state({})
	_forget_moves()
	if _write_state():
		_own = _snapshot() if developer_unlock else {}
		return true
	_apply_state(previous)
	_dirty_since = previous_dirty
	return false

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_clock += delta
	var at := _player.global_position
	var planar_step := Vector2(at.x - _last_position.x, at.z - _last_position.z).length()
	_last_position = at
	if planar_step > 1.7:
		_on_reposition()
	elif _player.form != null:
		# Flying is no parkour, and neither is the jump it began with.
		_jump.clear()
		_impulses.clear()
	else:
		_validate_impulses(at)
		_update_training(delta, planar_step, at)
	if combo_remaining > 0.0:
		combo_remaining = maxf(0.0, combo_remaining - delta)
		if combo_remaining <= 0.0:
			_finish_combo()
	if not developer_unlock and _dirty_since >= 0.0 and _clock - _dirty_since >= 1.4:
		if not save_now():
			_dirty_since = _clock + 8.0

func _update_training(delta: float, step: float, at: Vector3) -> void:
	if frozen or not _player.is_on_floor():
		_streak = maxf(0.0, _streak - delta * 2.0)
		return
	if step / maxf(delta, 0.001) < rules.running_speed:
		_streak = maxf(0.0, _streak - delta * 3.0)
		return
	var sprint := _player.sprinting
	_distance += step * (1.38 if sprint else 1.0)
	if _distance >= rules.distance_interval:
		_distance -= rules.distance_interval
		var scaled := _repetition("travel", at)
		_award("speed", roundi((7 if sprint else 4) * scaled))
	if sprint:
		_streak += delta
		if _streak >= rules.sustained_seconds:
			_streak = 0.0
			_award("endurance", roundi(9 * _repetition("endurance", at)))
	else:
		_streak = maxf(0.0, _streak - delta)

func _on_jump() -> void:
	_jump = {"origin": _player.global_position, "pace": _player.last_takeoff_speed}

func _on_touchdown(impact: float) -> void:
	if impact >= rules.failed_impact:
		clear_combo()
		_jump.clear()
		_impulses.clear()
		return
	if _jump.is_empty():
		return
	var at := _player.global_position
	var origin: Vector3 = _jump.origin
	var distance := Vector2(at.x - origin.x, at.z - origin.z).length()
	if distance >= rules.jump_distance:
		var sprint := float(_jump.pace) >= _player.tuning.sprint_speed * 0.74
		_score_event("sprint_jump" if sprint else "jump", at)
		if at.y - origin.y >= rules.platform_rise:
			_score_event("landing", at)
	_jump.clear()

func _on_slide_start() -> void:
	_slide = {"origin": _player.global_position}

func _on_slide_end() -> void:
	if not _slide.is_empty():
		var origin: Vector3 = _slide.origin
		var at := _player.global_position
		if Vector2(at.x - origin.x, at.z - origin.z).length() >= rules.slide_distance:
			_score_event("slide", at)
	_slide.clear()

func _on_ability(id: String) -> void:
	if id in ["dash", "wall_jump", "double_jump"]:
		_impulses[id] = {"origin": _player.global_position, "until": _clock + 0.85}
	else:
		_score_event(id, _player.global_position)

func _validate_impulses(at: Vector3) -> void:
	for id: String in _impulses.keys():
		var pending: Dictionary = _impulses[id]
		var origin: Vector3 = pending.origin
		var travel := at - origin
		var distance := Vector2(travel.x, travel.z).length()
		if id == "double_jump":
			distance = maxf(distance, travel.y)
		if distance >= rules.impulse_distance:
			_score_event(id, at)
			_impulses.erase(id)
		elif _clock > float(pending.until):
			_impulses.erase(id)

func _on_reposition() -> void:
	clear_combo()
	_jump.clear()
	_slide.clear()
	_impulses.clear()
	_distance = 0.0
	_streak = 0.0
	if is_instance_valid(_player):
		_last_position = _player.global_position

func _score_event(id: String, at: Vector3, always_new := false) -> void:
	if not rules.points.has(id):
		return
	if _clock < float(_last_event.get(id, -1000.0)) + (0.0 if always_new else rules.action_cooldown):
		return
	_last_event[id] = _clock
	var scale := 1.0 if always_new else _repetition(id, at)
	if scale <= 0.0:
		return
	_variety[id] = true
	combo_multiplier = minf(rules.maximum_multiplier, 1.0 + (_variety.size() - 1) * rules.variety_bonus)
	var points := roundi(float(rules.points[id]) * combo_multiplier * scale)
	combo_score += points
	combo_remaining = combo_duration
	last_action = ACTION_LABELS[id]
	for stat: String in ACTION_TRAINING[id]:
		_award(stat, maxi(1, roundi(float(rules.points[id]) * 0.13 * scale)))
	action_scored.emit(id, points)

func _repetition(id: String, at: Vector3) -> float:
	var cell := "%s/%d/%d" % [id, floori(at.x / rules.repetition_cell), floori(at.z / rules.repetition_cell)]
	var history: Array = _recent_cells.get(cell, [])
	while not history.is_empty() and _clock - float(history[0]) > rules.repetition_seconds:
		history.pop_front()
	var count := history.size()
	if count >= rules.repetition_weights.size():
		return 0.0
	history.append(_clock)
	_recent_cells[cell] = history
	return rules.repetition_weights[count]

func _finish_combo() -> void:
	var score := combo_score
	var variety := _variety.size()
	clear_combo()
	if score <= 0 or variety < 2:
		return
	var xp := 0 if frozen else roundi(score * rules.mastery_per_point) + variety * 2
	if not frozen:
		if score > best_combo:
			best_combo = score
			_schedule_save()
		_award("mastery", xp)
	combo_finished.emit(score, xp)

func _needed(definition: Dictionary, level: int) -> int:
	return maxi(1, int(definition.xp) + int(definition.step) * (level - 1))

func _award(id: String, amount: int) -> void:
	if frozen or amount <= 0 or not rules.stats.has(id):
		return
	var definition: Dictionary = rules.stats[id]
	var current: Dictionary = _stats[id]
	if int(current.level) >= int(definition.max_level):
		return
	current.xp += amount
	var gained_levels: Array[int] = []
	while current.level < definition.max_level:
		var required := _needed(definition, current.level)
		if current.xp < required:
			break
		current.xp -= required
		current.level += 1
		gained_levels.append(current.level)
	if current.level >= definition.max_level:
		current.xp = 0
	_schedule_save()
	xp_gained.emit(id, amount)
	for level in gained_levels:
		level_up.emit(id, level)
	if id == "mastery":
		_update_unlocks(true)
		if not gained_levels.is_empty():
			grown.emit()

func _update_unlocks(announce: bool) -> void:
	for id: String in skill_ids():
		var definition: Dictionary = rules.skills[id]
		var requirement := str(definition.requires)
		# What comes with a phase cannot be trained for.
		if _unlocked.has(id) or not definition.has("mastery") or _stats.mastery.level < definition.mastery:
			continue
		if not requirement.is_empty() and not _unlocked.has(requirement):
			continue
		_unlocked[id] = true
		if announce:
			ability_unlocked.emit(id)

func _schedule_save() -> void:
	if _dirty_since < 0.0:
		_dirty_since = _clock

func _snapshot() -> Dictionary:
	return {
		"version": VERSION, "stats": _stats.duplicate(true), "unlocked": _unlocked.keys(),
		"best_combo": best_combo, "collected": collected.keys(), "records": _records.duplicate(true),
		"lessons": lessons.keys(), "met_guide": met_guide, "story": story.keys(), "phase": phase,
		"missions": {"level": mission_level, "done": missions_done, "stars": mission_stars,
			"unfinished": unfinished.keys().map(func(level: int) -> Array: return [level] + unfinished[level])},
		"center": {"best": war_best, "runs": war_runs, "kills": war_kills, "weapon": weapon},
		"defended": defended, "visited": visited.keys(), "hints": hints.keys(),
		"magic": magic.snapshot(), "chronicle": chronicle.snapshot()
	}

func _write_state() -> bool:
	var result: Error = STORE.write(_path, JSON.stringify(_snapshot(), "\t"), _valid_save)
	if result != OK:
		save_failed.emit("Progress could not be saved. " + error_string(result))
		return false
	_dirty_since = -1.0
	return true

func _load() -> void:
	var contents: String = STORE.read(_path, _valid_save)
	_apply_state({} if contents.is_empty() else JSON.parse_string(contents))
	_dirty_since = -1.0

func _valid_save(contents: String) -> bool:
	var parsed: Variant = JSON.parse_string(contents)
	return parsed is Dictionary and parsed.get("version") == VERSION

func _apply_state(state: Dictionary) -> void:
	_stats.clear()
	var saved_stats: Dictionary = _dictionary(state.get("stats"))
	for id: String in rules.stats:
		var definition: Dictionary = rules.stats[id]
		var saved: Dictionary = _dictionary(saved_stats.get(id))
		var level := _safe_int(saved.get("level"), 1, definition.max_level)
		var maximum_xp := _needed(definition, level) - 1 if level < int(definition.max_level) else 0
		_stats[id] = {"level": level, "xp": _safe_int(saved.get("xp"), 0, maximum_xp)}

	best_combo = _safe_int(state.get("best_combo"), 0, 10000000)
	collected.clear()
	var saved_collectibles: Variant = state.get("collected")
	if saved_collectibles is Array:
		for id: Variant in saved_collectibles:
			if id is String and id.length() <= 80 and not id.is_empty():
				collected[id] = true

	# Older saves have no lessons. They simply start with an open tutorial.
	lessons.clear()
	var saved_lessons: Variant = state.get("lessons")
	if saved_lessons is Array:
		for id: Variant in saved_lessons:
			if id is String and TutorialJourney.LESSONS.has(id):
				lessons[id] = true
	met_guide = state.get("met_guide") == true

	# Saves from before the mark start as The Chosen. What they already earned
	# counts, so the first phases follow within a moment.
	phase = _safe_int(state.get("phase"), 1, AstralPath.PHASES.size())
	defended = _safe_int(state.get("defended"), 0, 9999)
	var missions := _dictionary(state.get("missions"))
	mission_level = _safe_int(missions.get("level"), 1, 9999)
	missions_done = _safe_int(missions.get("done"), 0, 999999)
	mission_stars = _safe_int(missions.get("stars"), 0, 9999999)
	unfinished.clear()
	var left: Variant = missions.get("unfinished")
	if left is Array:
		for entry: Variant in left.slice(0, UNFINISHED):
			if entry is Array and entry.size() == 3:
				unfinished[_safe_int(entry[0], 1, mission_level)] = [_safe_int(entry[1], 0, 0xffffffff), _safe_int(entry[2], 0, MissionPlan.Kit.size() - 1)]
	var war := _dictionary(state.get("center"))
	war_best = _safe_int(war.get("best"), 0, 9999)
	war_runs = _safe_int(war.get("runs"), 0, 999999)
	war_kills = _safe_int(war.get("kills"), 0, 9999999)
	weapon = str(war.get("weapon", "")) if Armory.has(str(war.get("weapon", ""))) else ""
	story.clear()
	var saved_story: Variant = state.get("story")
	if saved_story is Array:
		for id: Variant in saved_story:
			if id is String and Echoes.LIST.has(id):
				story[id] = true

	visited.clear()
	var saved_places: Variant = state.get("visited")
	if saved_places is Array:
		for id: Variant in saved_places:
			if id is String and IslandAtlas.has(id):
				visited[id] = true

	hints.clear()
	var saved_hints: Variant = state.get("hints")
	if saved_hints is Array:
		for id: Variant in saved_hints:
			if id is String and id.length() <= 40:
				hints[id] = true

	magic.restore(_dictionary(state.get("magic")))
	chronicle.restore(_dictionary(state.get("chronicle")), missions_done)

	_records.clear()
	var saved_trials := _dictionary(state.get("records"))
	for id: Variant in saved_trials:
		if not id is String:
			continue
		var result := _dictionary(saved_trials[id])
		var value: Variant = result.get("value", 0.0)
		var rating := str(result.get("rating", ""))
		if (value is float or value is int) and is_finite(float(value)) and float(value) > 0.0 and MEDALS.find(rating) > 0:
			_records[id] = {"value": float(value), "rating": rating}

	_unlocked.clear()
	_update_unlocks(false)
	var saved_skills: Variant = state.get("unlocked")
	if saved_skills is Array:
		for id: Variant in saved_skills:
			if id is String and rules.skills.has(id):
				_unlocked[id] = true
	_update_unlocks(false)
	if not state.has("hints") and _has_history():
		_skip_basics()

## Nothing has happened yet: the story still has to begin.
func is_fresh() -> bool:
	return not frozen and not chronicle.has("home") and not _has_history()

## Whoever has awakened magic can face the Hollow. So can whoever already did.
func can_fight() -> bool:
	return frozen or magic.awakened or defended > 0 or missions_done > 0 or mission_level > 1 or not unfinished.is_empty()

func _has_history() -> bool:
	# Whoever only fought at The Center has not begun the story yet.
	return met_guide or not collected.is_empty() or not lessons.is_empty() or war_runs == 0 and weapon.is_empty() and (_stats.mastery.level > 1 or _stats.speed.level > 1)

## Saves from before the tips belong to somebody who can already run.
func _skip_basics() -> void:
	for id: String in FieldHints.BASICS:
		hints[id] = true
	for id: String in FieldHints.ABILITIES:
		if _unlocked.has(FieldHints.ABILITIES[id]):
			hints[id] = true

func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

func _safe_int(value: Variant, lower: int, upper: int) -> int:
	if not (value is int or value is float) or not is_finite(float(value)):
		return lower
	return int(clampf(float(value), lower, upper))
