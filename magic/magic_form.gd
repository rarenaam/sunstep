class_name MagicForm
extends MagicAbility
## An ability that changes the runner for a while instead of throwing something.
## AstralForm gives it life. All its numbers are here, so a longer or faster
## form only needs another number in its .tres file.

@export_group("Form")
## How long a full reserve lasts, and how long an empty one takes to fill.
@export_range(1.0, 120.0) var seconds := 5.0
@export_range(1.0, 300.0) var refill_seconds := 20.0
@export_range(0.0, 10.0) var refill_delay := 1.0
## The part of the reserve that it takes to begin.
@export_range(0.0, 1.0) var least := 0.2

@export_group("Flight")
@export_range(1.0, 60.0) var flight_speed := 15.0
## With Shift.
@export_range(1.0, 4.0) var flight_boost := 1.5
@export_range(0.5, 30.0) var flight_response := 6.0
## Flying into one of the Hollow at this speed counts as a dash through it.
@export_range(0.0, 60.0) var strike_speed := 9.0
@export_range(1.0, 90.0) var dash_speed := 34.0
## How high the runner floats above the ground.
@export_range(0.0, 3.0) var hover := 0.45

@export_group("Stronger magic")
@export_range(0.1, 10.0) var damage_factor := 2.0
@export_range(0.1, 5.0) var area_factor := 1.5
@export_range(0.0, 2.0) var cost_factor := 0.5

func usable() -> bool:
	return true

func facts(_level: int) -> String:
	return "Lasts %d s      Full again in %d s      Fire %d%%" % [roundi(seconds), roundi(refill_seconds), roundi(damage_factor * 100.0)]

func keys() -> Array:
	return [[controls, "Begin or end"], ["SPACE", "Up"], ["CTRL", "Down"]]
