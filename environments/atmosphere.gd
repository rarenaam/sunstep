class_name Atmosphere
extends Resource
## The light, the sky and the air of one time of day or one kind of place.
## The presets are in resources/moods and can be changed in the inspector.

@export_group("Light")
## Where the sun stands, seen from the ground.
@export var sun_place := Vector3(0.32, 0.40, -1.0)
@export_color_no_alpha var sun := Color("#ffb27a")
@export_range(0.0, 6.0) var sun_strength := 2.0
## Light that comes from the whole sky and reaches the shadows.
@export_color_no_alpha var shade := Color("#8f8bd0")
@export_range(0.0, 3.0) var shade_strength := 0.7

@export_group("Sky")
## Strength of all colors below. The picture is toned down again afterwards.
@export_range(0.2, 4.0) var sky_strength := 1.5
@export_color_no_alpha var zenith := Color("#3a3a72")
@export_color_no_alpha var middle := Color("#7d679c")
## The horizon, and the horizon where the sun is.
@export_color_no_alpha var haze := Color("#b08fae")
@export_color_no_alpha var glow := Color("#ff9d62")
@export_color_no_alpha var cloud_lit := Color("#ffb39a")
@export_color_no_alpha var cloud_shade := Color("#6d5f86")
@export_range(0.0, 1.0) var cloud_cover := 0.5
## Clouds turn around one point overhead, with light in their seams.
@export_range(0.0, 1.0) var storm := 0.0
@export_range(0.0, 1.0) var stars := 0.0

@export_group("Air")
## Part of the view that is lost per 100 meters.
@export_range(0.0, 1.0) var haze_amount := 0.35
## Extra mist close to the ground.
@export_range(0.0, 1.0) var mist := 0.25

@export_group("Ground")
@export_range(0.0, 1.0) var dampness := 0.6
@export_range(0.0, 1.0) var lamp_glow := 1.0
## Flowers that shine by themselves, fireflies and the light of the mark.
@export_range(0.0, 1.0) var magic := 0.0

@export_group("Picture")
@export_range(0.2, 3.0) var exposure := 1.0
@export_range(0.5, 1.5) var contrast := 1.05
@export_range(0.0, 2.0) var saturation := 1.05
@export_range(0.0, 2.0) var bloom := 0.7

const BLENDED := ["sun_place", "sun", "sun_strength", "shade", "shade_strength", "sky_strength", "zenith", "middle", "haze", "glow",
	"cloud_lit", "cloud_shade", "cloud_cover", "storm", "haze_amount", "mist", "dampness", "lamp_glow", "stars", "magic",
	"exposure", "contrast", "saturation", "bloom"]

## Something between this mood and another one.
func toward(other: Atmosphere, amount: float) -> Atmosphere:
	if amount <= 0.0:
		return self
	if amount >= 1.0:
		return other
	var between := Atmosphere.new()
	for property: String in BLENDED:
		between.set(property, lerp(get(property), other.get(property), amount))
	return between
