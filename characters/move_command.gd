class_name MoveCommand
extends RefCounted

var direction := Vector3.ZERO
var jump := false
## Space is still down, for moves that last.
var holding_jump := false
var dash := false
var sprint := false
var slide := false
var toggle_crouch := false
var walk := false
## Only used in free flight: the way the camera looks, up and down included.
var flight := Vector3.ZERO
var holding_slide := false
