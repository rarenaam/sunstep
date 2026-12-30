class_name RunnerStamina
extends Node

signal changed(fraction: float, exhausted: bool)

@export var tuning: StaminaTuning

var value := 0.0
var exhausted := false
var recovery_left := 0.0
var capacity := 100.0
## Never runs out, for the Developer Tools.
var endless := false
var _recovery_rate := 0.0
var _sprint_rate := 0.0

func _ready() -> void:
	if tuning == null:
		tuning = StaminaTuning.new()
	apply_training(1.0, false, false)
	refill()

func apply_training(endurance: float, faster_recovery: bool, efficient_sprint: bool) -> void:
	var next_capacity := maxf(1.0, tuning.capacity * endurance)
	if not is_equal_approx(capacity, next_capacity):
		var fraction := ratio()
		capacity = next_capacity
		value = fraction * capacity
	_recovery_rate = tuning.recovery_per_second * endurance
	if faster_recovery:
		_recovery_rate *= tuning.improved_recovery_multiplier
	_sprint_rate = tuning.drain_per_second
	if efficient_sprint:
		_sprint_rate *= tuning.efficient_sprint_multiplier

func refill() -> void:
	value = capacity
	exhausted = false
	recovery_left = 0.0
	changed.emit(ratio(), exhausted)

## Loses a part of the full reserve at once.
func spend(fraction: float) -> void:
	if endless:
		return
	value = maxf(0.0, value - capacity * fraction)
	recovery_left = tuning.recovery_delay
	exhausted = exhausted or value <= 0.0
	changed.emit(ratio(), exhausted)

func ratio() -> float:
	return clampf(value / capacity, 0.0, 1.0)

func can_sprint() -> bool:
	return not exhausted and value > 0.0

func tick(delta: float, spending: bool, sprint_held: bool, wall_running := false) -> void:
	if endless:
		if value < capacity or exhausted:
			refill()
		return
	var previous := value
	var was_exhausted := exhausted
	if spending or wall_running:
		var cost := tuning.wall_cost_per_second if wall_running else _sprint_rate
		value = maxf(0.0, value - cost * delta)
		recovery_left = tuning.recovery_delay
		if value <= 0.0:
			exhausted = true
	else:
		recovery_left = maxf(0.0, recovery_left - delta)
		if recovery_left <= 0.0:
			value = minf(capacity, value + _recovery_rate * delta)
		if exhausted and not sprint_held and ratio() >= tuning.restart_fraction:
			exhausted = false

	if not is_equal_approx(previous, value) or was_exhausted != exhausted:
		changed.emit(ratio(), exhausted)
