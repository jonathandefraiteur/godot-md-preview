@tool
extends Node

signal diagram_ready(key: String, texture: Texture2D)
signal diagram_failed(key: String, message: String)

const BrowserLocator := preload("res://addons/md_preview/mermaid/browser_locator.gd")
const DevToolsBrowser := preload("res://addons/md_preview/mermaid/devtools_browser.gd")
const MermaidCache := preload("res://addons/md_preview/mermaid/mermaid_cache.gd")
const MermaidPageScript := preload("res://addons/md_preview/mermaid/mermaid_page_script.gd")
const MERMAID_VERSION: String = "11.17.2"
const MERMAID_FILE: String = "vendor/mermaid/mermaid.min.js"
const FONT_AWESOME_CSS_FILE: String = "vendor/fontawesome/css/all.min.css"
const FONT_AWESOME_FONT_DIRECTORY: String = "vendor/fontawesome/webfonts"
const NO_BROWSER_MESSAGE: String = "No Chromium-based browser found (Chrome, Chromium, Edge or Brave). Install one, or set its path in Editor Settings > Markdown Preview > Mermaid > Browser Path."
const SANDBOX_MESSAGE: String = "This Godot editor runs in a %s sandbox, which cannot start the browsers installed on the system. To render diagrams, use the Godot editor downloaded from godotengine.org."

@export_global_file var browser_path: String = ""
@export_range(1.0, 4.0, 0.5) var render_scale: float = 2.0
@export_range(5.0, 600.0, 5.0) var idle_seconds: float = 60.0
@export var theme: String = "default"

var _cache_directory: String = ""
var _cache: MermaidCache
var _browser: DevToolsBrowser
var _idle_deadline_msec: int = -1
var _textures: Dictionary = {}
var _failures: Dictionary = {}
var _queue: Array[Dictionary] = []
var _queued_keys: Dictionary = {}
var _busy: bool = false
var _bootstrapped: bool = false
var _render_count: int = 0


func setup(cache_directory: String) -> void:
	_cache_directory = cache_directory
	_cache = MermaidCache.new(cache_directory.path_join("diagrams"), MERMAID_VERSION)


func key_for(source: String) -> String:
	return _cache.key_for(source, theme, render_scale)


func display_scale() -> float:
	return 1.0 / render_scale


func request(source: String) -> String:
	var key: String = key_for(source)
	if _textures.has(key):
		diagram_ready.emit.call_deferred(key, _textures[key])
		return key
	if _failures.has(key):
		diagram_failed.emit.call_deferred(key, _failures[key])
		return key
	var image: Image = _cache.load_image(key)
	if image != null:
		_textures[key] = ImageTexture.create_from_image(image)
		diagram_ready.emit.call_deferred(key, _textures[key])
		return key
	if not _queued_keys.has(key):
		_queued_keys[key] = true
		_queue.append({"key": key, "source": source, "theme": theme, "scale": render_scale})
		_pump.call_deferred()
	return key


func _ready() -> void:
	_browser = DevToolsBrowser.new()
	add_child(_browser)


func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	_idle_deadline_msec = -1
	var failure: String = await _ensure_browser()
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		_queued_keys.erase(job["key"])
		if not failure.is_empty():
			diagram_failed.emit(job["key"], failure)
			continue
		await _render(job)
	_busy = false
	_idle_deadline_msec = Time.get_ticks_msec() + int(idle_seconds * 1000.0)


func _ensure_browser() -> String:
	if _browser.state() == DevToolsBrowser.State.READY and _bootstrapped:
		return ""
	var locator: BrowserLocator = BrowserLocator.new()
	var executable: String = locator.find(browser_path)
	if executable.is_empty():
		var sandbox: String = locator.sandbox_name()
		return SANDBOX_MESSAGE % sandbox if not sandbox.is_empty() else NO_BROWSER_MESSAGE
	if _browser.state() == DevToolsBrowser.State.STOPPED:
		_bootstrapped = false
		var failure: Array[String] = [""]
		var on_failed: Callable = func(message: String) -> void: failure[0] = message
		_browser.start_failed.connect(on_failed, CONNECT_ONE_SHOT)
		await _browser.start(executable, _cache_directory)
		if _browser.start_failed.is_connected(on_failed):
			_browser.start_failed.disconnect(on_failed)
		if not failure[0].is_empty():
			return failure[0]
	if _browser.state() != DevToolsBrowser.State.READY:
		return "The browser did not start."
	await _browser.call_method("Emulation.setDefaultBackgroundColorOverride", {"color": {"r": 0, "g": 0, "b": 0, "a": 0}})
	var response: Dictionary = await _browser.call_method("Runtime.evaluate", {
		"expression": MermaidPageScript.bootstrap_expression(_read_text(MERMAID_FILE), _font_awesome_css()),
		"awaitPromise": true,
		"returnByValue": true,
	})
	if _value_of(response) != "ready":
		return "Mermaid could not be loaded in the browser: %s" % _error_of(response)
	_bootstrapped = true
	return ""


func _render(job: Dictionary) -> void:
	_render_count += 1
	var response: Dictionary = await _browser.call_method("Runtime.evaluate", {
		"expression": MermaidPageScript.render_expression(job["source"], job["theme"], "md-preview-%d" % _render_count),
		"awaitPromise": true,
		"returnByValue": true,
	})
	var box: Variant = _value_of(response)
	if not box is Dictionary:
		diagram_failed.emit(job["key"], "Rendering failed: %s" % _error_of(response))
		return
	var result: Dictionary = box
	if not result.get("ok", false):
		_failures[job["key"]] = str(result.get("error", "Unknown Mermaid error."))
		diagram_failed.emit(job["key"], _failures[job["key"]])
		return
	var shot: Dictionary = await _browser.call_method("Page.captureScreenshot", {
		"format": "png",
		"captureBeyondViewport": true,
		"clip": {"x": result["x"], "y": result["y"], "width": result["width"], "height": result["height"], "scale": job["scale"]},
	})
	var data: String = str(shot.get("result", {}).get("data", ""))
	if data.is_empty():
		diagram_failed.emit(job["key"], "Screenshot failed: %s" % _error_of(shot))
		return
	var png: PackedByteArray = Marshalls.base64_to_raw(data)
	var image: Image = Image.new()
	if image.load_png_from_buffer(png) != OK:
		diagram_failed.emit(job["key"], "The browser returned an invalid image.")
		return
	_cache.store(job["key"], png)
	_textures[job["key"]] = ImageTexture.create_from_image(image)
	diagram_ready.emit(job["key"], _textures[job["key"]])


func _process(_delta: float) -> void:
	if _idle_deadline_msec < 0 or _busy or Time.get_ticks_msec() < _idle_deadline_msec:
		return
	_idle_deadline_msec = -1
	_browser.stop()
	_bootstrapped = false


func _font_awesome_css() -> String:
	var fonts: Dictionary = {}
	var font_directory: String = _addon_path(FONT_AWESOME_FONT_DIRECTORY)
	for file_name: String in DirAccess.get_files_at(font_directory):
		if file_name.get_extension() == "woff2":
			fonts[file_name] = FileAccess.get_file_as_bytes(font_directory.path_join(file_name))
	return MermaidPageScript.font_awesome_css(_read_text(FONT_AWESOME_CSS_FILE), fonts)


func _read_text(relative_path: String) -> String:
	return FileAccess.get_file_as_string(_addon_path(relative_path))


func _addon_path(relative_path: String) -> String:
	return (get_script() as Script).resource_path.get_base_dir().get_base_dir().path_join(relative_path)


func _value_of(response: Dictionary) -> Variant:
	return response.get("result", {}).get("result", {}).get("value", null)


func _error_of(response: Dictionary) -> String:
	if response.has("error"):
		return str(response["error"].get("message", response["error"]))
	var details: Dictionary = response.get("result", {}).get("exceptionDetails", {})
	if not details.is_empty():
		return str(details.get("exception", {}).get("description", details.get("text", "")))
	return "no details"
