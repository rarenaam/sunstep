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
@export_range(1.0, 120.0) var speed := 30.0
@export_range(1.0, 200.0) var reach := 46.0
@export_range(0.02, 3.0) var size := 0.22

## False for abilities whose gameplay comes in a later update.
func usable() -> bool:
	return effect != null
