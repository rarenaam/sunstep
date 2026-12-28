class_name AstralPath
extends RefCounted
## The road from chosen to god, in seven phases. Every phase asks for Astral
## Essence, parkour and a piece of the story, and gives the mark a new shape.

const PHASES := [
	{"name": "The Chosen", "form": "Dormant",
		"text": "You were born with a blue light in your neck. No doctor could ever tell you what it is."},
	{"name": "The Awakened", "form": "Awakened", "gifts": ["ground_dash", "double_jump"],
		"text": "You use Astral Essence on purpose now, and the mark answers every move that asks for it."},
	{"name": "Astral Initiate", "form": "Awakened", "gifts": ["wall_jump", "wall_run", "air_dash"],
		"text": "The laws of the world begin to give way around you."},
	{"name": "Astral Guardian", "form": "Awakened", "gifts": ["levitation"],
		"text": "The UPPER see you as a protector of living worlds."},
	{"name": "The Ascended", "form": "Ascended", "text": "You leave part of your mortal limits behind."},
	{"name": "Demigod", "form": "Ascended", "text": "You travel between worlds on your own."},
	{"name": "Divine Ascension", "form": "Divine", "text": "You are one of the UPPER."}
]
const FORMS := {"Dormant": 1, "Awakened": 2, "Ascended": 5, "Divine": 7}
## Size of the dot, then how far the ring, the four points and the star have come.
const LOOKS := [
	[0.42, 0.0, 0.0, 0.0], [0.30, 1.0, 0.0, 0.0], [0.31, 1.0, 0.36, 0.0], [0.32, 1.0, 0.66, 0.0],
	[0.34, 1.0, 1.0, 0.0], [0.35, 1.0, 1.0, 0.35], [0.37, 1.0, 0.0, 1.0]
]

static func info(phase: int) -> Dictionary:
	return PHASES[clampi(phase, 1, PHASES.size()) - 1]

static func numeral(phase: int) -> String:
	return ["I", "II", "III", "IV", "V", "VI", "VII"][clampi(phase, 1, 7) - 1]

## What a phase asks for: a description, how much there is and how much it takes.
## Phases of later chapters have no steps yet.
static func steps(phase: int, progress: ParkourProgress) -> Array:
	match phase:
		2:
			return [["Trail Suns", progress.collected.size(), 3],
				["Tharser's lessons on Dawn Isle", progress.lessons.size(), ParkourProgress.LESSON_COUNT]]
		3:
			return [["Trail Suns", progress.collected.size(), 10],
				["Medals in different trials", progress.medals(), 2],
				["Follow the old route north of the tarn", int(progress.story.has("anchor")), 1]]
		4:
			return [["Trail Suns", progress.collected.size(), 14],
				["Medals in different trials", progress.medals(), 3],
				["Keep Wellspring alive", mini(progress.defended, 1), 1]]
	return []

static func ready(phase: int, progress: ParkourProgress) -> bool:
	var asked := steps(phase, progress)
	return not asked.is_empty() and asked.all(func(step: Array) -> bool: return step[1] >= step[2])

static func paint(finish: ShaderMaterial, phase: int) -> void:
	var look: Array = LOOKS[clampi(phase, 1, LOOKS.size()) - 1]
	finish.set_shader_parameter("dot_size", look[0])
	finish.set_shader_parameter("ring", look[1])
	finish.set_shader_parameter("points", look[2])
	finish.set_shader_parameter("star", look[3])
