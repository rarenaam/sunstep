extends SceneTree
## Playing together: handshake, runners, reconnecting, the tunnel and the menus.
## Everything runs on this computer, in real time, so leave out --fixed-fps.

const SCENE := preload("res://scenes/main.tscn")
const RUNNER := preload("res://scenes/runner.tscn")
const HERE := "127.0.0.1:47624"

var _game: SunskipGame
var _host: NetSession
var _guests: Array[NetSession] = []
## Wellspring as Sam sees it.
var _island: IslandDefense
var _notices: Array[String] = []
var _count := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_reports()
	_test_codes()
	_test_playback()
	_test_first_sight()
	await _test_menus()
	await _test_joining()
	await _test_running()
	await _test_defending()
	await _test_junk()
	await _test_reconnecting()
	await _test_refusals()
	await _test_full_house()
	await _test_goodbye()
	await _test_tunnel()

	print("SUNSKIP ONLINE QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	for guest in _guests:
		guest.leave()
		guest.queue_free()
	_game.queue_free()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _test_reports() -> void:
	var moment := RunnerState.new()
	moment.time = 123456
	moment.position = Vector3(-120.5, 12.25, 88.125)
	moment.velocity = Vector3(6.5, -3.0, 1.25)
	moment.yaw = 1.5
	moment.speed = 7.25
	moment.clip = RunnerAnimator.Clip.WALL_RUN
	moment.fraction = 0.5
	moment.wall_side = -1.0
	moment.landings = 300
	moment.impact = 9.5
	moment.relocations = 7
	moment.phase = 5
	moment.essence = 20.0 / 31.0
	var copy := RunnerState.decode(moment.encode())
	_check(copy != null and copy.time == 123456 and copy.position == moment.position and copy.velocity == moment.velocity
		and is_equal_approx(copy.yaw, 1.5) and copy.speed == 7.25 and copy.clip == moment.clip and absf(copy.fraction - 0.5) < 0.01
		and copy.wall_side == -1.0 and copy.landings == 300 % 256 and copy.impact == 9.5 and copy.relocations == 7
		and copy.phase == 5 and is_equal_approx(copy.essence, moment.essence),
		"a report survives the trip in %d bytes" % RunnerState.SIZE)
	_check(RunnerState.decode(PackedByteArray([1, 2, 3])) == null, "a report of the wrong length is refused")
	for change: Array in [[4, NAN], [4, INF], [8, 90000.0]]:
		var bytes := moment.encode()
		bytes.encode_float(change[0], change[1])
		_check(RunnerState.decode(bytes) == null, "a report from position %s is refused" % change[1])
	var bytes := moment.encode()
	bytes.encode_u8(26, 200)
	_check(RunnerState.decode(bytes) == null, "a report with an unknown move is refused")

func _test_codes() -> void:
	var codes := {
		"brave-green-river-stone": "wss://brave-green-river-stone.trycloudflare.com",
		"  Brave-Green-River-Stone\n": "wss://brave-green-river-stone.trycloudflare.com",
		"https://brave-green-river-stone.trycloudflare.com/": "wss://brave-green-river-stone.trycloudflare.com",
		"brave-green-river-stone.trycloudflare.com": "wss://brave-green-river-stone.trycloudflare.com",
		"play.example.org": "wss://play.example.org",
		"play.example.org:8443": "wss://play.example.org:8443",
		"192.168.1.20:47624": "ws://192.168.1.20:47624",
		"localhost:47624": "ws://localhost:47624",
		"": "", "hello": "", "come and play": "", "wss://": "", "what? no!": "",
	}
	for code: String in codes:
		_check(NetSession.address_of(code) == codes[code], "the code '%s' leads to '%s'" % [code.strip_edges(), codes[code]])
	_check(NetSession.clean_name("  Sam\t\n ") == "Sam" and NetSession.clean_name("") == "Runner"
		and NetSession.clean_name("x".repeat(60)).length() == NetSession.NAME_LENGTH, "names are trimmed and never empty")

## Plays a run with corners through a line with late and bunched-up reports.
func _test_playback() -> void:
	for line: Array in [["steady", 0.0, 0], ["uneven", 45.0, 0], ["stalling", 25.0, 40]]:
		seed(7)
		var remote := RemoteRunner.new()
		remote.set_process(false)
		root.add_child(remote)
		var waiting := []
		var clear_at := 0.0
		var worst := 0.0
		var fastest := 0.0
		var slowest := 99.0
		var before := Vector3.ZERO
		for frame in 60 * 14:
			var now := frame * 1000.0 / 60.0
			if frame % 3 == 0:
				var late := 40.0 + randf() * float(line[1])
				if line[2] > 0 and (frame / 3) % int(line[2]) == 0:
					late += 170.0
				# Reports never overtake each other on this kind of connection.
				clear_at = maxf(clear_at, now + late)
				waiting.append([clear_at, _pace(now)])
			while not waiting.is_empty() and waiting[0][0] <= now:
				var arrival: Array = waiting.pop_front()
				remote.receive(arrival[1], arrival[0])
			remote.advance(1.0 / 60.0, now)
			if frame > 60 * 6:
				var ideal := _pace(remote._play).position
				worst = maxf(worst, ideal.distance_to(remote.position))
				var pace := remote.position.distance_to(before) * 60.0
				fastest = maxf(fastest, pace)
				slowest = minf(slowest, pace)
			before = remote.position
		print("  %s line: %.0f ms behind, %.3f m off, %.2f to %.2f m/s for a runner at 7.00" % [line[0], remote.delay, worst, slowest, fastest])
		_check(worst < 0.08 and slowest > 5.6 and fastest < 8.4, "a friend on a %s line runs at an even pace" % line[0])
		remote.free()

## Somebody who walks in with a grown mark does not awaken all over again.
func _test_first_sight() -> void:
	var remote := RemoteRunner.new()
	remote.set_process(false)
	root.add_child(remote)
	for i in 30:
		var moment := _pace(i * 50.0)
		moment.phase = 3
		moment.essence = 1.0
		remote.receive(moment, i * 50.0 + 40.0)
		for frame in 3:
			remote.advance(1.0 / 60.0, i * 50.0 + 40.0 + frame * 16.7)
			remote.mark._process(1.0 / 60.0)
	_check(remote.mark.phase == 3 and is_equal_approx(remote.mark.essence, 1.0) and remote.mark.brightness() < 0.1, "a newcomer's mark is there at once, without a show")
	remote.free()

func _pace(time: float) -> RunnerState:
	var moment := RunnerState.new()
	var angle := time / 1000.0 * 7.0 / 9.0
	moment.time = roundi(time)
	moment.position = Vector3(cos(angle), 0, sin(angle)) * 9.0
	moment.velocity = Vector3(-sin(angle), 0, cos(angle)) * 7.0
	moment.speed = 7.0
	moment.clip = RunnerAnimator.Clip.RUN
	return moment

func _test_menus() -> void:
	_game = SCENE.instantiate() as SunskipGame
	_game.progress_path = ""
	_game.preferences.file_path = ""
	root.add_child(_game)
	current_scene = _game
	_host = _game.session
	_host.tunnel.program_override = "/bin/false" if OS.get_name() != "Windows" else ""
	_host.notice.connect(func(text: String, _good: bool) -> void: _notices.append(text))
	await _frames(5)
	_check(paused and _game.hud.page == "title" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "the game opens on the title screen")
	_check(_labels() == ["Adventure", "Waves   ·   The Center", "Join a friend", "Host a game", "Settings", "Quit game"], "the title screen offers both ways to play, join and host")
	_press("Settings")
	_press("Back")
	_check(_game.hud.page == "title", "Settings returns to the title screen")
	_press("Join a friend")
	(_edits()[0] as LineEdit).text = "hello"
	_press("Join")
	_check(_host.state == NetSession.State.OFFLINE and "does not look like a code" in _game.hud.online._status.text, "a wrong code is explained")
	_press("Back")
	_press("Host a game")
	_check(_labels() == ["Start hosting", "Back"] and _edits().size() == 2, "the host page asks for an optional password and address")
	_press("Back")
	# A new player would begin with the story, see update_14_test.
	_game.progress.chronicle.tell("home")
	_press("Adventure")
	await _frames(3)
	_check(not paused and _game.hud.page.is_empty() and _host.state == NetSession.State.OFFLINE, "Adventure starts right away")
	_game.pause()
	_press("Play together")
	_check(_game.hud.page == "together" and paused, "the pause menu also leads to playing together")
	_press("Back")
	_check(_game.hud.page == "pause", "and back again")
	_game.resume()

func _test_joining() -> void:
	_check(_host.host("Mila", "", HERE) == OK and _host.state == NetSession.State.HOSTING, "hosting starts without a tunnel on a fixed address")
	_check(_host.tunnel.code == HERE, "the lobby shows the fixed address")
	var sam := _guest()
	var let_in := [false]
	sam.entered.connect(func() -> void: let_in[0] = true)
	sam.join("Sam", HERE)
	_check(await _until(func() -> bool: return let_in[0] and sam.players.size() == 2 and _host.players.size() == 2, 5.0), "a friend gets in")
	_check(sam.host_name == "Mila" and _names(_host) == ["Mila", "Sam"] and _names(sam) == ["Mila", "Sam"], "both games list both players")
	_check(_notices.has("Sam joined"), "the host reads that Sam joined")
	_check(sam.own_slot() == 1 and _host.own_slot() == 0, "they get colors of their own")
	var hoodie := (sam._runner.visual.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var plain := (_game.player.visual.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	_check(hoodie != plain and _shades(hoodie) != _shades(plain) and _corners(hoodie) == _corners(plain), "Sam's hoodie is dyed, the model stays the same")
	_check(await _until(func() -> bool: return sam.latency >= 0, 4.0), "the connection time is measured")
	_game.pause()
	await _frames(4)
	_check(not paused and not _game.player.local_input.enabled and _game.hud.page == "pause", "pausing online keeps the world going and holds your runner")
	_press("Play together")
	_check(_game.hud.page == "lobby" and "2 of %d players" % NetSession.MAX_PLAYERS in _all_text(), "the lobby lists the players")
	_game.resume()
	_check(_game.player.local_input.enabled and not paused, "resuming gives the controls back")

func _test_running() -> void:
	var sam := _guests[0]
	var runner := sam._runner
	var start := _game.player.global_position + Vector3(2, 0, 0)
	runner.place_at(start, 0.0)
	await _seconds(0.7)
	var seen := _host._remotes.values()[0] as RemoteRunner
	_check(seen.visible and seen.position.distance_to(start) < 0.05 and seen.badge.text.begins_with("Sam"), "the host sees Sam standing there with a name")
	var strayed := 0.0
	var clips := {}
	var trail: Array[Vector3] = []
	for i in 90:
		await physics_frame
		runner.global_position += Vector3(0, 0, -6.0 / 60.0)
		runner.ground_speed = 6.0
		trail.append(runner.global_position)
		if i > 30:
			var nearest := 99.0
			for spot in trail:
				nearest = minf(nearest, spot.distance_to(seen.position))
			strayed = maxf(strayed, nearest)
			clips[seen.visual.active_clip] = true
	_check(strayed < 0.12 and clips.has(RunnerAnimator.Clip.RUN), "Sam's run is followed closely (%.2f m) with a running pose" % strayed)
	runner.ground_speed = 0.0
	runner.landed.emit(12.5)
	_check(await _until(func() -> bool: return seen.visual.active_clip == RunnerAnimator.Clip.LAND_HARD, 1.0), "a hard landing shows on the other side")
	var far := start + Vector3(60, 0, 0)
	runner.place_at(far, 1.0)
	var between := 0
	for i in 40:
		await process_frame
		if seen.position.distance_to(far) > 1.0 and seen.position.x > start.x + 1.0:
			between += 1
	await _seconds(0.3)
	_check(between == 0 and seen.position.distance_to(far) < 0.05, "travelling elsewhere is a jump, not a slide across the map")
	await _seconds(0.8)
	_check(seen.mark.phase == 1 and seen.mark.brightness() < 0.1, "Sam's mark is still asleep")
	runner.mark.grow(3, 0.6)
	_check(await _until(func() -> bool: return seen.mark.phase == 3 and absf(seen.mark.essence - 0.6) < 0.02 and seen.mark.brightness() > 1.0, 1.0),
		"everybody sees Sam's mark awaken")
	_check(await _until(func() -> bool: return seen.mark.brightness() < 0.1, 6.0), "the light fades on the other side too")
	runner.mode = RunnerMotor.Mode.DASH
	_check(await _until(func() -> bool: return seen.mark.brightness() > 0.5, 1.0), "Sam's dash lights up the mark on the other side")
	runner.mode = RunnerMotor.Mode.GROUND
	var mila := sam._remotes.values()[0] as RemoteRunner
	_check(mila.title == "Mila" and mila.position.distance_to(_game.player.global_position) < 0.3, "Sam sees the host as well")

## The host's game leads the attack on Wellspring, Sam fights from another game.
func _test_defending() -> void:
	var sam := _guests[0]
	var isle := Wellspring.new()
	root.add_child(isle)
	isle.build()
	_island = IslandDefense.new()
	root.add_child(_island)
	_island.setup(sam._runner, isle, 0)
	sam.share(_island)
	sam.changed.connect(func() -> void: _island.lead(sam.state != NetSession.State.PLAYING, 0))
	_island.lead(false, 0)
	var led := _game.defense
	var well := ExpansionLayout.ground(Wellspring.WELL)
	_check(await _until(func() -> bool: return not led.healed and led.foes.size() == 3, 2.0), "Sam's mark is awake, so the Hollow find the host's Wellspring")
	_check(await _until(func() -> bool: return _island.foes.size() == 3 and not _island.healed, 3.0), "Sam sees them sitting around the well")
	sam._runner.place_at(well + Vector3(4.4, 0.6, 1.0), 0.0)
	await _seconds(0.4)
	_island.wake()
	_check(await _until(func() -> bool: return led.stage == IslandDefense.Stage.WAKING and _island.stage == IslandDefense.Stage.WAKING, 1.0), "Sam wakes the well in both games")
	_check("Wellspring is under attack" in (_game.hud._telemetry._notice_text as Label).text, "the host hears about it on Willow Run")
	_check(await _until(func() -> bool: return _island.stage == IslandDefense.Stage.WAVE and _island.standing == led.standing and led.standing != 0, 6.0), "the first wave comes in both games")
	_check(led.crowd == 1 and led.crystals_left() == 1, "it is as strong as the number of runners on the island")
	led.mind.emerge(HollowCreature.Kind.GAZER, 0)
	led.mind.emerge(HollowCreature.Kind.LEECH, 0)
	await _seconds(0.5)
	var apart := 0.0
	for i in 40:
		await physics_frame
		for id: int in led.foes:
			apart = maxf(apart, _island.foes[id].place.distance_to(led.foes[id].place) if _island.foes.has(id) else 0.0)
	_check(_island.foes.size() >= 2 and apart < 1.3, "both games show them in the same places (%.2f m apart at most)" % apart)
	var prey: IslandDefense.Foe = _island.foes.values()[0]
	sam._runner.place_at(prey.place + Vector3.UP * 4.0, 0.0)
	await _seconds(0.3)
	_check(await _until(func() -> bool:
		if prey.doomed <= 0.0:
			sam._runner.place_at(prey.middle() + Vector3.UP * 0.4, 0.0)
		return not led.foes.has(prey.id) and not _island.foes.has(prey.id), 1.5), "Sam's hit counts in the host's game")
	led._clear_foes()
	led.mind.emerge(HollowCreature.Kind.LEECH, 0)
	_check(await _until(func() -> bool: return _island.foes.size() == 1, 1.0), "another Leech comes in both games")
	prey = _island.foes.values()[0]
	sam._runner.place_at(prey.place + Vector3(-9, 0.5, 0), 0.0)
	await _seconds(0.3)
	var paid: Array[String] = []
	_island.scorched.connect(func(_event: String, reason: String) -> void: paid.append(reason))
	_island.scorch({"foe": prey, "at": prey.middle()}, 20.0)
	_check(await _until(func() -> bool: return not led.foes.has(prey.id), 1.0) and paid == ["leech"], "Sam's Fireball counts there as well, and pays Sam")
	var spells := MagicCaster.new()
	sam.share_magic(spells)
	var flying := _game.magic._flying.size()
	spells.thrown.emit(0, _game.player.global_position + Vector3(3, 1.4, 0), Vector3.RIGHT, 3)
	_check(await _until(func() -> bool: return _game.magic._flying.size() == flying + 1 and _game.magic._flying[-1].borrowed, 1.0), "the host sees it fly")
	_check(_game.magic._flying[-1].astral and _game.magic._flying[-1].area > 0.0, "and sees that it burns blue and wide")
	spells.free()
	var far: RemoteRunner = _host._remotes[sam._api.get_unique_id()]
	sam._runner.transform_into(MagicForm.new())
	_check(await _until(func() -> bool: return far.astral.on, 1.5), "the host sees Sam in the Astral Form")
	sam._runner.transform_into(null)
	_check(await _until(func() -> bool: return not far.astral.on, 1.5), "and sees them come back")
	# A wide blast is a handful of hits at once.
	led._clear_foes()
	for i in 6:
		led.add(HollowCreature.Kind.LEECH, prey.place + Vector3(i * 0.5, 0, 0)).rest = 99.0
	_check(await _until(func() -> bool: return _island.foes.size() == 6, 1.5), "six Leeches come close together")
	for foe: IslandDefense.Foe in _island.foes.values():
		_island.scorch({"foe": foe, "at": foe.middle()}, 20.0)
	_check(await _until(func() -> bool: return led.foes.is_empty(), 1.0), "one blast of Sam's takes all of them in the host's game")
	sam._caster = null
	sam._runner.place_at(Wellspring.perch(0) + Vector3.UP * 0.1, 0.0)
	_check(await _until(func() -> bool: return led.standing == 0 and _island.standing == 0, 1.5), "and so does the crystal Sam breaks")
	led._clear_foes()
	led._change_stage(IslandDefense.Stage.SAVED)
	_check(await _until(func() -> bool: return _island.stage == IslandDefense.Stage.SAVED and _island.healed == led.healed, 1.0), "both games end the attack together")
	led.remember(1)
	await _seconds(0.3)
	_check(_island.healed and _island.level == 2, "the island stays as it is in the host's game")

func _test_junk() -> void:
	var sam := _guests[0]
	for bytes: PackedByteArray in [PackedByteArray([0]), PackedByteArray([0, 1, 2, 3]), PackedByteArray([99, 1]), PackedByteArray([2, 0, 0, 0, 0]), PackedByteArray([3]),
			PackedByteArray([6, 1, 2, 3]), PackedByteArray([7]), PackedByteArray([7, 1, 255, 255]), PackedByteArray([7, 2, 200])]:
		sam._api.send_bytes(bytes, 1)
	var flood := RunnerState.new()
	for i in 400:
		flood.time = 900000 + i
		sam._api.send_bytes(PackedByteArray([0]) + flood.encode(), 1)
	await _seconds(0.4)
	_check(_host.state == NetSession.State.HOSTING and _names(_host) == ["Mila", "Sam"], "nonsense from a guest does not disturb the host")
	_check(_host._pending.get(sam._api.get_unique_id(), []).size() <= 6, "a flood of reports is cut off")

func _test_reconnecting() -> void:
	var sam := _guests[0]
	var said: Array[String] = []
	sam.notice.connect(func(text: String, _good: bool) -> void: said.append(text))
	_notices.clear()
	# Cuts the line itself, without a goodbye from either side.
	var line := (sam._api.multiplayer_peer as WebSocketMultiplayerPeer)
	line.close()
	_check(await _until(func() -> bool: return sam.state == NetSession.State.RECONNECTING, 3.0), "a lost connection is noticed")
	_check(await _until(func() -> bool: return sam.state == NetSession.State.PLAYING and sam.players.size() == 2, 6.0), "the guest finds the way back alone")
	_check(await _until(func() -> bool: return sam.own_slot() == 1, 1.0) and said.has("Connected again"), "with the same color")
	# The host still thinks the old line works: the newcomer replaces it.
	var old := sam._api.get_unique_id()
	sam._api.multiplayer_peer = null
	sam._dial()
	sam.state = NetSession.State.RECONNECTING
	sam._wait = 0.0
	_check(await _until(func() -> bool: return sam.state == NetSession.State.PLAYING and sam.players.size() == 2, 8.0), "dialing in twice works")
	await _seconds(0.3)
	_check(_host.players.size() == 2 and not _host.players.has(old) and _names(_host) == ["Mila", "Sam"], "and leaves no ghost behind")

func _test_refusals() -> void:
	var late := _guest()
	var reasons: Array[String] = []
	late.refused.connect(func(reason: String) -> void: reasons.append(reason))
	late.version = "0.0.1"
	late.join("Late", HERE)
	_check(await _until(func() -> bool: return not reasons.is_empty(), 5.0) and "Both need the same version" in reasons[-1], "another version is told to update")
	late.version = _host.version
	_host._password = "bridge"
	for attempt: Array in [["", "password"], ["wrong", "password"]]:
		reasons.clear()
		await _frames(3)
		late.join("Late", HERE, attempt[0])
		_check(await _until(func() -> bool: return not reasons.is_empty(), 5.0) and reasons[-1] == attempt[1], "the password '%s' is refused" % attempt[0])
	await _frames(3)
	late.join("Late", HERE, "bridge")
	_check(await _until(func() -> bool: return late.state == NetSession.State.PLAYING, 5.0), "the right password opens the door")
	late.leave()
	_check(await _until(func() -> bool: return _host.players.size() == 2, 5.0), "leaving frees the place")
	_host._password = ""
	reasons.clear()
	late.join("Late", "127.0.0.1:47999")
	_check(await _until(func() -> bool: return not reasons.is_empty(), 15.0) and "No game found" in reasons[-1], "a closed game is explained")

func _test_full_house() -> void:
	while _guests.size() < NetSession.MAX_PLAYERS - 1:
		_guest()
	for i in range(1, _guests.size()):
		_guests[i].join("Sam", HERE)
	_check(await _until(func() -> bool: return _host.players.size() == NetSession.MAX_PLAYERS, 15.0), "%d players fit in one game" % NetSession.MAX_PLAYERS)
	var slots := {}
	var titles := {}
	for entry: Dictionary in _host.players.values():
		slots[entry.slot] = true
		titles[entry.name] = true
	_check(slots.size() == NetSession.MAX_PLAYERS and titles.size() == NetSession.MAX_PLAYERS, "everyone has a color and a name of their own")
	await _seconds(1.0)
	_check(_guests.all(func(guest: NetSession) -> bool: return guest._remotes.size() == NetSession.MAX_PLAYERS - 1), "everyone sees everyone")
	var extra := _guest()
	var reasons: Array[String] = []
	extra.refused.connect(func(reason: String) -> void: reasons.append(reason))
	extra.join("Extra", HERE)
	_check(await _until(func() -> bool: return not reasons.is_empty(), 5.0) and "full" in reasons[-1], "one more is told that the game is full")

func _test_goodbye() -> void:
	var sam := _guests[0]
	var said: Array[String] = []
	sam.notice.connect(func(text: String, _good: bool) -> void: said.append(text))
	_host.leave()
	_check(await _until(func() -> bool: return _guests.all(func(guest: NetSession) -> bool: return guest.state == NetSession.State.OFFLINE), 5.0), "everyone hears that the host stopped")
	await _frames(3)
	_check(not said.is_empty() and "Mila stopped the game" in said[-1] and sam._remotes.is_empty(), "and plays on alone")
	_check(_island.leading and not _island.healed and _island.level == 1, "with Wellspring as it was in Sam's own story")
	await _frames(3)
	_check(_host._remotes.is_empty() and _host.state == NetSession.State.OFFLINE and not paused, "the host can go on alone too")

## A small script plays the part of cloudflared. No internet is involved.
func _test_tunnel() -> void:
	if OS.get_name() == "Windows":
		return
	var folder := ProjectSettings.globalize_path("user://online")
	DirAccess.make_dir_recursive_absolute(folder)
	var script := folder.path_join("stand_in.sh")
	var file := FileAccess.open(script, FileAccess.WRITE)
	file.store_string("""#!/bin/sh
for last; do :; done
echo '{"level":"info","message":"Requesting new quick Tunnel on trycloudflare.com..."}' >> "$last"
sleep 0.3
echo '{"level":"info","message":"|  https://brave-green-river-stone.trycloudflare.com  |"}' >> "$last"
sleep 0.3
echo '{"level":"info","connIndex":0,"message":"Registered tunnel connection"}' >> "$last"
exec sleep 60
""")
	file.close()
	OS.execute("chmod", ["+x", script])
	var tunnel := _host.tunnel
	tunnel.program_override = script
	tunnel.probe_override = "ws://" + HERE
	tunnel.settle_seconds = 0.5
	_host.host("Mila")
	_check(tunnel.state == HostTunnel.State.OPENING, "hosting without an address opens a tunnel")
	_check(await _until(func() -> bool: return tunnel.state == HostTunnel.State.OPEN, 8.0) and tunnel.code == "brave-green-river-stone", "the code comes out of the tunnel's log")
	_check(tunnel.proven and _host.players.size() == 1, "the game reaches itself through the address, without counting as a player")
	_game.pause()
	_press("Play together")
	_check(_labels().has("Copy the code") and "brave-green-river-stone" in _all_text(), "the lobby shows the code to copy")
	var pid := tunnel._pid
	_press("Stop hosting")
	await _seconds(0.3)
	_check(tunnel.state == HostTunnel.State.CLOSED and OS.execute("kill", ["-0", str(pid)]) != 0, "stopping also closes the tunnel")
	tunnel.program_override = "/bin/false"
	_host.host("Mila")
	_check(await _until(func() -> bool: return tunnel.state == HostTunnel.State.FAILED, 5.0) and "closed" in tunnel.problem, "a tunnel that stops is reported")
	_game.hud.online.show_lobby()
	_check(_labels().has("Try again"), "and can be tried again")
	_host.leave()
	_game.resume()
	DirAccess.remove_absolute(script)

func _guest() -> NetSession:
	var runner := RUNNER.instantiate() as SunskipRunner
	runner.automatic_simulation = false
	runner.position = Vector3(0, 40, 400 + _guests.size() * 5)
	root.add_child(runner)
	var guest := NetSession.new()
	guest.name = "Guest%d" % _guests.size()
	root.add_child(guest)
	guest.setup(runner)
	_guests.append(guest)
	return guest

func _names(session: NetSession) -> Array:
	var names := session.players.values().map(func(entry: Dictionary) -> String: return entry.name)
	names.sort()
	return names

func _shades(mesh: Mesh) -> int:
	return hash(mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR])

func _corners(mesh: Mesh) -> int:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()

func _buttons() -> Array:
	return _game.hud._body.get_children().filter(func(node: Node) -> bool: return node is Button)

func _labels() -> Array:
	return _buttons().map(func(button: Button) -> String: return button.text)

func _edits() -> Array:
	return _game.hud._body.find_children("*", "LineEdit", true, false)

func _all_text() -> String:
	return "\n".join(_game.hud._body.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))

func _press(title: String) -> void:
	for button: Button in _buttons():
		if button.text == title:
			button.pressed.emit()
			return
	_check(false, "there is a button '%s'" % title)

func _until(test: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await process_frame
	return test.call()

func _seconds(time: float) -> void:
	await create_timer(time, true, false, true).timeout

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _check(passed: bool, label: String) -> void:
	_count += 1
	if passed:
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
