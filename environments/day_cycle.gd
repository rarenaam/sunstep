class_name DayCycle
extends Resource
## A day above the clouds: which mood belongs to which hour and how the sun and
## the moon travel. Everything can be changed in resources/day_cycle.tres.

@export_group("Clock")
## Real minutes for one whole day.
@export_range(1.0, 120.0) var minutes := 24.0
## The part of those minutes that is night.
@export_range(0.05, 0.9) var night_share := 0.30
@export_range(0.0, 24.0) var start_hour := 17.0
@export_range(0.0, 24.0) var sunrise := 5.4
@export_range(0.0, 24.0) var sunset := 20.4

@export_group("Moods")
## Every mood holds at its hour. In between, one turns into the next.
@export var hours := PackedFloat32Array([5.0, 6.4, 8.6, 12.4, 16.2, 18.6, 20.2, 21.6])
@export var moods: Array[Atmosphere] = []

@export_group("Sun and moon")
## Per hour the compass direction and the height, both in degrees.
@export var sun_path := PackedVector3Array([Vector3(5.4, 100, 5), Vector3(8.6, 122, 27), Vector3(12.4, 160, 52),
	Vector3(16.2, 218, 38), Vector3(18.6, 290, 17.5), Vector3(20.4, 306, 4)])
@export var moon_path := PackedVector3Array([Vector3(20.4, 205, 12), Vector3(24.0, 250, 40), Vector3(29.4, 305, 14)])
## Hours it takes the one to fade before the other rises.
@export_range(0.05, 3.0) var handover := 0.75

## From 0 to 1, where 0 is sunrise.
func phase_at(hour: float) -> float:
	var day := sunset - sunrise
	var since := fposmod(hour - sunrise, 24.0)
	if since < day:
		return since / day * (1.0 - night_share)
	return 1.0 - night_share + (since - day) / (24.0 - day) * night_share

func hour_at(phase: float) -> float:
	var day := sunset - sunrise
	phase = fposmod(phase, 1.0)
	if phase < 1.0 - night_share:
		return sunrise + phase / (1.0 - night_share) * day
	return fposmod(sunset + (phase - 1.0 + night_share) / night_share * (24.0 - day), 24.0)

func is_night(hour: float) -> bool:
	return hour < sunrise or hour >= sunset

func mood_at(hour: float) -> Atmosphere:
	var count := hours.size()
	for i in count:
		var from := hours[i]
		var to := hours[(i + 1) % count] + (24.0 if i == count - 1 else 0.0)
		var at := hour if hour >= from else hour + 24.0
		if at >= from and at < to:
			return moods[i].toward(moods[(i + 1) % count], smoothstep(0.0, 1.0, (at - from) / (to - from)))
	return moods[0]

## Where the light comes from.
func light_way(hour: float) -> Vector3:
	var path := sun_path
	if is_night(hour):
		path = moon_path
		if hour < sunrise:
			hour += 24.0
	var spot := path[path.size() - 1]
	for i in path.size() - 1:
		if hour <= path[i + 1].x:
			var before := path[maxi(i - 1, 0)]
			var after := path[mini(i + 2, path.size() - 1)]
			var share := clampf((hour - path[i].x) / (path[i + 1].x - path[i].x), 0.0, 1.0)
			spot = path[i].cubic_interpolate_in_time(path[i + 1], before, after, share,
				path[i + 1].x - path[i].x, before.x - path[i].x, after.x - path[i].x) if before != path[i] and after != path[i + 1] \
				else path[i].lerp(path[i + 1], share)
			break
	var round := deg_to_rad(spot.y)
	var height := deg_to_rad(spot.z)
	return Vector3(cos(round) * cos(height), sin(height), sin(round) * cos(height))

## Around sunrise and sunset the light sinks away for a moment, so nobody sees
## the sun and the moon trade places.
func light_share(hour: float) -> float:
	var gap := minf(_apart(hour, sunrise), _apart(hour, sunset))
	return smoothstep(0.0, handover, gap)

func _apart(a: float, b: float) -> float:
	var gap := absf(fposmod(a - b, 24.0))
	return minf(gap, 24.0 - gap)
