class_name MissionDesk
extends Node
## What Tharser says about missions, and what an anchor answers when somebody
## touches it.

const LANDS := {
	"meadow": "a green meadow", "autumn": "a wood where it is always autumn", "pines": "a cold pine wood",
	"blossom": "an orchard in blossom", "dusk": "a land where the sun has just gone down"
}
const GOAL := MissionPlan.Goal

var _missions: MissionRun
var _journey: TutorialJourney
var _progress: ParkourProgress
var _hud: GameHUD
var _level := 1
var _wait := 0.0

func setup(missions: MissionRun, journey: TutorialJourney, progress: ParkourProgress, hud: GameHUD) -> void:
	_missions = missions
	_journey = journey
	_progress = progress
	_hud = hud
	journey.desk = self
	missions.ended.connect(func(_result: MissionRun.Result) -> void: _wait = 2.6)

## Tharser only sends somebody out who has learned how to move, and who has
## something to end the Hollow with. Following friends is always possible.
func is_open() -> bool:
	return _progress.developer_unlock or _progress.tutorial_done() and (_progress.can_fight() or _missions.can_follow())

func ask() -> void:
	if _missions.can_follow():
		_say("Your friends are out there already, in %s. Mission %d. Go, before they have all the fun." % [LANDS[_missions.plan.land], _missions.plan.level],
			[["Take me to them", _follow], ["Not now", _hud.close_dialogue]])
	elif not _progress.hints.has("drift_told"):
		_progress.know("drift_told")
		_say("There are places no map shows. When the Hollow drink a world dry, the pieces do not vanish. They drift.\n\nMy rift can reach them, and no two are ever the same. Every one of them has an anchor at its far end. Light it, and that piece is safe.",
			[["Show me one", _offer_own], ["What will I find there?", tell_drift], ["Not now", _hud.close_dialogue]])
	else:
		_offer_own()

func tell_drift() -> void:
	_say("Broken bridges, loose stones, and sometimes the ones who broke it. Fall, and I catch you. Get stuck, and I carry you across.\n\nI start you close by. Every mission you finish lets me reach further out. It gets bigger there, and it does not get kinder. I have never found the end of it.",
		[["Show me one", _offer_own], ["Not now", _hud.close_dialogue]])

func _offer_own() -> void:
	_level = _missions.own_level()
	_offer()

## Whoever did not make it gets the same mission again.
func _offer() -> void:
	_show_offer(_missions.prepare_again(_level))

func _another() -> void:
	_show_offer(_missions.prepare(_level))

func _lighter() -> void:
	_level = maxi(1, _level - maxi(1, _level / 5))
	_offer()

func _show_offer(plan: MissionPlan) -> void:
	var again := _missions.is_known(plan)
	var words := "Mission %d is still there, just as you left it. " if again else "Mission %d. "
	words = (words + "I see %s, in %s pieces, about %d meters from end to end.\n\n") % [plan.level, LANDS[plan.land],
		MissionPanel.NUMBERS[plan.isles.size()].to_lower(), roundi(plan.length() / 10.0) * 10]
	match plan.goal:
		GOAL.CROSSING:
			words += "Nothing holds the anchor down. It is only a long way to it." if plan.crystals.is_empty() else "The way to the anchor is free, if you are quick. The Hollow are there, but you do not have to stop for them."
		GOAL.CLEANSING:
			words += "%s the anchor down. Break %s, then light it." % [MissionPanel.count(plan.crystals.size(), "dark crystal holds", "dark crystals hold"), "it" if plan.crystals.size() == 1 else "all of them"]
		GOAL.HERALD:
			words += "And I see a Herald. It sits on the anchor and drinks. Wait until it charges, then hit it while it is out of breath."
	var choices := [["Try it again" if again else "Open the rift", _begin], ["Look for another one", _another]]
	if _level > 1:
		choices.append(["Something lighter", _lighter])
	if _level < _missions.own_level():
		choices.append(["My own level", _offer_own])
	choices.append(["Not now", _hud.close_dialogue])
	_say(words, choices)

func _begin() -> void:
	# The dialogue goes away first: leaving it drops whatever is still on offer.
	_missions.begin()
	_hud.close_dialogue()

func _follow() -> void:
	_hud.close_dialogue()
	_missions.go()

func _say(text: String, choices: Array) -> void:
	if _hud.page == "dialogue":
		_hud.play_voice(GameHUD.REPLY)
	_hud.show_dialogue(_journey.guide.target, text, choices)

# --- At the anchor ---

## Returns true when a page opened.
func touch_anchor() -> bool:
	if _missions.stage == MissionRun.Stage.LIT:
		_show_result()
		return true
	if _missions.ready():
		_missions.touch()
	elif _missions.plan.goal == GOAL.HERALD:
		_hud.notify("Not while the Herald sits on it", DefensePanel.DARK, 3)
	else:
		_hud.notify("%s it down" % MissionPanel.count(_missions.crystals_left(), "dark crystal still holds", "dark crystals still hold"), DefensePanel.DARK, 3)
	return false

func _process(delta: float) -> void:
	if _wait <= 0.0:
		return
	_wait -= delta
	if _wait <= 0.0 and _missions.inside and _missions.stage == MissionRun.Stage.LIT and _hud.page.is_empty() \
			and _missions.world.anchor.global_position.distance_to(_missions._runner.global_position) < 12.0:
		opened.emit()
		_show_result()

## The result comes up by itself.
signal opened

func _show_result() -> void:
	var result := _missions.result
	var target := _missions.world.anchor.target
	target.title = "Mission %d  ·  %s" % [_missions.plan.level, _missions.plan.title]
	target.speaker = "The anchor burns"
	var next := _missions.own_level()
	var words := "The ring opens onto the next piece of the Drift."
	if result != null:
		var stars: String = ["", "One star of three.", "Two stars of three.", "Three stars. Nothing more to ask."][result.stars]
		var slips := result.falls + result.hits
		words = "%s\n\nTime %s.  Under %s counts as fast.\n%s.  Up to %d still counts as clean." % [stars,
			MissionPanel.clock(result.seconds), MissionPanel.clock(result.par),
			"No falls, no hits" if slips == 0 else MissionPanel.count(slips, "fall or hit", "falls and hits"), _missions.clean_limit()]
		words += "\n\nThe anchor remembers %s. This piece finds its way home now." % LandMemory.of(_missions.plan)
		if result.rose:
			words += " Tharser can reach further: mission %d is waiting." % next
	_hud.show_dialogue(target, words, [["On to mission %d" % next, _next.bind(next)], ["Back to Tharser", _home], ["Look around first", _hud.close_dialogue]])

func _next(at_level: int) -> void:
	_missions.prepare_again(at_level)
	_missions.begin()
	_hud.close_dialogue()

func _home() -> void:
	_hud.close_dialogue()
	_missions.leave()
