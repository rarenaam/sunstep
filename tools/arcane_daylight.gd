extends SceneTree
## Makes shaders/arcane/ out of the glowing shaders in Arcana/Shaders/. Run it
## again after a new version of the library has been put in Arcana/:
## godot --headless --path . --script res://tools/arcane_daylight.gd
##
## The library adds its light to what is behind it. In front of a sunlit valley
## that is white very soon, whatever the color. These versions hold back what is
## behind them as much as they give light themselves, so red stays red by day.

const FROM := "res://Arcana/Shaders/"
const TO := "res://shaders/arcane/"
const GLOWING := ["energy", "volume", "filament", "swarm", "breach_flux"]

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(TO)
	for name: String in GLOWING:
		var file := FileAccess.open(TO + name + ".gdshader", FileAccess.WRITE)
		file.store_string(by_daylight(name))
		file.close()
		print("made ", name)
	quit()

static func by_daylight(name: String) -> String:
	var code := FileAccess.get_file_as_string(FROM + name + ".gdshader")
	# What the light comes from sits in an include for two of them.
	var last := code.strip_edges().split("\n")[-1]
	if last.begins_with("#include"):
		code = code.replace(last, FileAccess.get_file_as_string(last.get_slice("\"", 1)))
	assert(code.contains("blend_add") and code.strip_edges().ends_with("}"))
	code = code.replace("blend_add", "blend_premul_alpha")
	if not code.contains("fog_disabled"):
		code = code.replace("unshaded,", "unshaded, fog_disabled,")
	code = code.replace("void vertex(){", "uniform float cover=1.;\nvoid vertex(){")
	code = code.strip_edges().trim_suffix("}")
	code += "\t// Light covers what is behind it.\n\tALBEDO*=ALPHA;\n\tALPHA=sat(cover*max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));\n}\n"
	return "// Made by tools/arcane_daylight.gd from " + name + ".gdshader in Arcana. Do not edit.\n" + code
