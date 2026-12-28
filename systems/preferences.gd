class_name SunskipPreferences
extends RefCounted

const FILE := "user://settings.cfg"
const BUSES := [&"Master", &"Effects", &"Ambience"]
const STORE := preload("res://progression/local_store.gd")

var file_path := FILE
var sensitivity := 1.0
var master := 0.88
var effects := 0.83
var ambience := 0.65
var motion := true
## A level of PictureQuality, or -1 to let the game choose.
var quality := PictureQuality.AUTOMATIC
var fitting_quality := PictureQuality.HIGH
var bright_day := false
var show_fps := false
var player_name := ""
var last_code := ""
var last_password := ""
var host_password := ""
var host_address := ""

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var contents: String = STORE.read(file_path, _valid)
	if not contents.is_empty() and cfg.parse(contents) == OK:
		sensitivity = clampf(float(cfg.get_value("camera", "sensitivity", sensitivity)), 0.25, 2.50)
		motion = bool(cfg.get_value("camera", "motion", motion))
		master = clampf(float(cfg.get_value("audio", "master", master)), 0.0, 1.0)
		effects = clampf(float(cfg.get_value("audio", "effects", effects)), 0.0, 1.0)
		ambience = clampf(float(cfg.get_value("audio", "ambience", ambience)), 0.0, 1.0)
		quality = clampi(int(cfg.get_value("picture", "quality", quality)), PictureQuality.AUTOMATIC, PictureQuality.HIGH)
		fitting_quality = clampi(int(cfg.get_value("picture", "fitting", fitting_quality)), PictureQuality.LOW, PictureQuality.HIGH)
		bright_day = bool(cfg.get_value("picture", "bright_day", bright_day))
		show_fps = bool(cfg.get_value("picture", "show_fps", show_fps))
		player_name = str(cfg.get_value("online", "name", ""))
		last_code = str(cfg.get_value("online", "code", ""))
		last_password = str(cfg.get_value("online", "password", ""))
		host_password = str(cfg.get_value("online", "host_password", ""))
		host_address = str(cfg.get_value("online", "host_address", ""))

func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("camera", "sensitivity", sensitivity)
	cfg.set_value("camera", "motion", motion)
	cfg.set_value("audio", "master", master)
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("audio", "ambience", ambience)
	cfg.set_value("picture", "quality", quality)
	cfg.set_value("picture", "fitting", fitting_quality)
	cfg.set_value("picture", "bright_day", bright_day)
	cfg.set_value("picture", "show_fps", show_fps)
	cfg.set_value("online", "name", player_name)
	cfg.set_value("online", "code", last_code)
	cfg.set_value("online", "password", last_password)
	cfg.set_value("online", "host_password", host_password)
	cfg.set_value("online", "host_address", host_address)
	return STORE.write(file_path, cfg.encode_to_text(), _valid)

func _valid(contents: String) -> bool:
	var cfg := ConfigFile.new()
	return cfg.parse(contents) == OK and (cfg.has_section("camera") or cfg.has_section("audio"))

func apply(camera: FollowCamera) -> void:
	camera.sensitivity = sensitivity
	camera.motion_effects = motion
	var scalars := [master, effects, ambience]
	for index in BUSES.size():
		var bus := AudioServer.get_bus_index(BUSES[index])
		if bus >= 0:
			AudioServer.set_bus_mute(bus, scalars[index] <= 0.0)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, scalars[index])))
