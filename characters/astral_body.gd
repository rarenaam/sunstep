class_name AstralBody
extends Node3D
## What the Astral Form looks like on a character, on your own runner as well
## as on a friend: glass and light instead of cloth, drifting sparks, and
## traces that hands and feet draw through the air.

const GLASS := preload("res://shaders/astral/astral_body.gdshader")
const RIBBON := preload("res://shaders/astral/astral_ribbon.gdshader")
const TINT := Color("#58b9ff")
const RISE_SECONDS := 0.42
## Hands and feet, by their place in RunnerAnimator.BONES, and how wide.
const TRACES := {6: 0.055, 9: 0.055, 12: 0.045, 15: 0.045}
const POINTS := 26
const TRACE_SECONDS := 0.55
## Of the wings, compared to the size they have in the library.
const WINGS := 0.52
const SPINE := [2, 3]
const SHOULDERS := [4, 7]

var on := false
## Falls towards 0 when the form is about to end.
var steady := 1.0
var _visual: RunnerAnimator
var _finish := ShaderMaterial.new()
var _worn := {}
var _power := 0.0
var _presence := 0.0
var _clock := 0.0
var _sparks := CPUParticles3D.new()
var _burst := CPUParticles3D.new()
var _lamp: Lamplight
var _paths := {}
var _ribbons := MeshInstance3D.new()
var _sheet := ImmediateMesh.new()
var _wings: Node3D

static func wear(visual: RunnerAnimator) -> AstralBody:
	var body := AstralBody.new()
	body.name = "AstralBody"
	body._visual = visual
	visual.add_child(body)
	return body

func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY
	_finish.shader = GLASS
	# Before the mark, the fire and everything else that glows.
	_finish.render_priority = -1
	_finish.set_shader_parameter("outfit_color", OutfitFinish.RUNNER_TEXTURES.outfit_color)
	_ribbons.mesh = _sheet
	_ribbons.material_override = ShaderMaterial.new()
	(_ribbons.material_override as ShaderMaterial).shader = RIBBON
	_ribbons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbons)
	_prepare(_sparks, 46, 1.1)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.62
	_sparks.gravity = Vector3(0.0, 0.55, 0.0)
	_sparks.initial_velocity_max = 0.5
	_prepare(_burst, 70, 0.8)
	_burst.one_shot = true
	_burst.explosiveness = 0.96
	_burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_burst.emission_sphere_radius = 0.35
	_burst.gravity = Vector3.ZERO
	_burst.initial_velocity_min = 1.8
	_burst.initial_velocity_max = 5.0
	_burst.damping_min = 3.0
	_burst.damping_max = 6.0
	_lamp = Lamplight.hang(self, Vector3.ZERO, 1.7, 7.0, 0.0, TINT)
	_lamp.by_day = true
	_lamp.hide()
	hide()

## Draws its materials once behind the title screen, too small to see, so the
## first time does not falter.
func rehearse(view: Node3D) -> void:
	var cards: Array[MeshInstance3D] = []
	for finish: Material in [_finish, _ribbons.material_override, _sparks.mesh.material]:
		var card := MeshInstance3D.new()
		card.mesh = QuadMesh.new()
		card.material_override = finish
		card.top_level = true
		card.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		view.add_child(card)
		card.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), view.global_position - view.global_basis.z * 3.0)
		cards.append(card)
	for i in 4:
		await get_tree().process_frame
	for card in cards:
		card.queue_free()

## Becomes light, or somebody of flesh and blood again.
func turn(now: bool) -> void:
	if now == on:
		return
	on = now
	steady = 1.0
	_burst.restart()
	_burst.emitting = true
	show()
	var feet := _visual.global_position
	ArcaneShow.play("astral_rise" if on else "astral_leave", feet, 0.9, _visual.global_basis.x)
	if on:
		if _wings == null:
			_wings = ArcaneShow.borrow("astral_wings", self)
			if _wings != null:
				_wings.hide()
		_power = 0.0
		_paths.clear()
		_dress()
	else:
		_undress()

func _dress() -> void:
	for node in _visual.model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.skin == null or part.mesh == null:
			continue
		var before: Array[Material] = []
		for surface in part.mesh.get_surface_count():
			before.append(part.get_surface_override_material(surface))
			part.set_surface_override_material(surface, _finish)
		_worn[part] = before

func _undress() -> void:
	for part: MeshInstance3D in _worn:
		for surface in _worn[part].size():
			part.set_surface_override_material(surface, _worn[part][surface])
	_worn.clear()

func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	_power = move_toward(_power, 1.0, delta / RISE_SECONDS)
	_presence = move_toward(_presence, 1.0 if on else 0.0, delta * (5.0 if on else 2.2))
	var shown := _visual.is_visible_in_tree()
	# Near the end it wavers, faster and faster.
	var hold := steady if steady >= 1.0 else clampf(steady + (0.5 + 0.5 * sin(_clock * 38.0)) * (1.0 - steady) * 0.8, 0.0, 1.0)
	_finish.set_shader_parameter("power", smoothstep(0.0, 1.0, _power))
	_finish.set_shader_parameter("steady", hold)
	var root := _visual.get_global_transform_interpolated()
	var middle := root * Vector3(0.0, 1.0, 0.0)
	_sparks.global_position = middle
	_burst.global_position = middle
	_sparks.emitting = on and shown
	_lamp.global_position = middle
	_lamp.visible = _presence > 0.01
	_lamp.light_energy = _lamp.strength * _presence * (0.7 + 0.3 * hold)
	_ribbons.visible = shown
	_trace(root, delta)
	_spread_wings(root, hold)
	if not on and _presence <= 0.0 and not _burst.emitting:
		hide()
		ArcaneShow.give_back(_wings)
		_wings = null

## Wings of light out of the back, wherever that turns.
func _spread_wings(root: Transform3D, hold: float) -> void:
	if _wings == null:
		return
	_wings.visible = _visual.is_visible_in_tree() and _presence > 0.02 and _visual.skeleton != null
	if not _wings.visible:
		return
	var rig := root * (_visual.global_transform.affine_inverse() * _visual.skeleton.global_transform)
	var chest := _joint(rig, SPINE[0])
	var up := (_joint(rig, SPINE[1]) - chest).normalized()
	var right := (_joint(rig, SHOULDERS[1]) - _joint(rig, SHOULDERS[0])).normalized()
	if right.dot(root.basis.x) < 0.0:
		right = -right
	if up.is_zero_approx() or absf(up.dot(right)) > 0.9:
		return
	var back := right.cross(up).normalized()
	_wings.global_transform = Transform3D(Basis(back.cross(up) * -1.0, up, back).orthonormalized().scaled(Vector3.ONE * WINGS * smoothstep(0.0, 1.0, _presence)), chest + back * 0.17 + up * 0.10)
	ArcaneShow.shine(_wings, 0.45 + 0.55 * hold)

func _joint(rig: Transform3D, index: int) -> Vector3:
	return (rig * _visual.skeleton.get_bone_global_pose(_visual.bone(index))).origin

func _trace(root: Transform3D, delta: float) -> void:
	_sheet.clear_surfaces()
	var view := get_viewport().get_camera_3d()
	if view == null or _visual.skeleton == null:
		return
	var rig := root * (_visual.global_transform.affine_inverse() * _visual.skeleton.global_transform)
	var eye := view.global_position
	for index: int in TRACES:
		var bone := _visual.bone(index)
		if bone < 0:
			continue
		if not _paths.has(index):
			_paths[index] = []
		var path: Array = _paths[index]
		for point: Array in path:
			point[1] += delta
		while not path.is_empty() and path.back()[1] > TRACE_SECONDS:
			path.pop_back()
		var tip: Vector3 = (rig * _visual.skeleton.get_bone_global_pose(bone)).origin
		if on:
			if not path.is_empty() and Vector3(path[0][0]).distance_to(tip) > 4.0:
				path.clear()
			if path.is_empty() or Vector3(path[0][0]).distance_to(tip) > 0.09:
				path.push_front([tip, 0.0])
				if path.size() > POINTS:
					path.pop_back()
		if path.size() < 2:
			continue
		_draw_ribbon(path, tip, eye, TRACES[index])

func _draw_ribbon(path: Array, tip: Vector3, eye: Vector3, wide: float) -> void:
	_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := path.size() - 1
	for i in path.size():
		var at: Vector3 = tip if i == 0 and on else path[i][0]
		var along: Vector3 = Vector3(path[maxi(i - 1, 0)][0]) - Vector3(path[mini(i + 1, last)][0])
		var side := along.cross(eye - at)
		side = side.normalized() * wide if side.length_squared() > 0.000001 else Vector3.UP * wide
		var age := clampf(float(path[i][1]) / TRACE_SECONDS, 0.0, 1.0)
		for edge in 2:
			_sheet.surface_set_color(Color(1.0, 1.0, 1.0, _presence if i < last else 0.0))
			_sheet.surface_set_uv(Vector2(age, edge))
			_sheet.surface_add_vertex(at + side * (edge * 2.0 - 1.0))
	_sheet.surface_end()

func _prepare(dust: CPUParticles3D, amount: int, seconds: float) -> void:
	var chip := SphereMesh.new()
	chip.radial_segments = 4
	chip.rings = 1
	chip.radius = 0.016
	chip.height = 0.05
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	chip.material = glow
	dust.mesh = chip
	dust.amount = amount
	dust.lifetime = seconds
	dust.local_coords = false
	dust.emitting = false
	dust.spread = 180.0
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.5
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.15, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	dust.scale_amount_curve = fade
	var colors := Gradient.new()
	colors.set_color(0, Color(0.9, 1.9, 2.2))
	colors.set_color(1, Color(0.35, 0.22, 1.3))
	dust.color_ramp = colors
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
