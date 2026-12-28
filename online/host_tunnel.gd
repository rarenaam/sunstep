class_name HostTunnel
extends Node
## Gives the host's game an address on the internet. Cloudflare's free quick
## tunnels need no account and no open port on the router. Only the host runs
## the cloudflared program; friends just use the address.

signal changed

enum State { CLOSED, DOWNLOADING, OPENING, SETTLING, OPEN, FAILED }

const VERSION := "2026.10.4"
const SOURCE := "https://github.com/cloudflare/cloudflared/releases/download/" + VERSION + "/cloudflared-windows-amd64.exe"
const CHECKSUM := "411b16d40c8d872243efeb52c550053d00af0a8a97fbb32e730fb8aba429eaa8"
const DOWNLOAD_BYTES := 55344848
const FOLDER := "user://online"
const PROGRAM := FOLDER + "/cloudflared.exe"
const LOG := FOLDER + "/tunnel.log"
const PID := FOLDER + "/tunnel.pid"
const OPEN_LIMIT := 60.0

var state := State.CLOSED
## What a friend has to type in: the words of a quick tunnel or a full address.
var code := ""
var problem := ""
## Whether this computer reached its own game through the internet.
var proven := false
## Tests put their own stand-ins here.
var program_override := ""
var probe_override := ""
## A new address needs a moment before the whole internet knows it. Asking for
## it too early can make a provider remember that it does not exist.
var settle_seconds := 15.0

var _port := 0
var _pid := 0
var _age := 0.0
var _next_look := 0.0
var _settle := 0.0
var _probe: WebSocketPeer
var _probe_age := 0.0
var _probes := 0
var _request: HTTPRequest

func _exit_tree() -> void:
	close()

func program() -> String:
	if not program_override.is_empty():
		return program_override
	var beside := OS.get_executable_path().get_base_dir().path_join("cloudflared.exe")
	for path: String in [PROGRAM, beside]:
		if FileAccess.file_exists(path):
			return ProjectSettings.globalize_path(path)
	return ""

func has_program() -> bool:
	return not program().is_empty()

func progress() -> float:
	return clampf(_request.get_downloaded_bytes() / float(DOWNLOAD_BYTES), 0.0, 1.0) if _request != null else 0.0

func open(port: int) -> void:
	close()
	_port = port
	problem = ""
	if has_program():
		_launch()
	else:
		_download()

func use_fixed(address: String) -> void:
	close()
	code = address
	_settle_in(1.0)

func close() -> void:
	if _request != null:
		_request.cancel_request()
		_request.queue_free()
		_request = null
	if _pid > 0:
		OS.kill(_pid)
		_pid = 0
		DirAccess.remove_absolute(PID)
	_probe = null
	code = ""
	proven = false
	if state != State.CLOSED:
		_become(State.CLOSED)

func _become(next: State) -> void:
	state = next
	changed.emit()

func _fail(reason: String) -> void:
	close()
	problem = reason
	_become(State.FAILED)

func _download() -> void:
	if OS.get_name() != "Windows":
		_fail("Install cloudflared yourself on this system, or use a fixed address.")
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_request = HTTPRequest.new()
	_request.download_file = PROGRAM + ".part"
	_request.use_threads = true
	_request.request_completed.connect(_on_downloaded)
	add_child(_request)
	if _request.request(SOURCE) != OK:
		_fail("The download could not start. Check your internet connection.")
	else:
		_become(State.DOWNLOADING)

func _on_downloaded(result: int, response: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_request.queue_free()
	_request = null
	var part := PROGRAM + ".part"
	if result != HTTPRequest.RESULT_SUCCESS or response != 200:
		_fail("The download did not finish. Check your internet connection.")
	elif FileAccess.get_sha256(part) != CHECKSUM:
		DirAccess.remove_absolute(part)
		_fail("The downloaded file is damaged. Try it again.")
	elif DirAccess.rename_absolute(part, PROGRAM) != OK:
		_fail("The download could not be saved on this computer.")
	else:
		_launch()

func _launch() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_clear_leftover()
	DirAccess.remove_absolute(LOG)
	_pid = OS.create_process(program(), ["tunnel", "--no-autoupdate",
		"--url", "http://127.0.0.1:%d" % _port, "--logfile", ProjectSettings.globalize_path(LOG)])
	if _pid <= 0:
		_pid = 0
		_fail("Windows did not let cloudflared start.")
		return
	var note := FileAccess.open(PID, FileAccess.WRITE)
	if note != null:
		note.store_string(str(_pid))
		note.close()
	_age = 0.0
	_next_look = 0.0
	_become(State.OPENING)

## A game that crashed leaves its tunnel running. Stop that one first.
func _clear_leftover() -> void:
	var pid := FileAccess.get_file_as_string(PID).to_int() if FileAccess.file_exists(PID) else 0
	if pid <= 0 or OS.get_name() != "Windows":
		return
	var output := []
	OS.execute("tasklist", ["/FI", "PID eq %d" % pid, "/FO", "CSV", "/NH"], output)
	if not output.is_empty() and "cloudflared" in str(output[0]):
		OS.kill(pid)

func _process(delta: float) -> void:
	if state in [State.CLOSED, State.FAILED, State.DOWNLOADING]:
		return
	_age += delta
	if _pid > 0 and _age > _next_look:
		_next_look = _age + 0.4
		if not OS.is_process_running(_pid):
			_pid = 0
			var reason := _last_error()
			_fail("The tunnel closed." + ("" if reason.is_empty() else "\n" + reason))
			return
	match state:
		State.OPENING:
			_read_log()
			if state == State.OPENING and _age > OPEN_LIMIT:
				_fail("Cloudflare did not answer. Try again in a minute.")
		State.SETTLING:
			if _probe != null:
				_watch_probe(delta)
			elif _age > _settle:
				_start_probe()

func _read_log() -> void:
	var text := FileAccess.get_file_as_string(LOG) if FileAccess.file_exists(LOG) else ""
	var found := RegEx.create_from_string("https://((?!api\\.)[a-z0-9-]+)\\.trycloudflare\\.com").search(text)
	if found == null or not "Registered tunnel connection" in text:
		return
	code = found.get_string(1)
	_settle_in(settle_seconds)

func _settle_in(seconds: float) -> void:
	_settle = seconds
	_age = 0.0
	_next_look = 0.0
	_probes = 0
	_become(State.SETTLING)

func _last_error() -> String:
	var text := FileAccess.get_file_as_string(LOG) if FileAccess.file_exists(LOG) else ""
	var lines := text.strip_edges().split("\n")
	lines.reverse()
	for line in lines:
		var json := JSON.new()
		if json.parse(line) == OK and json.data is Dictionary and str(json.data.get("level", "")) in ["error", "fatal"]:
			return ("%s %s" % [json.data.get("error", ""), json.data.get("message", "")]).strip_edges().left(140)
	return ""

## Walks the same road as a friend: out to the internet and back to this game.
func _start_probe() -> void:
	_probe = WebSocketPeer.new()
	_probe_age = 0.0
	_probes += 1
	if _probe.connect_to_url(probe_override if not probe_override.is_empty() else NetSession.address_of(code)) != OK:
		_finish_probe(false)

func _watch_probe(delta: float) -> void:
	_probe.poll()
	_probe_age += delta
	match _probe.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			_finish_probe(true)
		WebSocketPeer.STATE_CLOSED:
			_finish_probe(false)
		_:
			if _probe_age > 10.0:
				_finish_probe(false)

func _finish_probe(reached: bool) -> void:
	if _probe.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_probe.close()
		_probe.poll()
	_probe = null
	if reached or _probes >= 4:
		proven = reached
		_become(State.OPEN)
	else:
		_age = _settle - 6.0
