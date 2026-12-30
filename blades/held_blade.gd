class_name HeldBlade
extends Node3D
## A weapon in the hands of a runner, yours or a friend's, with the light that
## stays behind a swing. It only shows; what a swing hits is up to BladeFighter.

const TRAIL := preload("res://shaders/blade_trail.gdshader")
const MOMENTS := 9
const HANDS := [6, 9]
## From the wrist to the grip, and how a hand holds what stands upright in a
## fist. The same numbers as in tools/bake_strikes.gd.
const PALMS := [Vector3(-0.012, -0.090, -0.012), Vector3(0.012, -0.090, -0.012)]
const HANGING := [Vector3(-0.029, -0.245, -0.04), Vector3(0.029, -0.245, -0.04)]
const OUTWARD := [Vector3.LEFT, Vector3.RIGHT]

var id := ""
var drawn := false
var _who: RunnerAnimator
var _hands: Array[BoneAttachment3D] = []
var _pieces: Array = [null, null]
var _trail := MeshInstance3D.new()
var _sheet := ImmediateMesh.new()
var _light := ShaderMaterial.new()
var _marks: Array = [[], []]

static func wear(who: RunnerAnimator) -> HeldBlade:
	var blade := HeldBlade.new()
	blade.name = "HeldBlade"
	blade._who = who
	who.add_child(blade)
	return blade

func _ready() -> void:
	for side in 2:
		var hand := BoneAttachment3D.new()
		hand.name = "Weapon hand %d" % side
		_who.skeleton.add_child(hand)
		hand.bone_idx = _who.bone(HANDS[side])
		_hands.append(hand)
	_light.shader = TRAIL
	_trail.mesh = _sheet
	_trail.top_level = true
	_trail.material_override = _light
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_trail)

func take(what: String) -> void:
	if what == id:
		return
	id = what
	for side in 2:
		if _pieces[side] != null:
			_pieces[side].queue_free()
			_pieces[side] = null
		if id.is_empty():
			continue
		var piece := Armory.forge(id, side == 0)
		if piece == null:
			continue
		_hands[side].add_child(piece)
		var hold := Quaternion((HANGING[side] as Vector3).normalized(), OUTWARD[side]).inverse()
		if Armory.about(id).get("fist", false):
			# Knuckles sit over the fist instead of in it.
			hold = Quaternion(Vector3.RIGHT, PI) * Quaternion(Vector3.UP, -PI * 0.5 if side == 1 else PI * 0.5)
		piece.transform = Transform3D(Basis(hold), PALMS[side])
		for display: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pieces[side] = piece
	draw(drawn)

func draw(on: bool) -> void:
	drawn = on
	for piece: Node3D in _pieces:
		if piece != null:
			piece.visible = on
	if not on:
		_marks = [[], []]

func _process(delta: float) -> void:
	var swinging := drawn and not id.is_empty() and _who.is_visible_in_tree() and _who.cutting()
	for side in 2:
		var marks: Array = _marks[side]
		for mark: Array in marks:
			mark[2] += delta
		while not marks.is_empty() and marks[0][2] > 0.13:
			marks.pop_front()
		if swinging and _pieces[side] != null:
			var about := Armory.about(id)
			var frame: Transform3D = _pieces[side].global_transform
			marks.append([frame * Vector3(0.0, about.root, 0.0), frame * Vector3(0.0, about.tip, 0.0), 0.0])
			if marks.size() > MOMENTS:
				marks.pop_front()
	_draw_trail()

func _draw_trail() -> void:
	_sheet.clear_surfaces()
	var any := false
	for side in 2:
		any = any or _marks[side].size() > 1
	_trail.visible = any
	if not any:
		return
	_trail.global_transform = Transform3D.IDENTITY
	_sheet.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2:
		var marks: Array = _marks[side]
		for i in range(1, marks.size()):
			var a: Array = marks[i - 1]
			var b: Array = marks[i]
			var from := 1.0 - float(a[2]) / 0.13
			var to := 1.0 - float(b[2]) / 0.13
			for corner: Array in [[a[0], 0.0, from], [a[1], 1.0, from], [b[0], 0.0, to], [b[0], 0.0, to], [a[1], 1.0, from], [b[1], 1.0, to]]:
				_sheet.surface_set_uv(Vector2(corner[2], corner[1]))
				_sheet.surface_add_vertex(corner[0])
	_sheet.surface_end()
