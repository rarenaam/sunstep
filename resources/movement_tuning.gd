class_name MovementTuning
extends Resource

@export_group("Ground")
@export_range(0.1, 15.0) var walk_speed := 3.2
@export_range(0.1, 20.0) var run_speed := 6.15
@export_range(0.1, 25.0) var sprint_speed := 9.5
@export_range(0.1, 12.0) var crouch_speed := 2.65
@export var acceleration := 34.0
@export var braking := 39.0
@export var turn_acceleration := 52.0
@export var momentum_decay := 9.0
@export var floor_snap := 0.36
@export_range(5.0, 60.0) var max_slope_degrees := 48.0

@export_group("Jump")
@export var jump_speed := 7.1
@export var rising_gravity := 20.0
@export var falling_gravity := 25.0
@export var terminal_speed := 26.0
@export var air_acceleration := 13.8
@export var air_reversal := 17.0
@export var double_jump_speed := 6.15
@export var coyote_seconds := 0.115
@export var buffer_seconds := 0.16

@export_group("Momentum")
## Right after landing the ground does not slow the runner down yet. A jump in
## that moment keeps all speed.
@export var landing_grace := 0.17
## What a well-timed hop adds, up to the limit. Training raises both.
@export var hop_gain := 0.40
@export var hop_limit := 11.6
## Speed above the limit fades with this many meters per second, in the air too.
@export var overspeed_drag := 5.0
## How fast a jump can turn without losing speed, in degrees per second.
@export var air_turn := 150.0
## How much speed is left after a fall from high up.
@export_range(0.0, 1.0) var hard_landing_keep := 0.80

@export_group("Slide")
@export var slide_entry_speed := 6.9
@export var slide_impulse := 1.05
@export var slide_braking := 8.2
@export var slide_exit_speed := 2.85
@export var slide_seconds := 0.8
@export var slide_steer := 1.25
@export var slide_downhill_acceleration := 19.0
@export var slide_limit := 12.25
@export var slide_cooldown := 0.36
## Ctrl pressed this long before landing still starts a slide.
@export var slide_buffer := 0.20

@export_group("Ledges")
@export var vault_min_height := 0.39
@export var vault_max_height := 1.02
@export var vault_max_depth := 0.96
@export var vault_min_speed := 3.65
@export var vault_reach := 0.98
@export var vault_duration := 0.40
@export var vault_max_drop := 0.58
@export var mantle_reach := 0.81
@export var mantle_max_height := 2.10
@export var mantle_duration := 0.54
@export var mantle_air_min_height := 0.57
@export_range(0.0, 1.0) var ledge_alignment := 0.78
@export var ledge_probe_interval := 0.033

@export_group("Walls")
@export var wall_reach := 0.76
@export var wall_run_seconds := 1.08
@export var wall_run_min_speed := 4.65
@export var wall_run_speed := 9.0
@export var wall_gravity := 4.6
@export var wall_approach_lift := 2.05
@export var wall_jump_out := 6.0
@export var wall_jump_up := 7.25
@export var wall_jump_lock := 0.14
@export var wall_repeat_allowed := false
@export var wall_min_credit_seconds := 0.20

@export_group("Dash")
@export var dash_speed := 17.8
@export var dash_seconds := 0.18
@export var dash_cooldown := 1.35
@export var dash_exit_speed := 10.4

@export_group("Levitation")
@export var levitation_seconds := 1.5
@export var levitation_fall := 0.65

@export_group("Water")
## How deep the feet hang when the runner floats at the surface.
@export var float_depth := 1.42
## Part of the speed that is left when the water comes up to the chest.
@export_range(0.1, 1.0) var wade_keep := 0.46
@export var swim_speed := 3.5
@export var swim_sprint := 5.3
@export var swim_response := 4.2
@export var dive_speed := 2.9
## Somebody who does nothing below the surface slowly comes up.
@export var buoyancy := 0.55
@export var leap_speed := 6.3

@export_group("Free flight")
## Only for the developer tools.
@export var fly_speed := 14.0
@export var fly_boost := 3.0
@export var fly_response := 9.0

@export_group("Capsule")
@export var radius := 0.31
@export var standing_height := 1.86
@export var crouch_height := 1.20
@export var slide_height := 0.78

@export_group("Presentation")
@export var turn_response := 17.0
@export var landing_feedback_threshold := 3.4
@export var hard_landing_threshold := 11.6
