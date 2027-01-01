class_name TrailMarker
extends Node3D

const WOOD := Color("#725344", Surfaces.WOOD)
const CREAM := Color("#fae9bc")

@export var title := "WILLOW RUN"
@export var subtitle := ""
@export var accent := Color("#e8a65f")
@export_range(0.65, 3.2) var width := 1.65

func _ready() -> void:
	var board := Color("#31584f")
	WorldKit.firm(WorldKit.block(self, Vector3(0, 0.64, -0.035), Vector3(0.16, 1.45, 0.17), WOOD, 0.035))
	WorldKit.firm(WorldKit.block(self, Vector3(0, 1.40, 0.03), Vector3(width + 0.085, 0.55, 0.11), WOOD, 0.065))
	WorldKit.block(self, Vector3(0, 1.41, 0.088), Vector3(width, 0.48, 0.075), board, 0.064)
	var camera_guard := BoxShape3D.new()
	camera_guard.size = Vector3(width, 0.49, 0.11)
	WorldKit.collider(self, camera_guard, Vector3(0, 1.41, 0.07), 16)
	WorldKit.block(self, Vector3(-width * 0.445, 1.41, 0.131), Vector3(0.06, 0.27, 0.025), accent, 0.02)
	WorldKit.text_plate(self, title, Vector3(0, 1.46 if subtitle != "" else 1.41, 0.131), 44, 0.0039, CREAM)
	if subtitle != "":
		WorldKit.text_plate(self, subtitle, Vector3(0, 1.31, 0.132), 34, 0.0030, accent)
	visibility_changed.connect(_follow_sight)
	_follow_sight()

## A sign that is put away does not stand in the way either.
func _follow_sight() -> void:
	for body: StaticBody3D in find_children("*", "StaticBody3D", true, false):
		if not body.has_meta(&"layer"):
			body.set_meta(&"layer", body.collision_layer)
		body.collision_layer = body.get_meta(&"layer") if is_visible_in_tree() else 0
