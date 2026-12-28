class_name WardenAnimator
extends RunnerAnimator
## Tharser has his own small rig: he breathes, looks at you and lets the mark
## of the UPPER glow.

const WARDEN_BONES := ["Chest", "Head", "Arm.L", "Arm.R"]

var gaze := 0.0
var _rests: Array[Quaternion] = []
var _mark: BaseMaterial3D

func _ready() -> void:
	model = outfit.instantiate()
	# The sculpt looks along +Z. Everyone in the game looks along -Z.
	model.rotation.y = PI
	add_child(model)
	skeleton = _find_rig(model)
	_show_vertex_colors()
	for bone_name: String in WARDEN_BONES:
		var bone := skeleton.find_bone(bone_name)
		_bones.append(bone)
		_rests.append(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as BaseMaterial3D
			material.albedo_color = Color.WHITE
			material.cull_mode = BaseMaterial3D.CULL_BACK
			if material.resource_name.begins_with("Mark"):
				material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_mark = material

func animate(_clip: Clip, _speed: float, _acceleration: float, _turn: float, delta: float,
		_fraction := 0.0, _wall_side := 0.0) -> void:
	_time += delta
	var breath := sin(_time * 1.25 + idle_offset)
	var sway := sin(_time * 0.52)
	var poses := [
		Vector3(-0.014 + breath * 0.016, sway * 0.03, 0.0),
		Vector3(0.05 + breath * 0.02, clampf(gaze, -0.6, 0.6) + sin(_time * 0.37) * 0.09, sway * 0.02),
		Vector3(sway * 0.05, 0.0, -0.02 - breath * 0.018),
		Vector3(-sway * 0.05, 0.0, 0.02 + breath * 0.018)
	]
	for i in _bones.size():
		skeleton.set_bone_pose_rotation(_bones[i], _rests[i] * Quaternion.from_euler(poses[i]))
	if _mark != null:
		_mark.albedo_color = Color.WHITE * (1.0 + 0.16 * sin(_time * 2.1))
