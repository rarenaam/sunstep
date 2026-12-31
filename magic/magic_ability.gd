class_name MagicAbility
extends Resource
## One magical ability. Everything about it lives in its own .tres file, and
## MagicRules lists those files. A new ability needs one file, one line there,
## and a scene to cast. Nothing in the Mastery system has to change.

@export var id := ""
@export var title := ""
@export_multiline var description := ""
## The sign on the button: a cell of assets/textures/runes.png.
@export var emblem: Texture2D
@export var tint := Color("#62d0ff")

@export_group("Unlocking")
## Comes with the awakening instead of a Mastery level.
@export var from_awakening := false
@export_range(1, 60) var mastery_level := 1
## How the game talks about it as long as it is locked.
@export var promise := ""

@export_group("Casting")
## A scene with a MagicBolt at its root. An ability without one can be unlocked,
## but not used yet.
@export var effect: PackedScene
@export var controls := ""
@export_range(0.05, 60.0) var cooldown := 0.55
@export_range(0.0, 100.0) var cost := 20.0
@export_range(0.0, 500.0) var damage := 20.0
## What every Mastery level after the first adds to the damage, as a part of it.
@export_range(0.0, 1.0) var damage_growth := 0.0
@export_range(1.0, 120.0) var speed := 30.0
@export_range(1.0, 200.0) var reach := 46.0
@export_range(0.02, 3.0) var size := 0.22

@export_group("Area")
## From this Mastery level on it also hits everything around the place where it
## bursts. 0 means never.
@export_range(0, 60) var area_level := 0
@export_range(0.0, 20.0) var area := 0.0
## How much wider it gets with every level after that, in meters.
@export_range(0.0, 2.0) var area_growth := 0.0
## The part of the damage for everybody in the area who was not hit directly.
@export_range(0.0, 1.0) var area_share := 0.5
## A short name for the road of Mastery, and what the screen says about it.
@export var area_title := ""
@export_multiline var area_words := ""

## False for abilities whose gameplay comes in a later update.
func usable() -> bool:
	return effect != null

## Whether it already reaches everything around the place where it bursts.
func wide_at(level: int) -> bool:
	return area_level > 0 and level >= area_level

func damage_at(level: int) -> float:
	return damage * (1.0 + damage_growth * (level - 1))

func area_at(level: int) -> float:
	return area + area_growth * (level - area_level) if wide_at(level) else 0.0

## What the Mastery page tells about it in one line.
func facts(level: int) -> String:
	var line := "Damage %.1f      Energy %d      Every %.2f s" % [damage_at(level), roundi(cost), cooldown]
	return line + "      Area %.1f m" % area_at(level) if wide_at(level) else line

## What the keys do on the Mastery page: pairs of a key and words.
func keys() -> Array:
	return [[controls, "Cast"], ["1", "Magic on or off"]]
