class_name ParkourProgressRules
extends Resource
## Tunable progression rules. Base and per-level modifiers are dimensionless
## multipliers on the runner's movement and stamina tuning.

@export_group("Training")
@export var stats := {
	"speed": {"name": "Speed", "max_level": 12, "base": 1.0, "modifier": 0.012, "xp": 90, "step": 27},
	"jump_power": {"name": "Jump Power", "max_level": 12, "base": 1.0, "modifier": 0.009, "xp": 73, "step": 21},
	"agility": {"name": "Agility", "max_level": 12, "base": 1.0, "modifier": 0.020, "xp": 78, "step": 22},
	"endurance": {"name": "Endurance", "max_level": 12, "base": 1.0, "modifier": 0.030, "xp": 76, "step": 22},
	"mastery": {"name": "Parkour Mastery", "max_level": 12, "base": 1.0, "modifier": 0.0, "xp": 110, "step": 38}
}

@export var skills := {
	"ground_dash": {
		"name": "Ground Dash", "mastery": 2, "requires": "",
		"description": "Burst forward on the ground.",
		"tutorial": "Tap Q while running to burst in your current direction."
	},
	"double_jump": {
		"name": "Double Jump", "mastery": 3, "requires": "",
		"description": "Take one extra jump before landing.",
		"tutorial": "Tap Space again near the top of a jump to reach a high platform."
	},
	"recovery": {
		"name": "Stamina Recovery", "mastery": 4, "requires": "",
		"description": "Recover stamina 25% faster.",
		"tutorial": "Release Shift on short turns to catch your breath."
	},
	"wall_jump": {
		"name": "Wall Jump", "mastery": 5, "requires": "double_jump",
		"description": "Kick away from a nearby wall.",
		"tutorial": "Jump close to a flat wall, then press Space to push off."
	},
	"efficiency": {
		"name": "Sprint Efficiency", "mastery": 6, "requires": "recovery",
		"description": "Spend 20% less stamina sprinting.",
		"tutorial": "Hold Shift across longer stretches of the river path."
	},
	"wall_run": {
		"name": "Wall Run", "mastery": 7, "requires": "wall_jump",
		"description": "Run along a wall using stamina.",
		"tutorial": "Hold Shift and jump alongside a wall. Use Space to spring away."
	},
	"air_dash": {
		"name": "Air Dash", "mastery": 8, "requires": "ground_dash",
		"description": "Dash in midair to bridge gaps.",
		"tutorial": "Jump toward a far roof and press Q to extend your reach."
	},
	"levitation": {
		"name": "Levitation", "phase": 4, "requires": "",
		"description": "Let the air carry you for a moment.",
		"tutorial": "Hold Space while you fall. The mark carries you for a second and a half."
	}
}

## How hard weapons hit at the first level of Parkour Mastery, and what every
## level after it adds.
@export_range(0.1, 3.0) var weapon_start := 0.9
@export_range(0.0, 0.5) var weapon_growth := 0.025

@export_group("Activity validation")
@export_range(0.1, 5.0) var jump_distance := 1.90
@export_range(0.1, 6.0) var slide_distance := 2.45
@export_range(0.1, 4.0) var impulse_distance := 1.2
@export_range(0.0, 3.0) var action_cooldown := 0.48
@export_range(0.1, 2.0) var platform_rise := 0.22
@export_range(1.0, 15.0) var running_speed := 4.1
@export_range(2.0, 50.0) var distance_interval := 12.0
@export_range(0.5, 6.0) var sustained_seconds := 2.4
@export_range(1.0, 20.0) var repetition_cell := 6.0
@export_range(1.0, 300.0) var repetition_seconds := 70.0
@export var repetition_weights := PackedFloat32Array([1.0, 0.52, 0.22])
@export_range(1.0, 90.0) var replay_cooldown := 14.0

@export_group("Combo")
@export_range(1.0, 8.0) var combo_seconds := 3.8
@export_range(0.0, 1.0) var variety_bonus := 0.25
@export_range(1.0, 6.0) var maximum_multiplier := 2.5
@export_range(5.0, 30.0) var failed_impact := 14.0
@export_range(0.01, 0.50) var mastery_per_point := 0.10
@export var points := {
	"jump": 35, "sprint_jump": 68, "slide": 55, "vault": 80, "mantle": 94,
	"wall_run": 115, "wall_jump": 95, "double_jump": 65, "dash": 52, "landing": 55,
	"strike": 14
}
@export_group("Rewards")
@export var medal_xp := {"bronze": 10, "silver": 20, "gold": 32}
@export var first_clear_xp := 35
@export var new_best_xp := 12
@export var challenge_attributes := {
	"speed": ["speed", "endurance"],
	"precision": ["jump_power", "agility"],
	"freestyle": ["agility", "jump_power"]
}
