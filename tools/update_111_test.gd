extends SceneTree
## 1.11: darker nights, stars, and a time of day to choose.

const SETTINGS := "user://update_111.cfg"

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: SunskipGame = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.progress_path = ""
	game.show_title = false
	game.preferences.file_path = ""
	root.add_child(game)
	await _wait(8)
	var mood := game.valley.mood
	var sun := game.valley.get_node("Sun") as DirectionalLight3D

	# --- The hours ---
	var light := {}
	for title: String in SkyMood.MOMENTS:
		mood.choose(false, SkyMood.MOMENTS[title])
		light[title] = (sun.light_energy + mood.here.shade_strength) * mood.here.exposure
		_check(absf(mood.hour - SkyMood.MOMENTS[title]) < 0.01, "%s is at %s" % [title, SkyMood.clock_words(SkyMood.MOMENTS[title])])
		_check(sun.light_energy > 0.3, "and has light from the sun or the moon")
		_check(mood.here.stars == (1.0 if title == "Night" else mood.here.stars) and (title == "Night" or mood.here.stars < 0.1), "stars only shine at night")
	_check(light["Night"] < light["Evening"] * 0.65 and light["Night"] > 0.5, "the night is dark, but not black (%.2f, evening %.2f)" % [light["Night"], light["Evening"]])
	mood.choose(false, 23.0)
	await _wait(120)
	_check(absf(mood.hour - 23.0) < 0.001, "a chosen hour stays")
	_check(not game.valley.life.is_dark() and mood.night_share() > 0.9, "nobody sleeps through a night that never ends")
	mood.choose(true)
	await _wait(120)
	_check(mood.hour > 23.0 and mood.hour < 23.5, "the day goes on from there")
	_check(game.valley.life.is_dark(), "and now they go to bed")

	# --- The settings ---
	game.hud.show_settings()
	await _wait(3)
	var box := game.hud.screen.find_child("Daylight", true, false) as Control
	_check(box != null, "the settings have a time of day")
	var slider := box.find_children("*", "HSlider", true, false)[0] as HSlider
	_check(_on(box) == ["DayAndNight"], "day and night is on at first %s" % str(_on(box)))
	for title: String in SkyMood.MOMENTS:
		_press(box, title)
		_check(_on(box) == [title] and not mood.moves and absf(mood.hour - SkyMood.MOMENTS[title]) < 0.01, "%s can be chosen" % title)
	slider.value = 27.25
	_check(absf(mood.hour - 3.25) < 0.01 and _on(box).is_empty(), "the slider runs on past midnight (%.2f)" % mood.hour)
	slider.value = 12.5
	_check(_on(box) == ["Day"], "and lights the button of its hour")
	_press(box, "Day")
	_check(_on(box) == ["Day"] and not mood.moves, "a second press changes nothing")
	_press(box, "DayAndNight")
	_check(_on(box) == ["DayAndNight"] and mood.moves, "the day can move on again")
	var page := box.get_global_rect()
	_check(page.end.y < root.get_visible_rect().size.y and page.end.x < root.get_visible_rect().size.x, "it fits on the screen")
	game.resume()

	# --- Old files ---
	for old: Array in [["light", 0, true, 12.5], ["light", 1, false, 18.5], ["light", 2, false, 12.5], ["bright_day", true, false, 12.5]]:
		var file := ConfigFile.new()
		file.set_value("camera", "sensitivity", 1.0)
		file.set_value("picture", old[0], old[1])
		file.save(SETTINGS)
		var loaded := SunskipPreferences.new()
		loaded.file_path = SETTINGS
		loaded.load_settings()
		_check(loaded.day_moves == old[2] and loaded.hour == old[3], "an old choice stays: %s %s" % [old[0], old[1]])
	for ending: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SETTINGS + ending):
			DirAccess.remove_absolute(SETTINGS + ending)
	print("UPDATE 1.11 QA: %d passed, %d failed (%d checks)" % [_checks - _failures, _failures, _checks])
	quit(mini(_failures, 1))

func _on(box: Control) -> Array:
	return box.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.button_pressed).map(func(button: Button) -> String: return str(button.name))

func _press(box: Control, title: String) -> void:
	var button := box.find_child(title, true, false) as Button
	button.button_pressed = not button.button_pressed
	button.pressed.emit()

func _wait(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _check(passed: bool, title: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", title])
