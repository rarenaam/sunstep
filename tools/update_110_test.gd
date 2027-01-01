extends SceneTree
## 1.10: sky and clouds.

const LOW := 0

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: SunskipGame = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.progress_path = ""
	game.show_title = false
	game.preferences.file_path = ""
	root.add_child(game)
	for i in 5:
		await physics_frame
	var clouds := game.valley.clouds

	var sea := clouds.get_node("Cloud sea") as MeshInstance3D
	var points: PackedVector3Array = sea.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = sea.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var nearest := INF
	for point in points:
		if point.z == 0.0 and point.x > 0.0:
			nearest = minf(nearest, point.x)
	_check(nearest <= 3.5, "the sea of clouds is fine enough for its hills (%.1f m)" % nearest)
	_check(sea.mesh.get_aabb().end.x >= Cloudscape.RADIUS, "and reaches the horizon")
	_check(corners.size() / 3 < 60000, "without too many triangles (%d)" % (corners.size() / 3))
	var finish := sea.mesh.surface_get_material(0) as ShaderMaterial
	_check(sea.global_position.y == Cloudscape.LEVEL, "it lies where a fall ends")

	var cards := clouds.get_node("Drifting clouds/Clouds") as MultiMeshInstance3D
	_check(cards.multimesh.instance_count == Cloudscape.TOWERS + Cloudscape.SAILS, "every cloud is there")
	var order := true
	var clear := true
	var picks := {}
	var before := INF
	for i in clouds.stands.size():
		var frame := clouds.stands[i]
		var away := Vector2(frame.origin.x, frame.origin.z).length()
		order = order and away <= before + 0.01
		before = away
		clear = clear and away - frame.basis.get_scale().x * 0.5 > 90.0
		picks[floori(clouds.shapes[i].r * 3.99)] = true
	_check(order, "far clouds are drawn first")
	_check(clear, "no cloud comes near the islands you walk on")
	_check(picks.size() == 4, "all four shapes are used")

	for picture: String in ["cloud_deck", "cloud_heaps", "cloud_range"]:
		_check(Surfaces.TEXTURES.has(picture) and Surfaces.TEXTURES[picture] is Texture2D, "%s is loaded" % picture)
	var sky := game.valley.find_children("*", "WorldEnvironment", true, false)
	_check(not sky.is_empty(), "there is a sky")
	var overhead := (sky[0] as WorldEnvironment).environment.sky.sky_material as ShaderMaterial
	for picture: String in ["cloud_deck", "cloud_range"]:
		_check(overhead.get_shader_parameter(picture) != null, "the sky wears %s" % picture)

	var mist := clouds.get_node("Ground mist") as MultiMeshInstance3D
	_check(mist.multimesh.instance_count > 20, "mist hangs in the hollows (%d)" % mist.multimesh.instance_count)
	var steps := []
	for level in 3:
		clouds.set_detail(level)
		steps.push_back(finish.get_shader_parameter("steps"))
	_check(steps == [0, 3, 5], "a faster level follows less shade %s" % str(steps))
	_check(not PictureQuality.LEVELS[LOW].mist, "Low draws no mist")
	clouds.show_mist(false)
	_check(not mist.visible, "ground mist goes with the other mist")
	clouds.show_mist(true)
	clouds.surround(Vector2(4000.0, 0.0), true)
	_check(not mist.visible and absf(sea.global_position.x - 4000.0) < 0.1, "another world gets the sea, not our mist")
	clouds.surround(Vector2.ZERO, false)
	_check(mist.visible and absf(sea.global_position.x - Cloudscape.CENTER.x) < 0.1, "and back home both return")
	print("UPDATE 1.10 QA: %d passed, %d failed (%d checks)" % [_checks - _failures, _failures, _checks])
	quit(mini(_failures, 1))

func _check(passed: bool, title: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", title])
