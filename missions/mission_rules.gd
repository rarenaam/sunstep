class_name MissionRules
extends Resource
## How missions grow. Every number that makes them longer, harder or more
## rewarding is here, next to nothing else (see resources/mission_rules.tres).

@export_group("Size")
## Pieces of land in the first mission, how many come with each level, and the
## most there can be.
@export var first_isles := 3.0
@export var isles_per_level := 0.4
@export var most_isles := 10
## From these levels on there is one more obstacle between two pieces of land.
@export var longer_from: Array[int] = [6, 16, 30, 50]

@export_group("Difficulty")
## Levels it takes until about two thirds of the way to the hardest is done.
@export var ease_levels := 9.0
## Share of the longest possible jump that a gap asks for, at first and at last.
@export var gap_share := Vector2(0.44, 0.80)
@export var stone_size := Vector2(2.5, 1.3)
@export var beam_width := Vector2(0.95, 0.56)
## Seconds before a loose stone falls.
@export var crumble := Vector2(1.10, 0.55)

@export_group("The Hollow")
@export var hollow_from := 2
## Every so many missions a Herald waits at the end.
@export var herald_every := 5
## How many each dark crystal keeps around it, at first, per level and at most.
@export var guards := 1.0
@export var guards_per_level := 0.22
@export var most_guards := 5
@export var most_crystals := 14

@export_group("Reward")
@export var base_xp := 40
@export var xp_per_level := 8
@export var most_xp := 200
## For every star after the first one.
@export var star_share := 0.25
## A mission of a lower level than your own pays this part.
@export var easier_share := 0.4

@export_group("Help")
## After this many falls from the same place Tharser opens a rift ahead.
@export var patience := 4

## From 0 for something gentle to 1 for as hard as it gets.
func hardness(level: int) -> float:
	return 1.0 - exp(-(level - 1) / ease_levels)

func isles(level: int) -> int:
	return mini(most_isles, int(first_isles + isles_per_level * (level - 1)))

func obstacles(level: int) -> int:
	var count := 1
	for from in longer_from:
		count += int(level >= from)
	return count

func guards_at(level: int) -> int:
	return mini(most_guards, int(guards + guards_per_level * (level - 1)))

func xp(level: int, stars: int, own_level: int) -> int:
	var whole := mini(most_xp, base_xp + xp_per_level * (level - 1)) * (1.0 + star_share * (stars - 1))
	return roundi(whole * (easier_share if level < own_level else 1.0))
