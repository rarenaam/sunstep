extends SceneTree
## The look: textures, moods, picture quality, and proof that it moved nothing.

const SCENE := preload("res://scenes/main.tscn")
const SETTINGS := "user://look_test.cfg"
## All shapes the world is made of, as counted when rocks, railings and signs
## became solid in 1.8.1 and the stones in the brook reached its bed in 1.9. Change these only together with the world itself.
const SHAPES := 1144
const SHAPES_SUM := Vector3(-26029.23, 5859.296, 20245.85)

var _game: SunskipGame
var _count := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = SCENE.instantiate() as SunskipGame
	_game.progress_path = ""
	_game.show_title = false
	_game.preferences.file_path = ""
	root.add_child(_game)
	current_scene = _game
	await _frames(8)

	_test_textures()
	_test_world()
	_test_people()
	await _test_moods()
	_test_quality()
	await _test_settings()

	print("SUNSKIP LOOK QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _test_textures() -> void:
	var land := Surfaces.TEXTURES.land_color as TextureLayered
	var craft := Surfaces.TEXTURES.craft_color as TextureLayered
	_check(land.get_layers() == 6 and (Surfaces.TEXTURES.land_relief as TextureLayered).get_layers() == 6, "The ground has six layers of color and relief")
	_check(craft.get_layers() == 10 and (Surfaces.TEXTURES.craft_relief as TextureLayered).get_layers() == 10, "Built things have ten layers of color and relief")
	_check(land.has_mipmaps() and craft.has_mipmaps(), "The layers have lighter versions for a distance")
	_check(Color("#765849", Surfaces.WOOD).lightened(0.2).a8 == Color("#000000", Surfaces.WOOD).a8, "A lighter tint is still the same surface")
	_check(Surfaces.crafted() == Surfaces.crafted(), "Everything built shares one material")

func _test_world() -> void:
	var sum := Vector3.ZERO
	# The Beyond, The Center and the bedroom are worlds of their own, and have their own
	# tests. So have the people who walk around.
	var shapes := _game.valley.find_children("*", "CollisionShape3D", true, false).filter(func(node: Node) -> bool:
		return not _game.valley.beyond.is_ancestor_of(node) and not _game.valley.room.is_ancestor_of(node) and not _game.valley.life.is_ancestor_of(node) and not _game.valley.center.is_ancestor_of(node) and not node.has_meta(&"beyond"))
	for node in shapes:
		sum += (node as CollisionShape3D).global_position
	_check(shapes.size() == SHAPES, "The world has the shapes it should have (%d)" % shapes.size())
	_check(sum.distance_to(SHAPES_SUM) < 0.5, "All shapes are where they should be %s" % sum)

	var unreadable := 0
	for node in _game.valley.find_children("*", "Label3D", true, false):
		var label := node as Label3D
		if not label.get_parent() is TrailNPC and label.modulate.a < 0.95:
			unreadable += 1
	_check(unreadable == 0, "Every sign can be read")

	var bare := 0
	for node in _game.valley.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or part.mesh == null:
			continue
		if part.mesh.get_surface_count() > 0 and part.get_active_material(0) == null:
			bare += 1
	_check(bare == 0, "Nothing in the world is without a material")

	var full := 0
	var light := 0
	var casters := 0
	for node in _game.valley.find_children("oak*", "MultiMeshInstance3D", true, false):
		var batch := node as MultiMeshInstance3D
		if str(batch.name).begins_with("oak_shadow"):
			casters += int(batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		elif str(batch.name).begins_with("oak_light"):
			light += int(is_equal_approx(batch.visibility_range_begin, ValleyVegetation.FAR_TREE))
		elif str(batch.name).begins_with("oak_") and not str(batch.name).begins_with("oak_far"):
			full += int(is_equal_approx(batch.visibility_range_end, ValleyVegetation.FAR_TREE))
	_check(full > 5 and full == light and full == casters, "Trees have a light version for a distance and one for their shadow (%d tiles)" % full)
	_check(get_nodes_in_group(Lamplight.GROUP).size() >= 20, "Lanterns light the islands (%d lamps)" % get_nodes_in_group(Lamplight.GROUP).size())

func _test_people() -> void:
	var dressed := 0
	var people: Array[Node] = [_game.player]
	people.append_array(_game.valley.residents)
	for person in people:
		for node in person.find_children("*", "MeshInstance3D", true, false):
			var body := node as MeshInstance3D
			if body.skin != null and body.get_surface_override_material(0) is ShaderMaterial:
				dressed += 1
				break
	_check(dressed == people.size(), "The runner and the villagers wear skin, hair and cloth (%d)" % dressed)

	var friend := RemoteRunner.new()
	root.add_child(friend)
	friend.slot = 3
	var body: MeshInstance3D
	for node in friend.visual.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).skin != null:
			body = node
			break
	var format: int = (body.mesh as ArrayMesh).surface_get_format(0)
	_check(body.mesh != body.get_meta(&"original") and format & Mesh.ARRAY_FORMAT_CUSTOM0 != 0 and format & Mesh.ARRAY_FORMAT_CUSTOM1 != 0,
		"A friend in another color keeps the cloth")
	friend.queue_free()

func _test_moods() -> void:
	var mood := _game.valley.mood
	var air := (_game.valley.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := _game.valley.get_node("Sun") as DirectionalLight3D
	_game.set_process(false)
	mood.choose(false, 18.6)
	mood.arrive(TutorialJourney.HOME, 0.0)
	_check(mood.here.sun.is_equal_approx(SkyMood.EVENING.sun) and absf(mood.here.sun_strength - SkyMood.EVENING.sun_strength) < 0.01, "The evening has evening light")
	var evening := sun.light_color
	mood.choose(false, 8.6)
	_check(sun.light_color != evening and mood.here != SkyMood.EVENING, "The morning has light of its own")
	mood.choose(false, 18.6)
	mood.arrive(TutorialJourney.WELL, 0.0)
	var calm := [sun.light_energy, air.tonemap_exposure, air.adjustment_saturation]
	mood.arrive(TutorialJourney.WELL, 1.0)
	_check(sun.light_energy < calm[0] and air.adjustment_saturation < calm[2], "The Null takes light and color away")
	mood.wanted = 0.0
	await _frames(30)
	_check(mood.gloom < 0.95 and mood.gloom > 0.05, "Light comes back slowly, not in one jump")
	var half := SkyMood.EVENING.toward(SkyMood.NULL_NIGHT, 0.5)
	_check(is_equal_approx(half.haze_amount, (SkyMood.EVENING.haze_amount + SkyMood.NULL_NIGHT.haze_amount) * 0.5), "Any mood can lie between two others")

	# Haze, sky and clouds must read the same colors, or far islands look cut out.
	var haze := FileAccess.get_file_as_string("res://shaders/air.gdshaderinc")
	var sky := FileAccess.get_file_as_string("res://shaders/willow_sky.gdshader")
	_check("air_sky(EYEDIR)" in sky and "vec3 color = air_sky(way)" in haze and "air_seen(color)" in haze, "Haze takes the color of the sky behind it")

	mood.choose(false, 12.4)
	mood.arrive(TutorialJourney.HOME, 0.0)
	_check(mood.here.sun.is_equal_approx(SkyMood.CLEAR_DAY.sun) and absf(mood.here.sun_strength - SkyMood.CLEAR_DAY.sun_strength) < 0.01, "Bright day replaces the evening")
	var burning := 0
	var glowing := 0
	for lamp: Lamplight in get_nodes_in_group(Lamplight.GROUP):
		if lamp.by_day:
			glowing += int(lamp.visible)
		else:
			burning += int(lamp.light_energy > lamp.strength * 0.5)
	_check(burning == 0 and glowing > 10, "By day lanterns are out, but Trail Suns still glow")
	mood.choose(true)
	mood.arrive(TutorialJourney.HOME, 0.0)
	_game.set_process(true)

func _test_quality() -> void:
	var quality := _game.quality
	var air := (_game.valley.get_node("WorldEnvironment") as WorldEnvironment).environment
	quality.choose(PictureQuality.LOW, PictureQuality.HIGH)
	_check(not air.ssao_enabled and root.msaa_3d == Viewport.MSAA_DISABLED and root.scaling_3d_scale < 1.0, "Low quality leaves the heavy work out")
	_check(not _game.valley.shafts.visible and not _game.valley.clouds.find_child("Mist between the islands", true, false).visible, "Including shafts of light and mist between the islands")
	quality.choose(PictureQuality.HIGH, PictureQuality.LOW)
	_check(air.ssao_enabled and root.msaa_3d == Viewport.MSAA_4X and is_equal_approx(root.scaling_3d_scale, 1.0), "High quality has it all")
	_check(_game.valley.shafts.visible and _game.valley.clouds.find_child("Mist between the islands", true, false).visible, "Including shafts of light and mist between the islands")
	_check(air.glow_hdr_threshold > 1.0 and air.glow_intensity < 0.8, "Only real light glows")
	_check(not quality.automatic, "A chosen level stays")

	var told: Array[int] = []
	var hear := func(level: int) -> void: told.append(level)
	quality.changed.connect(hear)
	quality.choose(PictureQuality.AUTOMATIC, PictureQuality.HIGH)
	for i in 30:
		quality.watch(40.0, 0.1)
	_check(quality.level == PictureQuality.HIGH, "A short dip changes nothing")
	for i in 15:
		quality.watch(40.0, 0.1)
	_check(quality.level == PictureQuality.MEDIUM and told == [PictureQuality.MEDIUM], "Automatic steps down when the game runs too slowly")
	_check(_game.preferences.fitting_quality == PictureQuality.MEDIUM, "And remembers what fits")
	for i in 400:
		quality.watch(200.0, 0.1)
	_check(quality.level == PictureQuality.MEDIUM, "It does not go back and forth")
	quality.changed.disconnect(hear)

	var fresh := PictureQuality.new()
	root.add_child(fresh)
	fresh.set_process(false)
	fresh.setup(_game.valley)
	fresh.choose(PictureQuality.AUTOMATIC, PictureQuality.LOW)
	for i in 130:
		fresh.watch(200.0, 0.1)
	_check(fresh.level == PictureQuality.MEDIUM, "With a lot of room to spare it tries one step up")
	fresh.queue_free()
	quality.choose(PictureQuality.AUTOMATIC, PictureQuality.HIGH)

func _test_settings() -> void:
	var saved := SunskipPreferences.new()
	saved.file_path = SETTINGS
	saved.quality = PictureQuality.MEDIUM
	saved.day_moves = false
	saved.hour = 6.25
	saved.show_fps = true
	saved.save_settings()
	var loaded := SunskipPreferences.new()
	loaded.file_path = SETTINGS
	loaded.load_settings()
	_check(loaded.quality == PictureQuality.MEDIUM and not loaded.day_moves and loaded.hour == 6.25 and loaded.show_fps, "The choices about the picture are saved")
	for path in [SETTINGS, SETTINGS + ".bak", SETTINGS + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	_game.hud.show_settings()
	await _frames(3)
	_check(_press("Evening") and not _game.valley.mood.moves and is_equal_approx(_game.valley.mood.hour, 18.5), "The light can stand still in the evening")
	_check(_press("Day") and is_equal_approx(_game.valley.mood.hour, 12.5), "Or by day")
	_check(_press("Day and night") and _game.valley.mood.moves, "And the day can move on again")
	_check(_press("Hidden") and _game.hud.frames.visible, "The settings show the frames per second")
	await _frames(45)
	_check(_game.hud.frames.text.contains("fps"), "The counter counts (%s)" % _game.hud.frames.text)
	_check(_press("Automatic") and not _game.quality.automatic and _game.quality.level == PictureQuality.LOW, "The settings change the picture quality")
	_press("Low")
	_press("Medium")
	_press("High")
	_check(_game.quality.automatic, "And bring Automatic back")
	_press("Shown")
	_game.resume()

func _press(label: String) -> bool:
	for node in _game.hud.screen.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == label and button.is_visible_in_tree():
			button.pressed.emit()
			return true
	return false

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _check(condition: bool, description: String) -> void:
	_count += 1
	if condition:
		print("PASS ", description)
	else:
		_failed += 1
		printerr("FAIL ", description)
