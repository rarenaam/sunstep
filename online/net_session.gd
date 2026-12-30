class_name NetSession
extends Node
## Playing together. The host's game is the server. Everyone moves their own
## runner, and the server passes the reports on to everybody else.

## The state or the list of players changed.
signal changed
signal notice(text: String, good: bool)
## This game was let in by a host.
signal entered
signal refused(reason: String)

enum State { OFFLINE, HOSTING, JOINING, PLAYING, RECONNECTING }
enum Kind { REPORT, WORLD, ROSTER, CLOSING, PING, PONG, ATTACK, ASK, SPELL, MISSION, MISSION_ASK, CENTER, CENTER_ASK, SWING }

const PORT := 47624
## Raise this for bigger groups. Player colors repeat after ten.
const MAX_PLAYERS := 10
## Reports per second. Must divide the physics rate.
const RATE := 20
const HARD_LANDING := 11.6
## Bytes in a message about somebody's magic.
## The longest thing a guest asks about a mission.
const MISSION_ASK := 9
const SPELL := 24
const SWING := 17
const CENTER_ASK := 8
const GREETING := "sunskip"
const NAME_LENGTH := 16
const SILENCE := 9.0
const JOIN_LIMIT := 18.0
const RETRIES := [0.5, 1.5, 3.0, 4.0, 5.0, 6.0, 8.0, 8.0, 10.0, 10.0, 12.0, 12.0]
## A reader this far behind skips reports until it has caught up.
const CONGESTED := 12000

var state := State.OFFLINE
## Everyone in the game by network id: {"name": String, "slot": int}.
var players := {}
var latency := -1
var host_name := ""
var tunnel := HostTunnel.new()
## Games with the same one of these can play together, also when the rest of
## them differs. Raise it to the new version as soon as anything that friends
## send each other, or the lands they share, changes.
const COMMON_VERSION := "1.6.0"
var version := COMMON_VERSION

var _api := SceneMultiplayer.new()
var _runner: SunskipRunner
var _defense: IslandDefense
var _missions: MissionRun
var _war: CenterWar
var _blade: BladeFighter
var _caster: MagicCaster
## The runner is in a place of their own, where nobody else shows up.
var alone := false
var _remotes := {}
## Where everybody else was last seen.
var _places := {}
var _name := ""
var _address := ""
var _password := ""
var _token := 0
## Half-open connections: what they have to prove, and their name once they did.
var _guests := {}
var _tokens := {}
var _pending := {}
var _allowance := {}
var _heard := {}
var _last_position := Vector3.ZERO
var _landings := 0
var _impact := 0.0
var _relocations := 0
var _ticks := 0
var _rounds := 0
var _attempt := 0
var _wait := 0.0
var _clock := 0.0
var _next_ping := 0.0
var _farewell: MultiplayerPeer
var _farewell_left := 0.0

func _ready() -> void:
	_api.server_relay = false
	_api.auth_timeout = 10.0
	_api.auth_callback = _on_letter
	_api.peer_authenticating.connect(_greet)
	_api.peer_connected.connect(_on_connected)
	_api.peer_disconnected.connect(_on_disconnected)
	_api.peer_packet.connect(_on_packet)
	_api.peer_authentication_failed.connect(_on_disconnected)
	_api.connection_failed.connect(_on_lost)
	_api.server_disconnected.connect(_on_lost)
	get_tree().set_multiplayer(_api, get_path())
	add_child(tunnel)
	tunnel.changed.connect(changed.emit)

func _exit_tree() -> void:
	leave()
	if is_instance_valid(_defense):
		_defense.others = func() -> Array: return []
	if is_instance_valid(_missions):
		_missions.others = func() -> Array: return []
		_missions.crew = func() -> Array: return []
	if is_instance_valid(_war):
		_war.others = func() -> Array: return []
		_war.friends_down = func() -> int: return 0
	for i in 6 if _farewell != null else 0:
		_farewell.poll()
		OS.delay_msec(20)
	_finish_farewell()

func setup(runner: SunskipRunner) -> void:
	_runner = runner
	_runner.landed.connect(func(impact: float) -> void:
		_landings += 1
		_impact = impact)
	_runner.repositioned.connect(func() -> void: _relocations += 1)

## Lets everybody fight for the same island. The host's game leads.
func share(defense: IslandDefense) -> void:
	_defense = defense
	_defense.others = func() -> Array: return _places.values()
	_defense.asked.connect(func(request: PackedByteArray) -> void:
		if state == State.PLAYING:
			_send(1, Kind.ASK, request))

## Everybody in the same mission. The host's game leads here too.
func share_missions(missions: MissionRun) -> void:
	_missions = missions
	_missions.others = func() -> Array: return _places.values()
	_missions.crew = func() -> Array: return _remotes.values().map(func(remote: RemoteRunner) -> int: return remote.mark.phase)
	_missions.asked.connect(func(request: PackedByteArray) -> void:
		if state == State.PLAYING:
			_send(1, Kind.MISSION_ASK, request))

## Everybody in the same war, and everybody sees how the others swing.
func share_center(war: CenterWar, blade: BladeFighter) -> void:
	_war = war
	_blade = blade
	# Whoever is down is no target, but still part of the group.
	_war.others = func() -> Array: return _places.values()
	_war.friends_down = func() -> int:
		return _remotes.values().filter(func(remote: RemoteRunner) -> bool: return remote.is_down()).size()
	_war.asked.connect(func(request: PackedByteArray) -> void:
		if state == State.PLAYING:
			_send(1, Kind.CENTER_ASK, request))
	blade.swung.connect(func(move: int, pace: float, from: float, stop: float) -> void:
		if not is_online():
			return
		var body := PackedByteArray()
		body.resize(SWING)
		body.encode_u32(0, _api.get_unique_id())
		body.encode_u8(4, move)
		body.encode_float(5, pace)
		body.encode_float(9, from)
		body.encode_float(13, minf(stop, 99.0))
		if state == State.PLAYING:
			_send(1, Kind.SWING, body)
		elif state == State.HOSTING:
			_pass_on(Kind.SWING, 1, body))

func _pass_on(kind: Kind, sender: int, body: PackedByteArray) -> void:
	for id: int in players:
		var line := _line(id) if id != 1 and id != sender else null
		if line != null and line.get_current_outbound_buffered_amount() < CONGESTED:
			_send(id, kind, body)

func _show_swing(id: int, body: PackedByteArray) -> void:
	var remote: RemoteRunner = _remotes.get(id)
	var pace := body.decode_float(5)
	var from := body.decode_float(9)
	var stop := body.decode_float(13)
	if remote != null and is_finite(pace) and is_finite(from) and is_finite(stop):
		remote.swing(body.decode_u8(4), clampf(pace, 0.3, 5.0), clampf(from, 0.0, 3.0), stop)

## Lets everybody see each other's magic. What it hits is up to whoever threw it.
func share_magic(caster: MagicCaster) -> void:
	_caster = caster
	caster.thrown.connect(func(number: int, from: Vector3, way: Vector3, traits: int) -> void:
		if not is_online():
			return
		var body := PackedByteArray()
		body.resize(SPELL)
		body.encode_u32(0, _api.get_unique_id())
		body.encode_u8(4, number)
		for axis in 3:
			body.encode_float(5 + axis * 4, from[axis])
			body.encode_half(17 + axis * 2, way[axis])
		body.encode_u8(23, traits)
		if state == State.PLAYING:
			_send(1, Kind.SPELL, body)
		elif state == State.HOSTING:
			_pass_spell(1, body))

func _pass_spell(sender: int, body: PackedByteArray) -> void:
	for id: int in players:
		var line := _line(id) if id != 1 and id != sender else null
		if line != null and line.get_current_outbound_buffered_amount() < CONGESTED:
			_send(id, Kind.SPELL, body)

func _show_spell(id: int, body: PackedByteArray) -> void:
	if body.size() != SPELL or _caster == null or not _remotes.has(id):
		return
	var from := Vector3(body.decode_float(5), body.decode_float(9), body.decode_float(13))
	var way := Vector3(body.decode_half(17), body.decode_half(19), body.decode_half(21))
	if not from.is_finite() or not way.is_finite() or way.length() < 0.1:
		return
	_remotes[id].cast(way)
	_caster.show_other(body[4], from, way, body[23])

## Whether one of the others already carries a mark that is awake.
func somebody_awakened() -> bool:
	return _remotes.values().any(func(remote: RemoteRunner) -> bool: return remote.mark.phase >= 2)

func is_online() -> bool:
	return state in [State.HOSTING, State.PLAYING, State.RECONNECTING]

## Opens this game for friends. Without a fixed address a new tunnel makes one.
func host(player_name: String, password := "", fixed_address := "") -> Error:
	leave()
	_finish_farewell()
	var peer := WebSocketMultiplayerPeer.new()
	# Only programs on this computer can reach the port. Friends come in
	# through the tunnel, so no router or firewall has to be opened.
	var error := peer.create_server(PORT, "127.0.0.1")
	if error != OK:
		return error
	_name = clean_name(player_name)
	_password = password
	_api.multiplayer_peer = peer
	host_name = _name
	players = {1: {"name": _name, "slot": 0}}
	state = State.HOSTING
	if fixed_address.is_empty():
		tunnel.open(PORT)
	else:
		tunnel.use_fixed(fixed_address)
	changed.emit()
	return OK

func join(player_name: String, code: String, password := "") -> bool:
	leave()
	_finish_farewell()
	_address = address_of(code)
	if _address.is_empty():
		return false
	_name = clean_name(player_name)
	_password = password
	_token = randi()
	_attempt = 0
	state = State.JOINING
	_dial()
	changed.emit()
	return true

func leave() -> void:
	if state == State.OFFLINE:
		_hang_up()
		return
	if state == State.HOSTING and players.size() > 1:
		for id: int in players:
			if id != 1:
				_send(id, Kind.CLOSING, PackedByteArray())
		_farewell = _api.multiplayer_peer
		_farewell_left = 0.8
	_go_offline()

## Hangs up for good once the goodbye had a moment to get out.
func _finish_farewell() -> void:
	if _farewell != null:
		_farewell.close()
		_farewell = null
		tunnel.close()

## The connection reports trouble while it is still at work. It can only be
## taken down afterwards, unless a new attempt has already replaced it.
func _clean_up() -> void:
	if state == State.OFFLINE:
		_go_offline()

func _go_offline() -> void:
	state = State.OFFLINE
	_hang_up()
	if _farewell == null:
		tunnel.close()
	players = {}
	host_name = ""
	latency = -1
	_password = ""
	_clear_remotes()
	if is_instance_valid(_runner) and _runner.is_node_ready():
		RunnerColors.dress(_runner.visual, 0)
	changed.emit()

func _hang_up() -> void:
	var peer := _api.multiplayer_peer
	_api.multiplayer_peer = null
	if peer != null and peer != _farewell:
		peer.close()
	_guests.clear()
	_tokens.clear()
	_pending.clear()
	_allowance.clear()
	_heard.clear()

# --- Connecting ---

func _dial() -> void:
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = 10.0
	peer.inbound_buffer_size = 1 << 18
	_clock = 0.0
	if peer.create_client(_address) != OK:
		_on_lost.call_deferred()
		return
	_api.multiplayer_peer = peer

## Turns what a friend pasted into an address, or into "" when it makes no sense.
static func address_of(code: String) -> String:
	var text := code.strip_edges().trim_suffix("/")
	for prefix: String in ["https://", "http://"]:
		if text.to_lower().begins_with(prefix):
			text = ("wss://" if prefix == "https://" else "ws://") + text.substr(prefix.length())
	var bare := text.to_lower()
	if bare.begins_with("ws://") or bare.begins_with("wss://"):
		return "" if " " in text or text.get_slice("//", 1).is_empty() else text
	var words := RegEx.create_from_string("^[a-z0-9]+(-[a-z0-9]+)+$")
	if words.search(bare) != null:
		return "wss://%s.trycloudflare.com" % bare
	var domain := RegEx.create_from_string("^[a-z0-9.-]+(:[0-9]+)?(/[^ ]*)?$")
	if domain.search(bare) == null or not ("." in bare or bare.begins_with("localhost")):
		return ""
	var nearby := bare.begins_with("localhost") or bare.get_slice(":", 0).is_valid_ip_address()
	return ("ws://" if nearby else "wss://") + text

static func clean_name(value: String) -> String:
	var kept := ""
	for letter in value.strip_edges():
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			kept += letter
	kept = kept.left(NAME_LENGTH).strip_edges()
	return "Runner" if kept.is_empty() else kept

## The host speaks first: which game this is and whether it wants a password.
## Keep this first message the same in every version, so that an old game can
## still tell its player to update.
func _greet(id: int) -> void:
	if state != State.HOSTING:
		return
	_tune(id)
	var nonce := Crypto.new().generate_random_bytes(16).hex_encode()
	_guests[id] = {"nonce": nonce, "name": "", "known": null}
	_api.send_auth(id, var_to_bytes([GREETING, version, nonce, not _password.is_empty()]))

func _on_letter(id: int, data: PackedByteArray) -> void:
	var letter: Variant = bytes_to_var(data) if data.size() < 1024 else null
	if not letter is Array:
		return
	if state == State.HOSTING:
		_judge(id, letter)
	elif id == 1:
		_answer(letter)

func _answer(letter: Array) -> void:
	if letter.size() == 4 and letter[0] is String and letter[0] == GREETING:
		if str(letter[1]) != version:
			_give_up("Your game is version %s and your friend plays %s. Both need the same version." % [ProjectSettings.get_setting("application/config/version"), str(letter[1]).left(12)])
		elif letter[3] and _password.is_empty():
			_give_up("password")
		else:
			_tune(1)
			_api.send_auth(1, var_to_bytes([_name, _token, (str(letter[2]) + _password).sha256_text()]))
	elif letter.size() == 1 and letter[0] is String:
		match letter[0]:
			"welcome":
				_api.complete_auth(1)
			"full":
				_give_up("This game is full.")
			"password":
				_give_up("password")

func _judge(id: int, letter: Array) -> void:
	if letter.size() != 3 or not letter[0] is String or not letter[1] is int or not letter[2] is String \
			or not _guests.has(id) or _guests[id].nonce.is_empty():
		return
	var nonce: String = _guests[id].nonce
	_guests[id].nonce = ""
	var returning := _tokens.find_key(letter[1]) != null
	var verdict := "welcome"
	if letter[2] != (nonce + _password).sha256_text():
		verdict = "password"
	elif _tokens.size() + 1 >= MAX_PLAYERS and not returning:
		verdict = "full"
	_api.send_auth(id, var_to_bytes([verdict]))
	if verdict != "welcome":
		return
	_guests[id].name = clean_name(letter[0])
	if returning:
		# The same player dialed in again before the old line was given up.
		var ghost: int = _tokens.find_key(letter[1])
		_guests[id].known = players.get(ghost)
		_forget(ghost)
		_api.disconnect_peer(ghost)
	_tokens[id] = letter[1]
	_api.complete_auth(id)

func _tune(id: int) -> void:
	var peer := _api.multiplayer_peer as WebSocketMultiplayerPeer
	if peer != null and peer.get_peer(id) != null:
		peer.get_peer(id).set_no_delay(true)

func _on_connected(id: int) -> void:
	_heard[id] = _clock
	if state == State.HOSTING:
		var known: Variant = _guests[id].known
		if known == null:
			players[id] = {"name": _free_name(_guests[id].name), "slot": _free_slot()}
		else:
			players[id] = known
		_guests.erase(id)
		_allowance[id] = RATE * 2.0
		_announce_roster()
		if known == null:
			notice.emit("%s joined" % players[id].name, true)
	elif id == 1:
		var again := state == State.RECONNECTING
		state = State.PLAYING
		_attempt = 0
		_next_ping = 0.0
		if again:
			notice.emit("Connected again", true)
		else:
			entered.emit()
		changed.emit()

func _on_disconnected(id: int) -> void:
	var known: Variant = players.get(id, _guests.get(id, {}).get("known"))
	_guests.erase(id)
	if state != State.HOSTING:
		return
	_forget(id)
	if known != null:
		notice.emit("%s left" % known.name, false)
		_announce_roster()

func _forget(id: int) -> void:
	for table: Dictionary in [players, _tokens, _pending, _allowance, _heard]:
		table.erase(id)

func _free_slot() -> int:
	var taken := players.values().map(func(entry: Dictionary) -> int: return entry.slot)
	for slot in MAX_PLAYERS:
		if not taken.has(slot):
			return slot
	return players.size()

func _free_name(wanted: String) -> String:
	var taken := players.values().map(func(entry: Dictionary) -> String: return entry.name)
	var title := wanted
	var number := 2
	while taken.has(title):
		title = "%s %d" % [wanted.left(NAME_LENGTH - 2), number]
		number += 1
	return title

func _on_lost() -> void:
	match state:
		State.JOINING:
			_give_up("No game found with this code. Check it, and ask your friend if the game is still open.")
		State.PLAYING:
			state = State.RECONNECTING
			_attempt = 0
			latency = -1
			_clear_remotes()
			_hang_up.call_deferred()
			_wait = RETRIES[0]
			notice.emit("Connection lost, trying again", false)
			changed.emit()
		State.RECONNECTING:
			if _wait > 0.0:
				return
			_attempt += 1
			if _attempt < RETRIES.size():
				_hang_up.call_deferred()
				_wait = RETRIES[_attempt]
			else:
				_end("Your friend is out of reach. You play alone now")

func _give_up(reason: String) -> void:
	if state == State.RECONNECTING:
		_end("The host changed the game. You play alone now")
		return
	state = State.OFFLINE
	_clean_up.call_deferred()
	refused.emit(reason)

func _end(reason: String) -> void:
	state = State.OFFLINE
	_clean_up.call_deferred()
	notice.emit(reason, false)

# --- Playing ---

func _process(delta: float) -> void:
	_clock += delta
	if _farewell != null:
		_farewell.poll()
		_farewell_left -= delta
		if _farewell_left <= 0.0:
			_finish_farewell()
	match state:
		State.HOSTING:
			for id: int in _heard.keys():
				if _clock - _heard[id] > SILENCE:
					_heard.erase(id)
					_api.disconnect_peer(id)
		State.JOINING:
			if _clock > JOIN_LIMIT:
				_on_lost()
		State.PLAYING:
			if _clock - _heard.get(1, 0.0) > SILENCE:
				_on_lost()
			elif _clock > _next_ping:
				_next_ping = _clock + 2.0
				_send(1, Kind.PING, var_to_bytes(Time.get_ticks_msec()))
		State.RECONNECTING:
			if _wait > 0.0:
				_wait -= delta
				if _wait <= 0.0:
					_dial()
			elif _clock > JOIN_LIMIT:
				_on_lost()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_runner):
		return
	var at := _runner.global_position
	var velocity := (at - _last_position) / delta
	_last_position = at
	_ticks += 1
	if _ticks % roundi(Engine.physics_ticks_per_second / float(RATE)) != 0:
		return
	if state == State.PLAYING:
		_send(1, Kind.REPORT, _observe(velocity).encode())
	elif state == State.HOSTING:
		_pending[1] = [_observe(velocity).encode()]
		_broadcast()
		_rounds += 1
		if _rounds % 2 == 0 and players.size() > 1:
			_share_field(Kind.ATTACK, _defense)
			_share_field(Kind.MISSION, _missions)
			_share_field(Kind.CENTER, _war)

func _observe(velocity: Vector3) -> RunnerState:
	var moment := RunnerState.new()
	# The physics clock, because the position belongs to a physics step.
	moment.time = roundi(Engine.get_physics_frames() * 1000.0 / Engine.physics_ticks_per_second)
	moment.position = _runner.global_position
	moment.velocity = velocity if velocity.length() < 40.0 else Vector3.ZERO
	moment.yaw = _runner.visual.rotation.y
	moment.speed = _runner.ground_speed
	moment.clip = _runner.animation_clip()
	moment.fraction = _runner.traversal_fraction()
	moment.wall_side = _runner.pose_side()
	moment.landings = _landings
	moment.impact = _impact
	moment.relocations = _relocations
	moment.phase = _runner.mark.phase
	moment.essence = _runner.mark.essence
	if _blade != null:
		moment.weapon = Armory.number(_blade.weapon)
		moment.drawn = _blade.drawn
		moment.down = _war.down
	return moment

## Sends everything that came in since the last round in one message.
func _broadcast() -> void:
	var news := {}
	for id: int in _pending:
		var tag := PackedByteArray()
		tag.resize(4)
		tag.encode_u32(0, id)
		news[id] = PackedByteArray()
		for report: PackedByteArray in _pending[id]:
			news[id].append_array(tag)
			news[id].append_array(report)
	_pending.clear()
	for id: int in players:
		if id == 1:
			continue
		_allowance[id] = minf(_allowance.get(id, 0.0) + 1.5, RATE * 2.0)
		var line := _line(id)
		if line != null and line.get_current_outbound_buffered_amount() < CONGESTED:
			var bytes := PackedByteArray()
			for other: int in news:
				if other != id:
					bytes.append_array(news[other])
			_send(id, Kind.WORLD, bytes)

## What the Hollow are up to, for everybody who can keep up.
func _share_field(kind: Kind, field: HollowField) -> void:
	var news := field.report() if field != null else PackedByteArray()
	if news.is_empty():
		return
	for id: int in players:
		var line := _line(id) if id != 1 else null
		if line != null and line.get_current_outbound_buffered_amount() < CONGESTED:
			_send(id, kind, news)

## The connection to somebody, or null when it is gone.
func _line(id: int) -> WebSocketPeer:
	var peer := _api.multiplayer_peer as WebSocketMultiplayerPeer
	return peer.get_peer(id) if peer != null and id in _api.get_peers() else null

func _send(id: int, kind: Kind, body: PackedByteArray) -> void:
	var line := _line(id)
	if line == null or line.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var bytes := PackedByteArray([kind])
	bytes.append_array(body)
	_api.send_bytes(bytes, id)

func _on_packet(id: int, bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	_heard[id] = _clock
	var body := bytes.slice(1)
	if state == State.HOSTING:
		if not players.has(id):
			return
		match bytes[0]:
			Kind.REPORT:
				_take_report(id, body)
			Kind.ASK:
				if _defense != null and _places.has(id) and body.size() < 8 and _allowance[id] >= 1.0:
					_allowance[id] -= 1.0
					_defense.take_request(body, _places[id])
			Kind.MISSION_ASK:
				if _missions != null and _places.has(id) and body.size() <= MISSION_ASK and _allowance[id] >= 1.0:
					_allowance[id] -= 1.0
					_missions.take_request(body, _places[id])
			Kind.CENTER_ASK:
				# One swing can go through a whole crowd.
				if _war != null and _places.has(id) and body.size() <= CENTER_ASK and _allowance[id] >= 0.2:
					_allowance[id] -= 0.2
					_war.take_request(body, _places[id])
			Kind.SWING:
				if body.size() == SWING and _allowance[id] >= 1.0:
					_allowance[id] -= 1.0
					body.encode_u32(0, id)
					_show_swing(id, body)
					_pass_on(Kind.SWING, id, body)
			Kind.SPELL:
				if body.size() == SPELL and _allowance[id] >= 1.0:
					_allowance[id] -= 1.0
					body.encode_u32(0, id)
					_show_spell(id, body)
					_pass_spell(id, body)
			Kind.PING:
				if body.size() < 32 and _allowance[id] >= 1.0:
					_allowance[id] -= 1.0
					_send(id, Kind.PONG, body)
	elif id == 1 and state == State.PLAYING:
		match bytes[0]:
			Kind.WORLD:
				_read_world(body)
			Kind.ATTACK:
				if _defense != null:
					_defense.take_report(body)
			Kind.MISSION:
				if _missions != null:
					_missions.take_report(body)
			Kind.CENTER:
				if _war != null:
					_war.take_report(body)
			Kind.SWING:
				if body.size() == SWING:
					_show_swing(body.decode_u32(0), body)
			Kind.SPELL:
				if body.size() == SPELL:
					_show_spell(body.decode_u32(0), body)
			Kind.ROSTER:
				_read_roster(bytes_to_var(body))
			Kind.PONG:
				var sent: Variant = bytes_to_var(body)
				if sent is int:
					latency = clampi(Time.get_ticks_msec() - sent, 0, 9999)
			Kind.CLOSING:
				_end("%s stopped the game. You play alone now" % host_name)

func _take_report(id: int, body: PackedByteArray) -> void:
	var moment := RunnerState.decode(body)
	if moment == null or _allowance[id] < 1.0:
		return
	_allowance[id] -= 1.0
	var waiting: Array = _pending.get_or_add(id, [])
	waiting.append(body)
	if waiting.size() > 6:
		waiting.pop_front()
	_show_remote(id, moment)

func _read_world(body: PackedByteArray) -> void:
	var size := RunnerState.SIZE + 4
	for i in body.size() / size:
		var id := body.decode_u32(i * size)
		if id == _api.get_unique_id() or not players.has(id):
			continue
		var moment := RunnerState.decode(body.slice(i * size + 4, (i + 1) * size))
		if moment != null:
			_show_remote(id, moment)

func _show_remote(id: int, moment: RunnerState) -> void:
	if not _remotes.has(id):
		var remote := RemoteRunner.new()
		remote.name = "Runner%d" % id
		remote.title = players[id].name
		remote.slot = players[id].slot
		_remotes[id] = remote
		add_child(remote)
	_remotes[id].receive(moment, Time.get_ticks_msec())
	_remotes[id].elsewhere = alone
	_places[id] = moment.position

func _clear_remotes() -> void:
	for id: int in _remotes:
		_remotes[id].queue_free()
	_remotes.clear()
	_places.clear()

func _announce_roster() -> void:
	var list := []
	for id: int in players:
		list.append([id, players[id].name, players[id].slot])
	for id: int in players:
		if id != 1:
			_send(id, Kind.ROSTER, var_to_bytes(list))
	_fit_remotes()
	changed.emit()

func _read_roster(list: Variant) -> void:
	if not list is Array:
		return
	var before := players
	players = {}
	for entry: Variant in list:
		if entry is Array and entry.size() == 3 and entry[0] is int and entry[1] is String and entry[2] is int:
			players[entry[0]] = {"name": clean_name(entry[1]), "slot": entry[2]}
	var me := _api.get_unique_id()
	host_name = players[1].name if players.has(1) else ""
	if not before.is_empty():
		for id: int in players:
			if id != me and not before.has(id) and not _was_here(before, players[id].slot):
				notice.emit("%s joined" % players[id].name, true)
		for id: int in before:
			if not players.has(id) and not _was_here(players, before[id].slot):
				notice.emit("%s left" % before[id].name, false)
	RunnerColors.dress(_runner.visual, own_slot())
	_fit_remotes()
	changed.emit()

## A player who dialed in again gets a new id but keeps the color.
func _was_here(list: Dictionary, slot: int) -> bool:
	return list.values().any(func(entry: Dictionary) -> bool: return entry.slot == slot)

func _fit_remotes() -> void:
	for id: int in _remotes.keys():
		if players.has(id):
			_remotes[id].title = players[id].name
			_remotes[id].slot = players[id].slot
		else:
			_remotes[id].queue_free()
			_remotes.erase(id)
			_places.erase(id)

func own_slot() -> int:
	var me := _api.get_unique_id() if is_online() and state != State.RECONNECTING else 1
	return players[me].slot if players.has(me) else 0
