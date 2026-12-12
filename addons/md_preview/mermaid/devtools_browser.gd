@tool
extends Node

signal started
signal start_failed(message: String)
signal _response_received

enum State { STOPPED, STARTING, READY }

const PORT_FILE: String = "DevToolsActivePort"
const PROFILE_PREFIX: String = "browser-profile-"
const BUFFER_BYTES: int = 64 * 1024 * 1024
const PROBE_TIMEOUT_MSEC: int = 500
const BROWSER_ARGUMENTS: PackedStringArray = [
	"--headless=new",
	"--remote-debugging-port=0",
	"--no-first-run",
	"--no-default-browser-check",
	"--disable-gpu",
	"--disable-extensions",
	"--disable-sync",
	"--disable-background-networking",
	"--mute-audio",
	"--hide-scrollbars",
	"--log-level=3",
	"--host-resolver-rules=MAP * ~NOTFOUND",
]

@export_range(1.0, 60.0, 0.5) var start_timeout_seconds: float = 15.0

var _state: State = State.STOPPED
var _pid: int = -1
var _profile_directory: String = ""
var _socket: WebSocketPeer
var _next_id: int = 0
var _responses: Dictionary = {}


func state() -> State:
	return _state


func start(executable: String, cache_directory: String) -> void:
	if _state != State.STOPPED:
		return
	_state = State.STARTING
	await _remove_stale_profiles(cache_directory)
	_profile_directory = cache_directory.path_join(PROFILE_PREFIX + str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(_profile_directory)
	DirAccess.remove_absolute(_profile_directory.path_join(PORT_FILE))
	var arguments: PackedStringArray = BROWSER_ARGUMENTS.duplicate()
	arguments.append("--user-data-dir=" + _profile_directory)
	arguments.append("about:blank")
	_pid = OS.create_process(executable, arguments)
	if _pid <= 0:
		_fail("Could not start the browser: %s" % executable)
		return
	var port: int = await _wait_for_port()
	if port <= 0:
		_fail("The browser did not open its DevTools port in time.")
		return
	var page_url: String = await _open_page(port)
	if page_url.is_empty():
		_fail("The browser refused to open a page.")
		return
	if not await _connect_socket(page_url):
		_fail("Could not connect to the browser page.")
		return
	_state = State.READY
	started.emit()


func call_method(method: String, params: Dictionary = {}) -> Dictionary:
	if _state != State.READY:
		return {"error": {"message": "The browser is not running."}}
	_next_id += 1
	var id: int = _next_id
	_socket.send_text(JSON.stringify({"id": id, "method": method, "params": params}))
	while not _responses.has(id):
		await _response_received
		if _state != State.READY and not _responses.has(id):
			return {"error": {"message": "The browser stopped."}}
	var response: Dictionary = _responses[id]
	_responses.erase(id)
	return response


func stop() -> void:
	if _socket != null:
		_socket.close()
		_socket = null
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1
	var was_running: bool = _state != State.STOPPED
	_state = State.STOPPED
	_responses.clear()
	if was_running:
		_response_received.emit()
	_remove_profile()


func _exit_tree() -> void:
	stop()


func _process(_delta: float) -> void:
	if _socket == null:
		return
	_socket.poll()
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED and _state == State.READY:
		stop()
		return
	var received: bool = false
	while _socket != null and _socket.get_available_packet_count() > 0:
		var message: Variant = JSON.parse_string(_socket.get_packet().get_string_from_utf8())
		if message is Dictionary and (message as Dictionary).has("id"):
			_responses[int((message as Dictionary)["id"])] = message
			received = true
	if received:
		_response_received.emit()


func _wait_for_port() -> int:
	var deadline: int = Time.get_ticks_msec() + int(start_timeout_seconds * 1000.0)
	var port_path: String = _profile_directory.path_join(PORT_FILE)
	while Time.get_ticks_msec() < deadline:
		if FileAccess.file_exists(port_path):
			var lines: PackedStringArray = FileAccess.get_file_as_string(port_path).split("\n", false)
			if lines.size() >= 2:
				return lines[0].to_int()
		await get_tree().process_frame
	return -1


func _open_page(port: int) -> String:
	var http: HTTPClient = HTTPClient.new()
	if http.connect_to_host("127.0.0.1", port) != OK:
		return ""
	var deadline: int = Time.get_ticks_msec() + int(start_timeout_seconds * 1000.0)
	while http.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		http.poll()
		if Time.get_ticks_msec() > deadline:
			return ""
		await get_tree().process_frame
	if http.request(HTTPClient.METHOD_PUT, "/json/new?about:blank", []) != OK:
		return ""
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		await get_tree().process_frame
	var body: PackedByteArray = []
	while http.get_status() == HTTPClient.STATUS_BODY:
		http.poll()
		body.append_array(http.read_response_body_chunk())
		await get_tree().process_frame
	http.close()
	var target: Variant = JSON.parse_string(body.get_string_from_utf8())
	if target is Dictionary:
		return str((target as Dictionary).get("webSocketDebuggerUrl", ""))
	return ""


func _connect_socket(url: String) -> bool:
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = BUFFER_BYTES
	_socket.outbound_buffer_size = BUFFER_BYTES
	if _socket.connect_to_url(url) != OK:
		return false
	while _socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
		_socket.poll()
		await get_tree().process_frame
	return _socket.get_ready_state() == WebSocketPeer.STATE_OPEN


func _fail(message: String) -> void:
	stop()
	start_failed.emit(message)


func _remove_stale_profiles(cache_directory: String) -> void:
	if not DirAccess.dir_exists_absolute(cache_directory):
		return
	for directory_name: String in DirAccess.get_directories_at(cache_directory):
		if not directory_name.begins_with(PROFILE_PREFIX):
			continue
		var path: String = cache_directory.path_join(directory_name)
		var lines: PackedStringArray = FileAccess.get_file_as_string(path.path_join(PORT_FILE)).split("\n", false)
		if lines.is_empty() or not await _port_answers(lines[0].to_int()):
			_remove_tree(path)


func _port_answers(port: int) -> bool:
	if port <= 0:
		return false
	var peer: StreamPeerTCP = StreamPeerTCP.new()
	if peer.connect_to_host("127.0.0.1", port) != OK:
		return false
	var deadline: int = Time.get_ticks_msec() + PROBE_TIMEOUT_MSEC
	while peer.get_status() == StreamPeerTCP.STATUS_CONNECTING and Time.get_ticks_msec() < deadline:
		peer.poll()
		await get_tree().process_frame
	var answers: bool = peer.get_status() == StreamPeerTCP.STATUS_CONNECTED
	peer.disconnect_from_host()
	return answers


func _remove_profile() -> void:
	if _profile_directory.is_empty() or not _profile_directory.get_file().begins_with(PROFILE_PREFIX):
		return
	_remove_tree(_profile_directory)
	_profile_directory = ""


func _remove_tree(path: String) -> void:
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		return
	directory.include_hidden = true
	for subdirectory: String in directory.get_directories():
		if directory.is_link(subdirectory):
			DirAccess.remove_absolute(path.path_join(subdirectory))
		else:
			_remove_tree(path.path_join(subdirectory))
	for file_name: String in directory.get_files():
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)
