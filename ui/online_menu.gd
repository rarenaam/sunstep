class_name OnlineMenu
extends Node
## The title screen and the pages for playing together.

const INTRO := "Your game runs the world for everyone. Friends join with a code, as long as your game stays open."
const WHERE_CODE := "Your friend gets a code after Start hosting. Ask for it and fill it in here."
const NO_CODE := "This does not look like a code. It is a few words with dashes in between, such as amber-river-walk-home."
const DOWNLOAD := "The first time, Sunskip downloads cloudflared (55 MB), a free program from Cloudflare that lets friends in without opening your router. Only the host needs it."

var at_title := false

var _hud: GameHUD
var _session: NetSession
var _settings: SunskipPreferences
var _status: Label
var _join: Button
var _code: LineEdit
var _password: LineEdit
var _complaint := ""

func setup(hud: GameHUD, session: NetSession, settings: SunskipPreferences) -> void:
	_hud = hud
	_session = session
	_settings = settings
	_session.changed.connect(_on_changed)
	_session.refused.connect(_on_refused)

func show_title() -> void:
	at_title = true
	_hud.open_page("title", "WILLOW RUN", "Sunskip", false)
	var body := _hud.page_body()
	_field("Your name", _settings.player_name, "What friends see above your head", func(text: String) -> void:
		_settings.player_name = text).max_length = NetSession.NAME_LENGTH
	_hud.add_button("Adventure", body, _hud.resume_pressed.emit).grab_focus()
	_hud.add_button("Waves   ·   The Center", body, _hud.center_wanted.emit)
	_hud.add_button("Join a friend", body, show_join)
	_hud.add_button("Host a game", body, show_host)
	if not _hud.progress.is_fresh():
		_hud.add_button("Relive the beginning", body, _hud.opening_wanted.emit)
	_hud.add_button("Settings", body, _hud.show_settings)
	_hud.add_button("Quit game", body, _hud.quit_pressed.emit)
	var version := _hud.make_text("Version " + str(ProjectSettings.get_setting("application/config/version")), 14, GameTheme.MUTED)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(version)

func show_together() -> void:
	if _session.is_online():
		show_lobby()
		return
	_hud.open_page("together", "SUNSKIP", "Play together", false)
	var body := _hud.page_body()
	_hud.add_button("Join a friend", body, show_join).grab_focus()
	_hud.add_button("Host a game", body, show_host)
	_hud.add_button("Back", body, back)

func show_join() -> void:
	_hud.open_page("join", "PLAY TOGETHER", "Join a friend", false, 560.0)
	var body := _hud.page_body()
	_paragraph(WHERE_CODE, GameTheme.MUTED)
	_code = _field("The code from your friend", _suggested_code(), "Paste the code here", func(text: String) -> void:
		_settings.last_code = text.strip_edges())
	_settings.last_code = _code.text
	_code.text_submitted.connect(func(_text: String) -> void: _start_join())
	_password = _field("Password", _settings.last_password, "Only if your friend set one", func(text: String) -> void:
		_settings.last_password = text)
	_password.text_submitted.connect(func(_text: String) -> void: _start_join())
	_password.secret = true
	_password.get_parent().visible = not _settings.last_password.is_empty()
	_status = _paragraph("", GameTheme.HONEY)
	_join = _hud.add_button("Join", body, _start_join)
	_hud.add_button("Back", body, back)
	if _code.text.is_empty():
		_code.grab_focus()
	else:
		_join.grab_focus()
	_complaint = ""
	_refresh()

## A code that was just copied from a chat goes before the one from last time.
func _suggested_code() -> String:
	var copied := DisplayServer.clipboard_get().strip_edges() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""
	var quick := RegEx.create_from_string("^(https://)?[a-z0-9]+(-[a-z0-9]+){2,}(\\.trycloudflare\\.com/?)?$")
	return copied if quick.search(copied) != null else _settings.last_code

func _start_join() -> void:
	if _session.state == NetSession.State.JOINING:
		_session.leave()
		return
	_complaint = ""
	# A field reports its changes a moment later than the Enter key.
	_settings.last_code = _code.text.strip_edges()
	_settings.last_password = _password.text
	_hud.settings_closed.emit()
	if not _session.join(_settings.player_name, _settings.last_code, _settings.last_password if _password.get_parent().visible else ""):
		_complaint = NO_CODE
	_refresh()

func _on_refused(reason: String) -> void:
	_complaint = reason
	if reason == "password" and _hud.page == "join":
		_complaint = "This password is not right." if _password.get_parent().visible else "Your friend set a password for this game."
		_password.get_parent().show()
		_password.grab_focus()
	_refresh()

func show_host() -> void:
	if _session.is_online():
		show_lobby()
		return
	_hud.open_page("host", "PLAY TOGETHER", "Host a game", false, 600.0)
	var body := _hud.page_body()
	_paragraph(INTRO, GameTheme.MUTED)
	_field("Password (optional)", _settings.host_password, "Friends type this once", func(text: String) -> void:
		_settings.host_password = text)
	var start := _hud.add_button("Start hosting", body, _start_hosting)
	var address := _field("Fixed address (optional)", _settings.host_address, "Leave empty for a new code every time", func(text: String) -> void:
		_settings.host_address = text.strip_edges()
		_refresh())
	body.move_child(address.get_parent(), start.get_index())
	_status = _paragraph("", GameTheme.MUTED)
	body.move_child(_status, start.get_index())
	_hud.add_button("Back", body, back)
	start.grab_focus()
	_complaint = ""
	_refresh()

func _start_hosting() -> void:
	_hud.settings_closed.emit()
	if not _settings.host_address.is_empty() and NetSession.address_of(_settings.host_address).is_empty():
		_complaint = "This fixed address does not look right."
	elif _session.host(_settings.player_name, _settings.host_password, _settings.host_address) == OK:
		show_lobby()
		return
	else:
		_complaint = "Another Sunskip is already hosting on this computer."
	_refresh()

func show_lobby() -> void:
	var hosting := _session.state == NetSession.State.HOSTING
	var title := "Your game" if hosting else "%s's game" % _session.host_name
	_hud.open_page("lobby", "PLAY TOGETHER", title, false, 600.0)
	var body := _hud.page_body()
	var tunnel := _session.tunnel
	if hosting:
		if tunnel.state == HostTunnel.State.OPEN:
			var plate := _hud.make_card(body, GameTheme.WELL, GameTheme.HONEY, 8, 16, 12)
			var code := _hud.make_text(tunnel.code, 24, GameTheme.HONEY, true)
			code.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			plate.add_child(code)
			var copy := _hud.add_button("Copy the code", body, func() -> void: pass)
			copy.pressed.connect(func() -> void:
				DisplayServer.clipboard_set(tunnel.code)
				copy.text = "Copied. Send it to your friends")
	_status = _paragraph("", GameTheme.MUTED)
	if hosting and tunnel.state == HostTunnel.State.FAILED:
		_hud.add_button("Try again", body, tunnel.open.bind(NetSession.PORT))
	body.add_child(_hud.make_text("%d of %d players" % [_session.players.size(), NetSession.MAX_PLAYERS], 15, GameTheme.HONEY, true))
	var list := GridContainer.new()
	list.columns = 2
	body.add_child(list)
	for id: int in _session.players:
		var player: Dictionary = _session.players[id]
		var line := _hud.make_text(player.name + ("   ·   host" if id == 1 else ""), 20, RunnerColors.label(player.slot), true)
		line.clip_text = true
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(line)
	_hud.add_button("Play" if at_title else "Back to the game", body, _hud.resume_pressed.emit).grab_focus()
	_hud.add_button("Stop hosting" if hosting else "Leave this game", body, _leave)
	_refresh()

func _leave() -> void:
	_session.leave()
	if at_title:
		show_title()
	else:
		_hud.show_pause()

func back() -> void:
	if _session.state == NetSession.State.JOINING:
		_session.leave()
	_hud.settings_closed.emit()
	if _hud.page == "lobby" and at_title:
		_hud.resume_pressed.emit()
	elif at_title:
		show_title()
	elif _hud.page in ["join", "host"]:
		show_together()
	else:
		_hud.show_pause()

func _on_changed() -> void:
	if _hud.page == "lobby":
		if _session.is_online():
			show_lobby()
		else:
			show_together()
	else:
		_refresh()

func _process(_delta: float) -> void:
	if _hud.page == "lobby" and _session.tunnel.state == HostTunnel.State.DOWNLOADING or _session.state == NetSession.State.PLAYING:
		_refresh()

func _refresh() -> void:
	if not is_instance_valid(_status):
		return
	var text := _complaint
	match _hud.page:
		"join":
			var busy := _session.state == NetSession.State.JOINING
			_join.text = "Cancel" if busy else "Join"
			if busy:
				text = "Looking for your friend..."
		"host":
			if text.is_empty() and _settings.host_address.is_empty() and not _session.tunnel.has_program():
				text = DOWNLOAD
		"lobby":
			text = _lobby_status()
	_status.text = text
	_status.visible = not text.is_empty()

func _lobby_status() -> String:
	var tunnel := _session.tunnel
	match _session.state:
		NetSession.State.PLAYING:
			return "Connected" if _session.latency < 0 else "Connected  ·  %d ms" % _session.latency
		NetSession.State.RECONNECTING:
			return "Connection lost. Trying again..."
	match tunnel.state:
		HostTunnel.State.DOWNLOADING:
			return "Downloading cloudflared  ·  %d%%" % roundi(tunnel.progress() * 100.0)
		HostTunnel.State.OPENING:
			return "Making an address for your game..."
		HostTunnel.State.SETTLING:
			return "Checking if friends can reach you. This takes about 20 seconds."
		HostTunnel.State.OPEN:
			if tunnel.proven:
				return "Friends can join now. Keep the game open while they play."
			return "Your computer could not check this address itself. Friends can still try the code."
		HostTunnel.State.FAILED:
			return tunnel.problem
	return ""

func _field(label: String, value: String, placeholder: String, on_change: Callable) -> LineEdit:
	var column := _hud.make_stack(4)
	_hud.page_body().add_child(column)
	column.add_child(_hud.make_text(label, 16, GameTheme.MUTED))
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.max_length = 200
	edit.custom_minimum_size.y = 46.0
	edit.text_changed.connect(on_change)
	column.add_child(edit)
	return edit

func _paragraph(text: String, tone: Color) -> Label:
	var label := _hud.make_text(text, 17, tone)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud.page_body().add_child(label)
	return label
