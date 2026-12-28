class_name PracticePlatform
extends Node3D

const STONES := [Color("#868b88", Surfaces.STONE), Color("#9c988e", Surfaces.STONE), Color("#a9a695", Surfaces.STONE)]

@export var dimensions := Vector3(2.4, 0.62, 2.3)
@export var cap_color := Color("#cdc196", Surfaces.STONE)
@export var marker_color := Color("#bf714e")

func _ready() -> void:
	var height := dimensions.y
	var broad := dimensions.x
	var deep := dimensions.z
	WorldKit.block(self, Vector3(0, height * 0.5 - 0.025, 0), dimensions,
		STONES[0], 0.16, true)
	var layers := maxi(1, roundi(height / 0.38))
	for row in layers:
		var y := (height - 0.14) * (row + 0.5) / layers
		var thick := minf(0.34, (height - 0.11) / layers - 0.025)
		for column in 3:
			var x := ((column + 0.5) / 3.0 - 0.5) * broad
			WorldKit.block(self, Vector3(x, y, deep * 0.5 - 0.005),
				Vector3(broad / 3.0 - 0.012, thick, 0.13), STONES[(row + column) % STONES.size()], 0.055)
		for side in [-1, 1]:
			for column in 2:
				var z := (column - 0.5) * deep * 0.5
				WorldKit.block(self, Vector3(side * (broad * 0.5 - 0.006), y, z),
					Vector3(0.13, thick, deep * 0.5 - 0.011), STONES[(row + column + 1) % STONES.size()], 0.055)
	WorldKit.block(self, Vector3(0, height - 0.067, 0), Vector3(broad + 0.085, 0.14, deep + 0.085), cap_color, 0.065, true)
	for side in [-1, 1]:
		var marker := WorldKit.block(self, Vector3(side * 0.16, height + 0.004, deep * 0.27),
			Vector3(0.105, 0.018, 0.37), marker_color, 0.006)
		marker.rotation.y = side * 0.52
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
