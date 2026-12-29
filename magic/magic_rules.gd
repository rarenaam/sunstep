class_name MagicRules
extends Resource
## The numbers behind Magic Mastery, and the list of all abilities.

@export var abilities: Array[MagicAbility] = []

@export_group("Levels")
## The highest level for now. Raise it when later abilities need more.
@export_range(1, 99) var top_level := 10
## XP from level 1 to 2, and how much more every next level takes.
@export var first_step := 60
@export var step_growth := 45

@export_group("Experience")
## What a hit in combat is worth. One event never pays twice.
@export var rewards := {"leech": 12, "gazer": 16, "herald_hit": 15, "herald": 60, "crystal": 22}

@export_group("Energy")
@export var energy := 100.0
## Per second, once the last cast is this many seconds ago.
@export var recovery := 17.0
@export var recovery_delay := 0.7

func needed(level: int) -> int:
	return first_step + step_growth * (level - 1)

func find(id: String) -> MagicAbility:
	for ability in abilities:
		if ability.id == id:
			return ability
	return null

## The ability that gets its wide reach at this level, or null.
func growth_at(level: int) -> MagicAbility:
	for ability in abilities:
		if ability.area_level == level and level > 0:
			return ability
	return null

## The ability that comes with a level, or null while a level is still free.
func reward_at(level: int) -> MagicAbility:
	for ability in abilities:
		if not ability.from_awakening and ability.mastery_level == level:
			return ability
	return null
