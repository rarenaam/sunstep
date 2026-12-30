class_name NpcProfile
extends Resource

@export var role := "Trail keeper"
@export var speaker := ""
@export_multiline var message := ""
@export var color := Color("#f3c781")
@export var outfit: PackedScene
@export var idle_offset := 0.0
## Another body on the skeleton of the outfit, from tools/make_folk.gd.
@export var look: Mesh
## 1 is a grown-up. Children are smaller, with a larger head.
@export_range(0.4, 1.3) var size := 1.0
@export_range(0.8, 1.5) var head := 1.0
## How far the back is bent, in radians.
@export_range(0.0, 0.6) var stoop := 0.0
