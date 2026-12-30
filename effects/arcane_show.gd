class_name ArcaneShow
extends Node3D
## Brings the Arcane VFX library (Arcana/) into the game. Whoever wants to
## show something asks for a look by name: ArcaneShow.play() for a moment that
## ends by itself, ArcaneShow.borrow() for something that stays. LOOKS says which
## effect of the library a look is and how it is changed for its use here. The
## library itself is never edited, so a newer one can take its place.
##
## Nothing here changes what happens in the game. Without a show, in a test of
## one piece for example, every call is simply ignored.

const Effect := preload("res://Arcana/Effect.gd")
const Registry := preload("res://Arcana/Registry.gd")
const DAYLIGHT := "res://shaders/arcane/"
## Moments further away than this are not worth drawing.
const REACH := 75.0
## The library is made for a dark stage. The valley asks for a bit more light.
const EMISSION := 1.4
const COVER := 0.7

const PALETTES := {
	"astral": {"primary": "2a63ff", "secondary": "42d6ff", "accent": "eaffff"},
	"hollow": {"primary": "7a22d8", "secondary": "c750ff", "accent": "f6dcff"},
	"ash": {"primary": "e8571c", "secondary": "ffa24a", "accent": "fff0d6"},
	"violet": {"primary": "a33fff", "secondary": "ff6afb", "accent": "fff3ff"},
	"mark": {"primary": "1a76f3", "secondary": "4be9ff", "accent": "eaffff"}
}

## id: the effect in the library. middle: the height that becomes the origin.
## without: parts that make no sense here, such as a pool of light on the ground
## below something that flies. still: the game does the moving. once: a loop that
## ends here. glow: more or less light than usual. ready: how many are made before
## the game starts.
const LOOKS := {
	# Fireball
	"fire_flight": {"id": "fire.fireball", "still": true, "middle": 1.18, "without": ["pool"], "glow": 1.0, "ready": 3},
	"fire_flight_wide": {"id": "fire.greater", "still": true, "middle": 1.37, "without": ["pool", "smoke"], "glow": 1.0, "ready": 3},
	"fire_hit": {"id": "combat.hit", "middle": 1.08, "glow": 0.75, "ready": 3},
	"fire_ring": {"id": "fire.ring", "once": true, "glow": 0.75, "ready": 2, "params": {"duration": 1.5, "decay": 0.6}},
	# Astral Form
	"astral_rise": {"id": "astral.awakening", "without": ["figure", "column"], "ready": 1, "params": {"speed": 3.6}},
	"astral_wings": {"id": "astral.wings", "middle": 1.47, "without": ["pool", "embers"], "ready": 1},
	"astral_leave": {"id": "astral.dissolve", "ready": 1, "params": {"speed": 2.2}},
	# Rifts
	"rift_beyond": {"id": "rifts.rift", "ready": 0},
	"rift_opening": {"id": "rifts.opening", "without": ["gate"], "ready": 1},
	"rift_tharser": {"id": "rifts.fracture", "ready": 1, "params": {"primary": "2457ff", "secondary": "41c9ff", "accent": "eaffff"}},
	"rift_arrival": {"id": "rifts.arrival", "ready": 1, "params": {"speed": 1.5}},
	"rift_departure": {"id": "rifts.departure", "ready": 1, "params": {"speed": 1.6}},
	# The Hollow
	"hollow_hit": {"id": "combat.hit", "middle": 1.08, "colors": "hollow", "ready": 3},
	"hollow_herald": {"id": "void.rupture", "middle": 1.27, "ready": 1},
	"hollow_coming": {"id": "void.mantle", "middle": 1.15, "once": true, "without": ["pool", "figure"], "ready": 1, "params": {"duration": 2.6}},
	"hollow_crystal": {"id": "combat.break", "middle": 1.34, "ready": 2},
	# Moments
	"anchor_lit": {"id": "rituals.unlock", "middle": 1.41, "colors": "mark", "ready": 1},
	"well_held": {"id": "healing.burst", "ready": 1},
	"ritual": {"id": "rituals.converge", "without": ["orb"], "ready": 1, "params": {"speed": 0.62}},
	"growth": {"id": "rituals.lotus", "once": true, "without": ["figure"], "colors": "mark", "ready": 1, "params": {"duration": 3.4, "decay": 0.45}}
}

## A moment begins, for whoever wants to know.
signal started(look: String, at: Vector3)

static var stage: ArcaneShow
static var _daylight := {}

## 0 to 2, follows the picture quality.
var tier := 2
var _idle := {}
var _busy: Array[Effect] = []

func _enter_tree() -> void:
	stage = self

func _exit_tree() -> void:
	if stage == self:
		stage = null

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

# --- Asking for something ---

## Shows something that ends by itself. It looks along `way` (its own +X), and
## `up` says what is up for it. `anywhere`: also when the camera is not there yet.
static func play(look: String, at: Vector3, size := 1.0, way := Vector3.RIGHT, colors := "", up := Vector3.UP, anywhere := false) -> void:
	if stage == null or not stage.is_inside_tree():
		return
	var eye := stage.get_viewport().get_camera_3d()
	if not anywhere and eye != null and eye.global_position.distance_to(at) > REACH:
		return
	var effect := stage._take(look, colors)
	effect.global_transform = Transform3D(basis_along(way, up).scaled(Vector3.ONE * size), at)
	effect.show()
	effect.playing = true
	stage.started.emit(look, at)

## Something that stays until give_back(). It moves along with its new parent.
## Returns null when there is no show.
static func borrow(look: String, parent: Node3D, colors := "") -> Node3D:
	if stage == null or not stage.is_inside_tree():
		return null
	var effect := stage._take(look, colors)
	stage.remove_child(effect)
	parent.add_child(effect)
	effect.transform = Transform3D.IDENTITY
	effect.show()
	effect.playing = true
	return effect

static func give_back(effect: Node3D) -> void:
	if effect == null or not is_instance_valid(effect):
		return
	if stage == null or not stage.is_inside_tree():
		effect.queue_free()
		return
	if effect.get_parent() != stage:
		effect.get_parent().remove_child(effect)
		stage.add_child(effect)
	stage._put_away(effect)

## How bright something borrowed is, 1 being normal.
static func shine(effect: Node3D, strength: float) -> void:
	if effect != null:
		effect.params.emission = _light_of(effect) * strength

static func basis_along(way: Vector3, up := Vector3.UP) -> Basis:
	var x := way.normalized() if way.length_squared() > 0.0001 else Vector3.RIGHT
	if absf(x.dot(up.normalized())) > 0.98:
		up = Vector3.RIGHT if absf(x.x) < 0.9 else Vector3.BACK
	var z := x.cross(up).normalized()
	return Basis(x, z.cross(x), z)

## The ground right below a place: [point, normal], or nothing.
static func ground(at: Vector3, depth: float, mask := 1) -> Array:
	if stage == null or not stage.is_inside_tree():
		return []
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * depth, mask)
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(ray)
	return [] if hit.is_empty() else [hit.position, hit.normal]

# --- Keeping them ---

## Follows the picture quality. What is being shown right now changes at once,
## the rest when it is needed again.
func set_tier(level: int) -> void:
	level = clampi(level, 0, 2)
	if level == tier:
		return
	tier = level
	# Some left together with whoever borrowed them.
	_busy.assign(_busy.filter(func(effect: Variant) -> bool: return is_instance_valid(effect)))
	for effect in _busy:
		var moment: float = effect.elapsed
		_configure(effect)
		effect.seek(moment)

## Makes everything that a game is likely to need and draws it once behind the
## title screen, too small to see, so nothing falters the first time.
func rehearse(view: Node3D) -> void:
	var made: Array[Effect] = []
	for look: String in LOOKS:
		for i in LOOKS[look].ready:
			if not is_inside_tree():
				return
			var effect := _make(look)
			_idle[look].append(effect)
			if i == 0:
				made.append(effect)
			await get_tree().process_frame
	for i in 3:
		for effect in made:
			if not is_instance_valid(effect) or not is_inside_tree() or not is_instance_valid(view):
				return
			if effect in _busy:
				continue
			effect.seek(effect.duration() * 0.4)
			effect.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.001), view.global_position - view.global_basis.z * 3.0)
			effect.show()
		await get_tree().process_frame
	for effect in made:
		if is_instance_valid(effect) and not effect in _busy:
			effect.hide()

func _take(look: String, colors: String) -> Effect:
	var waiting: Array = _idle.get(look, [])
	while not waiting.is_empty() and not is_instance_valid(waiting.back()):
		waiting.pop_back()
	var effect: Effect = _make(look) if waiting.is_empty() else waiting.pop_back()
	if colors.is_empty():
		colors = LOOKS[look].get("colors", "")
	if effect.quality != tier or effect.get_meta(&"colors") != colors:
		effect.set_meta(&"colors", colors)
		_configure(effect)
	effect.params.emission = _light_of(effect)
	effect.set_process(true)
	effect.seek(0.0)
	_busy.append(effect)
	return effect

func _put_away(effect: Effect) -> void:
	if not effect in _busy:
		return
	_busy.erase(effect)
	effect.playing = false
	effect.set_process(false)
	effect.hide()
	_idle[effect.get_meta(&"look")].append(effect)

func _make(look: String) -> Effect:
	if not _idle.has(look):
		_idle[look] = []
	var effect := Effect.new()
	effect.autoplay = false
	effect.name = look
	effect.set_meta(&"look", look)
	effect.set_meta(&"colors", LOOKS[look].get("colors", ""))
	effect.finished.connect(func() -> void:
		# Whoever borrowed it brings it back.
		if effect.get_parent() == self:
			_put_away(effect))
	_configure(effect)
	add_child(effect, true)
	effect.set_process(false)
	effect.hide()
	return effect

func _configure(effect: Effect) -> void:
	var look: Dictionary = LOOKS[effect.get_meta(&"look")]
	var wishes: Dictionary = look.get("params", {}).duplicate()
	wishes.merge(PALETTES.get(effect.get_meta(&"colors"), {}), true)
	wishes.emission = _light_of(effect)
	if look.get("once", false):
		wishes.loop = false
	elif look.get("still", false):
		wishes.loop = true
	effect.configure(_recipe(effect.get_meta(&"look")), wishes, tier)
	for node in effect.find_children("*", "GeometryInstance3D", true, false):
		var finish := (node as GeometryInstance3D).material_override as ShaderMaterial
		var other := _by_daylight(finish.shader) if finish != null else null
		if other != null:
			finish.shader = other
			finish.set_shader_parameter("cover", COVER)

static func _light_of(effect: Node3D) -> float:
	return EMISSION * float(LOOKS[effect.get_meta(&"look")].get("glow", 1.0))

## The recipe of a look: the one of the library, or a changed copy of it that
## only lives in memory.
static func _recipe(name: String) -> String:
	Registry.init()
	var look: Dictionary = LOOKS[name]
	if not (look.has("middle") or look.has("without") or look.has("still")):
		return look.id
	# The part after the dot tells the library which kind of rift it is.
	var id := name + "." + str(look.id).get_slice(".", 1)
	if not Registry.library.has(id):
		var recipe: Dictionary = Registry.library[look.id].duplicate(true)
		recipe.id = id
		if look.get("still", false):
			recipe.motion = "still"
		var parts := []
		for part: Dictionary in recipe.components:
			if part.type in look.get("without", []):
				continue
			part.y = float(part.y) - float(look.get("middle", 0.0))
			parts.append(part)
		recipe.components = parts
		Registry.library[id] = recipe
	return id

static func _by_daylight(shader: Shader) -> Shader:
	var name := shader.resource_path.get_file()
	if not _daylight.has(name):
		var path := DAYLIGHT + name
		_daylight[name] = load(path) if ResourceLoader.exists(path) else null
	return _daylight[name]
