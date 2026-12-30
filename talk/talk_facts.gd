class_name TalkFacts
extends RefCounted
## What people in a conversation can know about the runner: whether something
## has happened, and the words that stand between braces in their answers.

## Who waits for the runner at a place of the story.
const WAITING := {"guide": "Tharser", "owen": "Owen", "arch": "Owen", "gate_owen": "Owen", "plaza": "Owen", "wizard": "The wizard"}

static func known(progress: ParkourProgress, truth: TruthJourney, life: VillageLife) -> Dictionary:
	var magic := progress.magic
	return {
		"told": truth.has.bind("vi_told"),
		"kept": func() -> bool: return truth.has("vi_kept") and not truth.has("vi_told"),
		"free": truth.is_over,
		"lantern": truth.has.bind("vi_lantern"),
		"seen": truth.has.bind("vi_seen"),
		"list": truth.has.bind("vi_tharser"),
		"anchor": func() -> bool: return progress.story.has("anchor"),
		"gate": func() -> bool: return progress.story.has("tharser_gate"),
		"birds": func() -> bool: return progress.story.has("owen_birds"),
		"defended": func() -> bool: return progress.defended > 0,
		"mission": func() -> bool: return progress.missions_done > 0,
		"herald": func() -> bool: return progress.chronicle.has("herald"),
		"sent": func() -> bool: return progress.chronicle.has("sent") or magic.rift_open or magic.awakened,
		"pieces": func() -> bool: return progress.chronicle.has("pieces"),
		"crystal": func() -> bool: return progress.war_runs > 0 or progress.hints.has("center_told"),
		"war": func() -> bool: return progress.best_wave() > 0,
		"magic": func() -> bool: return magic.awakened,
		"form": func() -> bool: return magic.owns(AstralForm.ID),
		"dash": progress.has_skill.bind("ground_dash"),
		"double": progress.has_skill.bind("double_jump"),
		"walls": progress.has_skill.bind("wall_run"),
		"phase2": func() -> bool: return progress.phase >= 2,
		"phase3": func() -> bool: return progress.phase >= 3,
		"dark": life.is_dark
	}

static func blanks(progress: ParkourProgress, guide: StoryGuide) -> Dictionary:
	return {
		"step": func() -> String: return guide.words,
		"tip": func() -> String: return guide.tip if not guide.tip.is_empty() else "You will know it when you see it",
		"suns": func() -> int: return progress.collected.size(),
		"missions": func() -> int: return progress.missions_done,
		"wave": progress.best_wave,
		"phase": func() -> int: return progress.phase
	}

## Who the next step of the story leads to, or "".
static func awaited(guide: StoryGuide) -> String:
	return WAITING.get(guide.step.place, "") if guide.step != null else ""
