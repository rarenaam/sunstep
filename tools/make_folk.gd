extends SceneTree
## Makes the villagers out of the models that are already there: other clothes,
## other hair, a skirt, a hat. Run it again after changing a recipe:
##   godot --headless --path . --script res://tools/make_folk.gd
## The finished models land in assets/characters/folk.

const OUT := "res://assets/characters/folk/%s.res"
const SKIN := OutfitFinish.SKIN
const HAIR := OutfitFinish.HAIR
const KNIT := OutfitFinish.KNIT
const DENIM := OutfitFinish.DENIM
const HARD := OutfitFinish.HARD
enum Bone { PELVIS, SPINE, CHEST, HEAD, ARM_L, FOREARM_L, HAND_L, ARM_R, FOREARM_R, HAND_R, THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R }

## Which color of a base model is what.
const WARDROBE := {
	"guide": {"3b967a": "top", "267163": "trim", "8ccf9c": "extra", "764f40": "hair", "f8caaa": "skin", "e89373": "cheek",
		"935349": "mouth", "4b495f": "legs", "77728b": "seam", "e4dfc6": "sole", "ede3bc": "shoe", "fff1d2": "lace", "f0be5c": "accent"},
	"keeper": {"d89847": "top", "99603b": "trim", "71c4af": "extra", "ad623b": "hair", "da9256": "hair", "ffceb1": "skin", "eea48a": "cheek",
		"935349": "mouth", "384949": "legs", "687673": "seam", "e4dfc6": "sole", "694b47": "shoe", "fff1d2": "lace", "5f4735": "glasses"}
}
const STUFFS := {"top": KNIT, "trim": KNIT, "extra": KNIT, "hair": HAIR, "skin": SKIN, "cheek": SKIN, "mouth": SKIN, "legs": DENIM,
	"seam": DENIM, "sole": HARD, "shoe": HARD, "lace": HARD, "accent": HARD, "glasses": HARD, "eye": HARD}

var _at := PackedVector3Array()
var _facing := PackedVector3Array()
var _tints := PackedColorArray()
var _stuff := PackedFloat32Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _corners := PackedInt32Array()

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/characters/folk"))
	_nell()
	_tobias()
	_ada()
	_jory()
	_pim()
	_young_owen()
	_faceless()
	quit()

# --- The people ---

## The miller. Flour on her apron, and her hair under a scarf.
func _nell() -> void:
	_start("guide", ["hat", "pack", "pin", "brows", "mouth"], {"top": "#7391ad", "trim": "#5b7690", "hair": "#6b3d2a", "legs": "#4a4038", "seam": "#5a4e44",
		"shoe": "#5b4436", "accent": "#5b4436", "lace": "#cdbfa6", "sole": "#b9ab93"}, Vector3(0.87, 1.0, 0.95))
	_skirt("#a0674f", 0.955, 0.33, 0.205, 0.33)
	_apron("#efe6d2", 0.30)
	_dome(Vector3(0, 1.632, 0.016), Vector3(0, 0.955, 0.295), Vector3(0.204, 0.186, 0.199), 1.46, "#efe3cb", KNIT, Bone.HEAD)
	_ball(Vector3(0, 1.545, 0.185), Vector3(0.055, 0.045, 0.04), "#efe3cb", KNIT, Bone.HEAD)
	_ball(Vector3(-0.045, 1.49, 0.19), Vector3(0.022, 0.06, 0.02), "#efe3cb", KNIT, Bone.HEAD)
	_ball(Vector3(0.045, 1.485, 0.19), Vector3(0.022, 0.065, 0.02), "#efe3cb", KNIT, Bone.HEAD)
	_lashes()
	_cheer("#5a3222", 0.010)
	_fringe("#6b3d2a")
	_save("nell")

## The old man who looks after the lanterns.
func _tobias() -> void:
	_start("keeper", ["apron", "straps", "tufts", "curls", "brows"], {"top": "#6d7257", "trim": "#4f5340", "hair": "#d9d3c6", "cheek": "#e3a08a", "legs": "#4b4239",
		"seam": "#5c5146", "shoe": "#3f342d", "extra": "#3f342d", "glasses": "#a88a4c"}, Vector3(0.95, 0.98, 0.97))
	# A flat cap, and a beard that has had many years.
	_dome(Vector3(0, 1.668, 0.008), Vector3(0, 0.985, 0.17), Vector3(0.207, 0.128, 0.215), 1.62, "#6b6052", KNIT, Bone.HEAD)
	_ball(Vector3(0, 1.682, -0.165), Vector3(0.125, 0.016, 0.085), "#4b433a", KNIT, Bone.HEAD)
	for side in [-1.0, 1.0]:
		_dome(Vector3(side * 0.068, 1.626, -0.172), Vector3(side * 0.30, 1.0, 0.0), Vector3(0.038, 0.0135, 0.014), PI, "#e6e1d6", HAIR, Bone.HEAD)
	_ball(Vector3(0, 1.40, -0.115), Vector3(0.105, 0.085, 0.065), "#d9d3c6", HAIR, Bone.HEAD)
	_ball(Vector3(0, 1.345, -0.105), Vector3(0.07, 0.075, 0.05), "#d0c9ba", HAIR, Bone.HEAD)
	# His scarf.
	_ring(Vector3(0, 1.345, -0.005), 0.115, 0.043, "#9c4a3c", KNIT, Bone.CHEST)
	_save("tobias")

## Everything that flowers in the village goes through her hands.
func _ada() -> void:
	_start("guide", ["hat", "pack", "pin", "brows", "mouth"], {"top": "#e3b457", "trim": "#c2913c", "hair": "#a5652f", "skin": "#e2ab86", "cheek": "#d5836a", "legs": "#6c5442", "seam": "#7a604c",
		"shoe": "#6f8f56", "accent": "#5c7a47", "lace": "#e8dcc0", "sole": "#c9bb9e"}, Vector3(0.85, 0.99, 0.94))
	_skirt("#6f8f5a", 0.955, 0.30, 0.198, 0.345)
	# Her braid.
	for i in 6:
		var share := i / 5.0
		var size := lerpf(0.05, 0.032, share)
		_ball(Vector3(0.012 * sin(i * 2.4), lerpf(1.50, 1.17, share), lerpf(0.165, 0.2, share)), Vector3(size, 0.045, size * 0.85), "#a5652f", HAIR,
			Bone.HEAD if i < 2 else Bone.CHEST)
	_ball(Vector3(0, 1.128, 0.2), Vector3(0.02, 0.018, 0.02), "#d86a5a", KNIT, Bone.CHEST)
	# A straw hat with a wide brim.
	var up := Vector3(0, 0.985, 0.17)
	_dome(Vector3(0, 1.668, 0.012), up, Vector3(0.186, 0.15, 0.186), 1.5, "#e2c07a", KNIT, Bone.HEAD)
	_brim(Vector3(0, 1.688, 0.012), up, 0.165, 0.335, "#ddb86f", KNIT)
	_ring(Vector3(0, 1.70, 0.012), 0.183, 0.014, "#c65f4e", KNIT, Bone.HEAD, up, 1.6)
	_lashes()
	_cheer("#7d4a22", 0.014, 0.040)
	_save("ada")

## He is always just about to run.
func _jory() -> void:
	_start("keeper", ["apron", "straps", "beard", "glasses", "brows", "mouth"], {"top": "#3f938f", "trim": "#2f716f", "hair": "#d3a251", "legs": "#6a5a4a", "seam": "#7a6855",
		"shoe": "#a8503c", "extra": "#a8503c", "sole": "#ddd2ba"}, Vector3(0.9, 1.0, 0.95))
	_band("#e8dcc0", 1.10, 1.17)
	_cheer("#a87c38", 0.016, 0.044)
	_save("jory")

## The fastest feet of the village, and the only one who asks everything.
func _pim() -> void:
	_start("guide", ["hat", "pack", "pin", "brows", "mouth"], {"top": "#e07f63", "trim": "#c4614a", "hair": "#4a2f28", "legs": "#cfc3a8", "seam": "#d8cdb4",
		"shoe": "#4f7d9a", "accent": "#4f7d9a", "sole": "#e4dfc6"}, Vector3(0.84, 1.0, 0.92))
	_skirt("#d0714f", 0.955, 0.56, 0.192, 0.315)
	for side in [-1.0, 1.0]:
		_ball(Vector3(side * 0.185, 1.625, 0.075), Vector3(0.028, 0.028, 0.028), "#f2d27c", KNIT, Bone.HEAD)
		_ball(Vector3(side * 0.232, 1.575, 0.095), Vector3(0.056, 0.082, 0.056), "#4a2f28", HAIR, Bone.HEAD)
		_ball(Vector3(side * 0.252, 1.50, 0.105), Vector3(0.036, 0.055, 0.036), "#4a2f28", HAIR, Bone.HEAD)
	_dome(Vector3(0, 1.628, 0.006), Vector3(0, 0.995, 0.10), Vector3(0.190, 0.163, 0.186), 1.38, "#4a2f28", HAIR, Bone.HEAD)
	_lashes()
	_cheer("#3a251f", 0.016, 0.040)
	_fringe("#4a2f28")
	_save("pim")

# --- Only in a memory ---

## Owen, the way he looked the night it happened.
func _young_owen() -> void:
	_start("keeper", ["apron", "straps", "beard", "glasses", "brows", "mouth"], {"top": "#c9b891", "trim": "#a08b62", "hair": "#8c4a2a", "legs": "#4c443b", "seam": "#5a5046",
		"shoe": "#54402f", "extra": "#54402f", "sole": "#a89a80"}, Vector3(0.86, 1.0, 0.92))
	_cheer("#6e381f", -0.006, 0.030)
	_save("young_owen")

## Somebody of the UPPER, in a mantle down to the ground. There is nothing to
## see under the hood.
func _faceless() -> void:
	var cloth := "#2a3252"
	_start("guide", ["hat", "pack", "pin", "brows", "mouth", "hair", "cheek", "eye"], {"top": cloth, "trim": "#7fa8dd", "skin": "#0b0d18", "legs": "#1c2138", "seam": "#1c2138",
		"shoe": "#1c2138", "accent": "#1c2138", "lace": "#1c2138", "sole": "#1c2138"}, Vector3(1.0, 1.0, 1.0))
	var weigh := func(p: Vector3) -> Dictionary:
		if p.y > 1.12:
			return {Bone.CHEST: 1.0}
		var down := clampf((1.12 - p.y) / 0.3, 0.0, 1.0)
		return {Bone.CHEST: 1.0 - down, Bone.PELVIS: down}
	var folds := func(turn: float, share: float) -> float: return 1.0 + 0.07 * share * sin(turn * 11.0) + 0.035 * share * sin(turn * 7.0 + 0.6)
	var body := [[1.44, 0.13], [1.40, 0.215], [1.30, 0.262], [1.12, 0.262], [0.92, 0.268], [0.70, 0.30], [0.46, 0.345], [0.24, 0.395], [0.10, 0.43], [0.012, 0.45]]
	_lathe(body, Vector2(1.0, 0.82), 0.02, cloth, KNIT, weigh, folds, 56, false)
	var hem := func(turn: float, share: float) -> float: return folds.call(turn, 0.92 + 0.08 * share)
	_lathe([[0.075, 0.448], [0.002, 0.464]], Vector2(1.0, 0.82), 0.02, "#7fa8dd", HARD, weigh, hem, 56, false)
	var shoulders := [[1.50, 0.12], [1.45, 0.21], [1.36, 0.285], [1.24, 0.315], [1.16, 0.325]]
	_lathe(shoulders, Vector2(1.0, 0.80), 0.02, "#343f66", KNIT, func(_p: Vector3) -> Dictionary: return {Bone.CHEST: 1.0}, folds, 44, false)
	var edge := func(turn: float, _share: float) -> float: return folds.call(turn, 1.0)
	_lathe([[1.185, 0.337], [1.140, 0.342]], Vector2(1.0, 0.80), 0.02, "#7fa8dd", HARD, func(_p: Vector3) -> Dictionary: return {Bone.CHEST: 1.0}, edge, 44, false)
	_dome(Vector3(0, 1.575, 0.03), Vector3(0, 0.88, 0.47), Vector3(0.225, 0.265, 0.24), 1.95, "#343f66", KNIT, Bone.HEAD)
	_ring(Vector3(0, 1.46, 0.0), 0.150, 0.045, "#343f66", KNIT, Bone.CHEST)
	# Hands of light, and a face that stays in the dark.
	for i in _at.size():
		if _at[i].y > 1.43 and _stuff[i] == SKIN:
			_at[i] = Vector3(0, 1.58, 0.05) + (_at[i] - Vector3(0, 1.58, 0.0)) * Vector3(0.80, 0.80, 0.55)
			_tints[i] = Color("#04050a").srgb_to_linear()
		if _at[i].y < 0.89 and _at[i].y > 0.76 and absf(_at[i].x) > 0.30 and _stuff[i] == SKIN:
			_tints[i] = Color("#cfe4ff").srgb_to_linear()
	_save("faceless")

# --- Clothes ---

## From the waist down to `hem`. It follows the legs.
func _skirt(tint: String, top: float, hem: float, waist: float, wide: float) -> void:
	var rings := []
	for i in 9:
		var share := i / 8.0
		rings.append([lerpf(top, hem, share), lerpf(waist, wide, pow(share, 0.82))])
	var weigh := func(p: Vector3) -> Dictionary:
		var down := clampf((0.92 - p.y) / 0.42, 0.0, 1.0)
		var right := smoothstep(-0.14, 0.14, p.x)
		return {Bone.PELVIS: 1.0 - 0.66 * down, Bone.THIGH_L: 0.66 * down * (1.0 - right), Bone.THIGH_R: 0.66 * down * right}
	var folds := func(turn: float, share: float) -> float: return 1.0 + 0.045 * share * sin(turn * 9.0) + 0.02 * share * sin(turn * 5.0 + 1.0)
	_lathe(rings, Vector2(1.0, 0.86), 0.012, tint, KNIT, weigh, folds, 40, false)
	_lathe(rings, Vector2(0.97, 0.83), 0.012, Color(tint).darkened(0.45).to_html(false), KNIT, weigh, folds, 40, true)

func _apron(tint: String, hem: float) -> void:
	var weigh := func(p: Vector3) -> Dictionary:
		if p.y > 0.95:
			return {Bone.SPINE: 1.0} if p.y > 1.06 else {Bone.PELVIS: 0.5, Bone.SPINE: 0.5}
		var down := clampf((0.92 - p.y) / 0.42, 0.0, 1.0)
		var right := smoothstep(-0.14, 0.14, p.x)
		return {Bone.PELVIS: 1.0 - 0.66 * down, Bone.THIGH_L: 0.66 * down * (1.0 - right), Bone.THIGH_R: 0.66 * down * right}
	# A sheet in front, bent around the body.
	var rows := 14
	var across := 10
	var first := _at.size()
	for i in rows + 1:
		var share := i / float(rows)
		var y := lerpf(1.24, hem + 0.05, share)
		var half := 0.115 if y > 1.0 else lerpf(0.16, 0.225, clampf((1.0 - y) / 0.6, 0.0, 1.0))
		var out := 0.163 if y > 0.95 else lerpf(0.183, 0.325, clampf((0.95 - y) / 0.62, 0.0, 1.0))
		for j in across + 1:
			var x := lerpf(-half, half, j / float(across))
			var bend := out * sqrt(maxf(0.0, 1.0 - pow(x / (out * 1.42), 2.0)))
			_vertex(Vector3(x, y, -bend - 0.012), Vector3(x * 1.1, 0.12, -bend).normalized(), tint, KNIT, weigh.call(Vector3(x, y, -bend)))
	_sheet(first, rows, across)

## A stripe around the chest.
func _band(tint: String, low: float, high: float) -> void:
	for i in _at.size():
		if _stuff[i] == KNIT and _at[i].y > low and _at[i].y < high and absf(_at[i].x) < 0.3:
			_tints[i] = Color(tint).srgb_to_linear()

## A dark line on the upper edge of both eyes.
func _lashes() -> void:
	for side in [-1.0, 1.0]:
		_dome(Vector3(side * 0.072, 1.6005, -0.1635), Vector3(side * -0.17, 1.0, 0.0), Vector3(0.031, 0.0052, 0.0135), PI, "#2c201d", HARD, Bone.HEAD)

## Round eyebrows and a smile. `joy` is how far the corners go up, in meters.
func _cheer(brow: String, joy: float, wide := 0.036, thick := 0.0072) -> void:
	for side in [-1.0, 1.0]:
		for i in 5:
			var share := i / 4.0
			var x := lerpf(0.034, 0.102, share)
			_ball(Vector3(side * x, 1.624 + 0.013 * sin((0.34 + 0.66 * share) * PI), -0.1785 + 0.036 * share * share), Vector3(0.0135, thick * (1.0 - 0.45 * share), 0.0125), brow, HAIR, Bone.HEAD)
	for i in 9:
		var share := i / 4.0 - 1.0
		_ball(Vector3(share * wide, 1.478 + joy * share * share, -0.1815 + 0.012 * share * share), Vector3(0.0072, 0.0056, 0.0065), "#8a4438", SKIN, Bone.HEAD)

## Hair that falls over the forehead.
func _fringe(tint: String) -> void:
	for i in 7:
		var share := i / 3.0 - 1.0
		_dome(Vector3(share * 0.125, 1.688 - 0.012 * share * share, -0.137 + 0.075 * share * share), Vector3(share * 0.7, 1.0, 0.25), Vector3(0.034, 0.052, 0.030), PI, tint, HAIR, Bone.HEAD)

# --- Shapes ---

func _ball(center: Vector3, radii: Vector3, tint: String, stuff: float, bone: int) -> void:
	_dome(center, Vector3.UP, radii, PI, tint, stuff, bone)

## Part of an ellipsoid, from the crown down to `reach` radians.
func _dome(center: Vector3, up: Vector3, radii: Vector3, reach: float, tint: String, stuff: float, bone: int) -> void:
	var stand := _stand(up)
	var rows := clampi(roundi(reach * 5.0), 6, 14)
	var around := 22
	var first := _at.size()
	for i in rows + 1:
		var down := reach * i / rows
		for j in around + 1:
			var turn := TAU * j / around
			var on := Vector3(cos(turn) * sin(down), cos(down), sin(turn) * sin(down))
			_vertex(center + stand * (on * radii), (stand * (on / radii)).normalized(), tint, stuff, {bone: 1.0})
	_sheet(first, rows, around)

## A rope that goes all the way around.
func _ring(center: Vector3, wide: float, thick: float, tint: String, stuff: float, bone: int, up := Vector3.UP, tall := 1.0) -> void:
	var stand := _stand(up)
	var first := _at.size()
	var rows := 9
	var around := 26
	for i in rows + 1:
		var roll := -TAU * i / rows
		for j in around + 1:
			var turn := TAU * j / around
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var on := out * cos(roll) + Vector3.UP * sin(roll) * tall
			_vertex(center + stand * (out * wide + on * thick), (stand * on).normalized(), tint, stuff, {bone: 1.0})
	_sheet(first, rows, around)

func _brim(center: Vector3, up: Vector3, inner: float, outer: float, tint: String, stuff: float) -> void:
	var stand := _stand(up)
	for under in [false, true]:
		var first := _at.size()
		var rows := 5
		var around := 34
		for i in rows + 1:
			var share := i / float(rows)
			for j in around + 1:
				var turn := TAU * j / around
				var out := lerpf(inner, outer, share)
				var sag := -0.035 * share * share + 0.012 * share * sin(turn * 3.0 + 0.7)
				_vertex(center + stand * Vector3(cos(turn) * out, sag - (0.007 if under else 0.0), sin(turn) * out),
					stand * Vector3(cos(turn) * 0.1, -1.0 if under else 1.0, sin(turn) * 0.1).normalized(),
					Color(tint).darkened(0.3).to_html(false) if under else tint, stuff, {Bone.HEAD: 1.0})
		_sheet(first, rows, around)

## Rings of [height, radius] around the middle of the body.
func _lathe(rings: Array, squash: Vector2, back: float, tint: String, stuff: float, weigh: Callable, folds: Callable, around: int, inside: bool) -> void:
	var first := _at.size()
	for i in rings.size():
		var share := i / float(rings.size() - 1)
		for j in around + 1:
			var turn := TAU * j / around
			var out: float = rings[i][1] * folds.call(turn, share)
			var p := Vector3(cos(turn) * out * squash.x, rings[i][0], sin(turn) * out * squash.y + back)
			var normal := Vector3(cos(turn) / squash.x, 0.35, sin(turn) / squash.y).normalized() * (-1.0 if inside else 1.0)
			_vertex(p, normal, tint, stuff, weigh.call(p))
	_sheet(first, rings.size() - 1, around)

## Two triangles for every square of a sheet, with their fronts where the
## normals point.
func _sheet(first: int, rows: int, around: int) -> void:
	for i in rows:
		for j in around:
			var a := first + i * (around + 1) + j
			var b := a + around + 1
			_triangle(a, a + 1, b)
			_triangle(a + 1, b + 1, b)

func _triangle(a: int, b: int, c: int) -> void:
	var front := (_at[c] - _at[a]).cross(_at[b] - _at[a])
	if front.length_squared() < 1e-14:
		return
	var turned := front.dot(_facing[a] + _facing[b] + _facing[c]) < 0.0
	_corners.append_array([a, c, b] if turned else [a, b, c])

func _stand(up: Vector3) -> Basis:
	up = up.normalized()
	var right := up.cross(Vector3.FORWARD).normalized() * -1.0
	return Basis(right, up, right.cross(up))

func _vertex(p: Vector3, normal: Vector3, tint: String, stuff: float, shares: Dictionary) -> void:
	_at.push_back(p)
	_facing.push_back(normal)
	_tints.push_back(Color(tint).srgb_to_linear())
	_stuff.push_back(stuff)
	var keys := shares.keys()
	for i in 4:
		_bones.push_back(keys[i] if i < keys.size() else 0)
		_weights.push_back(shares[keys[i]] if i < keys.size() else 0.0)

# --- The base model ---

func _start(base: String, without: Array, dye: Dictionary, build: Vector3) -> void:
	for list in [_at, _facing, _tints, _stuff, _bones, _weights, _corners]:
		list.clear()
	var model: Node = load("res://assets/characters/%s.glb" % base).instantiate()
	var source := (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_arrays(0)
	var at: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var part := _parts(at, source[Mesh.ARRAY_INDEX])
	var bounds := {}
	for i in at.size():
		bounds[part[i]] = (bounds[part[i]] as AABB).expand(at[i]) if bounds.has(part[i]) else AABB(at[i], Vector3.ZERO)
	var kept := PackedInt32Array()
	kept.resize(at.size())
	for i in at.size():
		var hex: String = source[Mesh.ARRAY_COLOR][i].linear_to_srgb().to_html(false)
		var what: String = WARDROBE[base].get(hex, "eye")
		kept[i] = -1
		if _name(what, bounds[part[i]]) in without:
			continue
		kept[i] = _at.size()
		var p := at[i]
		# Slimmer everywhere but in the face.
		var slim := 1.0 - smoothstep(1.36, 1.44, p.y)
		_at.push_back(p * Vector3.ONE.lerp(build, slim))
		_facing.push_back(source[Mesh.ARRAY_NORMAL][i])
		_tints.push_back(Color(dye[what]).srgb_to_linear() if dye.has(what) else source[Mesh.ARRAY_COLOR][i])
		_stuff.push_back(STUFFS[what])
		for k in 4:
			_bones.push_back(source[Mesh.ARRAY_BONES][i * 4 + k])
			_weights.push_back(source[Mesh.ARRAY_WEIGHTS][i * 4 + k])
	var corners: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	for t in corners.size() / 3:
		if kept[corners[t * 3]] >= 0:
			for k in 3:
				_corners.push_back(kept[corners[t * 3 + k]])
	model.free()

## The models are made of loose parts. Vertices that touch belong together.
func _parts(at: PackedVector3Array, corners: PackedInt32Array) -> PackedInt32Array:
	var parent := PackedInt32Array()
	parent.resize(at.size())
	var known := {}
	for i in at.size():
		var key := at[i].snappedf(0.0002)
		if not known.has(key):
			known[key] = i
		parent[i] = known[key]
	for t in corners.size() / 3:
		var a := _root(parent, corners[t * 3])
		parent[_root(parent, corners[t * 3 + 1])] = a
		parent[_root(parent, corners[t * 3 + 2])] = a
	for i in at.size():
		parent[i] = _root(parent, i)
	return parent

func _root(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

func _name(what: String, bounds: AABB) -> String:
	var middle := bounds.get_center()
	match what:
		"trim", "extra", "accent":
			if middle.y > 1.6:
				return "hat"
			if middle.z > 0.1 and middle.y > 1.0:
				return "pack"
			if what == "trim" and middle.z < -0.1 and middle.y > 1.0:
				return "apron"
			if what == "extra" and middle.y > 0.9:
				return "straps"
			if what == "accent" and middle.y > 1.1:
				return "pin"
		"hair":
			if middle.y < 1.53 and middle.z < -0.05:
				return "beard"
			if middle.z < -0.14 and middle.y > 1.6 and middle.y < 1.63:
				return "brows"
			if bounds.position.y > 1.625 and bounds.size.z < 0.17:
				return "tufts" if bounds.size.z < 0.12 else "curls"
		"glasses":
			return "glasses"
	return what

# --- The finished model ---

func _save(id: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var rest := PackedFloat32Array()
	var facing := PackedFloat32Array()
	for i in _at.size():
		rest.append_array([_at[i].x, _at[i].y, _at[i].z, _stuff[i]])
		facing.append_array([_facing[i].x, _facing[i].y, _facing[i].z])
	arrays[Mesh.ARRAY_VERTEX] = _at.duplicate()
	arrays[Mesh.ARRAY_NORMAL] = _facing.duplicate()
	arrays[Mesh.ARRAY_COLOR] = _tints.duplicate()
	arrays[Mesh.ARRAY_BONES] = _bones.duplicate()
	arrays[Mesh.ARRAY_WEIGHTS] = _weights.duplicate()
	arrays[Mesh.ARRAY_CUSTOM0] = rest
	arrays[Mesh.ARRAY_CUSTOM1] = facing
	arrays[Mesh.ARRAY_INDEX] = _corners.duplicate()
	var draft := ImporterMesh.new()
	draft.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "Folk", OutfitFinish.FORMAT)
	draft.generate_lods(60.0, 25.0, [])
	var mesh := draft.get_mesh()
	mesh.resource_name = id.capitalize()
	var error := ResourceSaver.save(mesh, OUT % id, ResourceSaver.FLAG_COMPRESS)
	print("%s   %d points, %d triangles, %d lighter versions, error %d" % [id, _at.size(), _corners.size() / 3, draft.get_surface_lod_count(0), error])
