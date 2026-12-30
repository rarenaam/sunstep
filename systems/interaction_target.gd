class_name InteractionTarget
extends Area3D

signal activated(actor: Node3D)

@export var title := "Interact"
## The words next to the key.
@export var prompt := "Interact"
@export var speaker := ""
@export_multiline var message := ""
@export var accent := Color("#f4bb74")
@export_range(0.5, 6.0) var reach := 2.45
@export var enabled := true
## How many meters further away somebody counts who only comes by, so what stays
## in its place goes first.
var passing := 0.0

func _ready() -> void:
	var shape := SphereShape3D.new()
	shape.radius = reach
	$Reach.shape = shape

func interact(actor: Node3D) -> void:
	if enabled:
		activated.emit(actor)
