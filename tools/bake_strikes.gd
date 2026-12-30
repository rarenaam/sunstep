extends SceneTree
## Turns the sword swings of the Dawn animation library into StrikeClips for the
## runner. Needed only when a clip is added:
##   godot --headless --path . --script tools/bake_strikes.gd -- <folder with clips.json, Sol.glb and the .bin files>
## Dawn moves 55 bones and faces +Z, the runner has 16 and faces -Z. So every
## bone takes over how its counterpart turned away from its own rest pose, seen
## in a mirror.

const FROM := ["Hips", "Spine", "UpperChest", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
const PARENT := [-1, 0, 1, 2, 2, 4, 5, 2, 7, 8, 0, 10, 11, 0, 13, 14]
## Which way a bone points in the runner's rest pose, and in Dawn's.
const TURNED := {4: Vector3(-1, 0, 0), 5: Vector3(-1, 0, 0), 6: Vector3(-1, 0, 0), 7: Vector3(1, 0, 0), 8: Vector3(1, 0, 0), 9: Vector3(1, 0, 0)}
const HANGING := {4: Vector3(-0.067, -0.252, 0.013), 5: Vector3(-0.029, -0.245, -0.04), 6: Vector3(-0.029, -0.245, -0.04),
	7: Vector3(0.067, -0.252, 0.013), 8: Vector3(0.029, -0.245, -0.04), 9: Vector3(0.029, -0.245, -0.04)}
const CLIPS := ["Light 01", "Light 02", "Light 03", "Light 04", "Light alternate", "Heavy 01", "Heavy 02", "Charge release", "Star spin", "Jump attack",
	"Aerial attack", "Starfall slam", "Sword idle", "Draw sword", "Victory", "Combat run"]
const SCALE := 0.84 / 0.96

var _skeleton: Skeleton3D
var _folder := ""

func _initialize() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(_folder.path_join("Sol.glb"), state) != OK:
		push_error("No Sol.glb there.")
		quit(1)
		return
	var model := document.generate_scene(state)
	root.add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_folder.path_join("clips.json")))
	for title: String in CLIPS:
		var clip := _bake(list[title])
		var path := "res://resources/strikes/%s.res" % title.to_lower().replace(" ", "_")
		ResourceSaver.save(clip, path, ResourceSaver.FLAG_COMPRESS)
		print(path, "  ", clip.frames, " frames, hits at ", snappedf(clip.accent, 0.01))
	quit()

func _bake(about: Dictionary) -> StrikeClip:
	var file := FileAccess.open(_folder.path_join(about.file), FileAccess.READ)
	var clip := StrikeClip.new()
	clip.fps = about.fps
	clip.frames = int(about.frames) + 1
	var events: Dictionary = about.events
	clip.accent = float(events.get("accent", events.get("land", events.get("draw", 0)))) / clip.fps
	clip.link = float(events.get("link", events.get("land", 0) + 6)) / clip.fps
	# Some have no moment for that: then it is a little after the blow itself.
	clip.link = maxf(clip.link, clip.accent + 0.13)
	var hips := PackedVector3Array()
	for i in clip.frames:
		_vector(file)
		hips.append(_vector(file))
	var tracks := {}
	for bone: String in about.tracks:
		tracks[bone] = []
		for i in int(about.tracks[bone]):
			tracks[bone].append(Quaternion(file.get_float(), file.get_float(), file.get_float(), file.get_float()))
	assert(file.get_position() == file.get_length())
	for frame in clip.frames:
		_skeleton.reset_bone_poses()
		for bone: String in tracks:
			var index := _skeleton.find_bone(bone)
			var rest := _skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
			_skeleton.set_bone_pose_rotation(index, (rest * tracks[bone][mini(frame, tracks[bone].size() - 1)]).normalized())
		var whole: Array[Quaternion] = []
		for i in FROM.size():
			var index := _skeleton.find_bone(FROM[i])
			var turned := _global(index) * _skeleton.get_bone_global_rest(index).basis.get_rotation_quaternion().inverse()
			var seen := Quaternion(-turned.x, -turned.y, turned.z, turned.w)
			if TURNED.has(i):
				seen = seen * Quaternion((HANGING[i] as Vector3).normalized(), TURNED[i])
			whole.append(seen.normalized())
		for i in FROM.size():
			var local := whole[i] if PARENT[i] < 0 else (whole[PARENT[i]].inverse() * whole[i]).normalized()
			if local.w < 0.0:
				local = -local
			clip.poses.append_array([local.x, local.y, local.z, local.w])
		clip.hips.append(hips[frame] * Vector3(1, 1, -1) * SCALE)
	return clip

func _global(index: int) -> Quaternion:
	var turned := Quaternion.IDENTITY
	while index >= 0:
		turned = _skeleton.get_bone_pose_rotation(index) * turned
		index = _skeleton.get_bone_parent(index)
	return turned

func _vector(file: FileAccess) -> Vector3:
	return Vector3(file.get_float(), file.get_float(), file.get_float())
