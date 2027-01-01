class_name WaterRings
extends Node
## The waves that somebody makes in the water. The water shader draws them, so
## there are never more than it knows places for.

const MOST := 12
const LASTING := 3.4

static var _live: WaterRings

var _sheets: Array[ShaderMaterial] = []
## x, z, age and strength.
var _rings: Array[Vector4] = []
var _shown := 0

static func add(at: Vector3, strength: float) -> void:
	if not is_instance_valid(_live):
		return
	if _live._rings.size() >= MOST:
		_live._rings.pop_front()
	_live._rings.push_back(Vector4(at.x, at.z, 0.0, clampf(strength, 0.0, 1.5)))

static func count() -> int:
	return _live._rings.size() if is_instance_valid(_live) else 0

func setup(sheets: Array[ShaderMaterial]) -> void:
	name = "Rings"
	_sheets = sheets
	_live = self

func _process(delta: float) -> void:
	if _rings.is_empty() and _shown == 0:
		return
	var fresh: Array[Vector4] = []
	for ring in _rings:
		ring.z += delta
		if ring.z < LASTING:
			fresh.push_back(ring)
	_rings = fresh
	_shown = _rings.size()
	var all := PackedVector4Array(_rings)
	all.resize(MOST)
	for sheet in _sheets:
		sheet.set_shader_parameter("rings", all)
		sheet.set_shader_parameter("ring_count", _shown)
