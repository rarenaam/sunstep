class_name StaminaTuning
extends Resource

@export_range(1.0, 500.0) var capacity := 100.0
@export_range(0.0, 200.0) var drain_per_second := 19.0
@export_range(0.0, 200.0) var recovery_per_second := 26.0
@export_range(0.0, 10.0) var recovery_delay := 0.65
@export_range(0.0, 1.0) var restart_fraction := 0.20
@export_range(0.0, 200.0) var wall_cost_per_second := 27.0
@export_range(0.0, 1.0) var efficient_sprint_multiplier := 0.80
@export_range(1.0, 3.0) var improved_recovery_multiplier := 1.25
