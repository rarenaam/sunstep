class_name DeveloperReadout
extends PanelContainer
## What a builder wants to know while running around: place, speed and frames.
## Only there in developer mode.

const EVERY := 0.1

var runner: SunskipRunner
var _hud: GameHUD
var _lines: Label
var _wait := 0.0

func setup(hud: GameHUD, player: SunskipRunner) -> void:
	_hud = hud
	runner = player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", GameTheme.card(GameTheme.GLASS, Color(GameTheme.SKY, 0.45), 9, 15, 9))
	set_anchors_preset(Control.PRESET_CENTER_LEFT)
	offset_left = 30
	offset_top = -30
	var stack := _hud.make_stack(3)
	add_child(stack)
	stack.add_child(_hud.make_text("DEVELOPER MODE", 12, GameTheme.SKY, true))
	_lines = _hud.make_text("", 15, GameTheme.IVORY)
	_lines.custom_minimum_size.x = 270.0
	stack.add_child(_lines)
	hide()

func _process(delta: float) -> void:
	visible = _hud.progress.developer_unlock and _hud.page.is_empty() and not _hud.developer.scenes.playing()
	_wait -= delta
	if not visible or _wait > 0.0:
		return
	_wait = EVERY
	var at := runner.global_position
	var pace := runner.velocity
	var island := IslandAtlas.island_at(at)
	var tools := _hud.developer
	var state := ["O   Tools", "L   Last scene"]
	if tools.frozen:
		state.append("K   Frozen")
	if not is_equal_approx(tools.speed, 1.0):
		state.append("Speed %d%%" % roundi(tools.speed * 100.0))
	if _hud.progress.rehearsing:
		state.append("Story to try out")
	_lines.text = "   ·   ".join(state) + "\nPosition    %.1f   %.1f   %.1f\nVelocity    %.1f   %.1f   %.1f\nSpeed    %.1f m/s   ·   %s\nIsland    %s\nFrames    %d per second" % [
		at.x, at.y, at.z, pace.x, pace.y, pace.z, pace.length(), "Flying" if runner.flying else str(RunnerMotor.Mode.keys()[runner.mode]).capitalize(),
		"%s (%s)" % [IslandAtlas.title(island), island] if not island.is_empty() else "None, open air", roundi(Engine.get_frames_per_second())]
