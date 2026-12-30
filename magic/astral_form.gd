class_name AstralForm
extends Node3D
## The first ability that changes the runner instead of throwing something. For
## a few seconds they are made of Astral Essence: they fly, the Hollow reach
## right through them, and their fire is stronger. It has a reserve of its own.
## All numbers are in resources/magic/astral_form.tres (see MagicForm).

signal began
signal ended
## Too little of the reserve is left to begin.
signal short_of_essence
## It is not possible right now, and this is why.
signal refused(reason: String)

const ID := "astral_form"
const RISE := preload("res://assets/audio/astral_rise.wav")
const HUM := preload("res://assets/audio/astral_hum.wav")
const FALL := preload("res://assets/audio/astral_fall.wav")
const DRY := preload("res://assets/audio/fire_dry.wav")
## It starts to waver this many seconds before the end.
const WARNING := 1.3

var active := false
## What is left of the reserve, from 0 to 1.
var essence := 1.0
## The reserve never runs out, for the Developer Tools.
var endless := false
## Says why the form has to wait, "" when it does not. A dot alone is a no
## without words.
var blocked := func() -> String: return ""

var _runner: SunskipRunner
var _mastery: MagicMastery
var _rest := 0.0
var _voice := AudioStreamPlayer3D.new()
var _hum := AudioStreamPlayer3D.new()

func setup(runner: SunskipRunner, mastery: MagicMastery) -> void:
	_runner = runner
	_mastery = mastery
	_mastery.restored.connect(func() -> void:
		leave()
		essence = 1.0)
	# A rift, a rescue or a jump to another place takes the body along.
	_runner.repositioned.connect(leave)
	for voice: AudioStreamPlayer3D in [_voice, _hum]:
		voice.bus = &"Effects"
		voice.unit_size = 8.0
		add_child(voice)
	_hum.stream = WorldAmbience.loop(HUM)
	_hum.volume_db = -60.0

func rules() -> MagicForm:
	return _mastery.rules.find(ID) as MagicForm

func able() -> bool:
	return _mastery != null and _mastery.has(ID)

func seconds_left() -> float:
	return essence * rules().seconds

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not able() or not event.is_action_pressed("astral_form") or event.is_echo():
		return
	if active:
		leave()
	else:
		take()
	get_viewport().set_input_as_handled()

## Lets go of the body. Returns false when that is not possible now.
func take() -> bool:
	if active or not able() or _runner.carried or _runner.flying:
		return false
	var reason: String = blocked.call()
	if not reason.is_empty():
		if reason != ".":
			refused.emit(reason)
		return false
	if essence < rules().least:
		_say(DRY, -5.0, 1.3)
		short_of_essence.emit()
		return false
	active = true
	var lift := _runner.velocity + Vector3.UP * 3.4
	_runner.transform_into(rules())
	_runner.velocity = lift
	_runner.mark.awaken()
	_runner.astral.turn(true)
	_say(RISE, -2.0)
	began.emit()
	return true

func leave() -> void:
	if not active:
		return
	active = false
	_rest = rules().refill_delay
	_runner.transform_into(null)
	_runner.astral.turn(false)
	_say(FALL, -4.0)
	ended.emit()

func _physics_process(delta: float) -> void:
	if _runner == null:
		return
	if endless:
		essence = 1.0
	if active:
		essence = maxf(0.0, essence - (0.0 if endless else delta / rules().seconds))
		_runner.astral.steady = clampf(seconds_left() / WARNING, 0.0, 1.0)
		if essence <= 0.0 or not able() or _runner.carried or not str(blocked.call()).is_empty():
			leave()
	elif essence < 1.0:
		_rest = maxf(0.0, _rest - delta)
		if _rest <= 0.0:
			essence = minf(1.0, essence + delta / rules().refill_seconds)

func _process(delta: float) -> void:
	if _runner == null:
		return
	var at := _runner.global_position + Vector3.UP
	_hum.global_position = at
	_hum.volume_db = move_toward(_hum.volume_db, -11.0 if active else -60.0, delta * (260.0 if active else 90.0))
	_hum.pitch_scale = 0.92 + 0.20 * _runner.traversal_fraction() if active else _hum.pitch_scale
	if (_hum.volume_db > -55.0) != _hum.playing:
		_hum.playing = _hum.volume_db > -55.0

func _say(sound: AudioStream, volume: float, pitch := 1.0) -> void:
	_voice.global_position = _runner.global_position + Vector3.UP
	_voice.stream = sound
	_voice.volume_db = volume
	_voice.pitch_scale = pitch
	_voice.play()
