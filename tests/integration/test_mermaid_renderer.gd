extends GutTest

const MermaidRenderer := preload("res://addons/md_preview/mermaid/mermaid_renderer.gd")
const BrowserLocator := preload("res://addons/md_preview/mermaid/browser_locator.gd")
const MarkdownParser := preload("res://addons/md_preview/markdown/markdown_parser.gd")
const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const CACHE_DIRECTORY: String = "user://test_mermaid_renderer"
const MAX_WAIT_SECONDS: float = 60.0

var _renderer: MermaidRenderer
var _ready_keys: Dictionary = {}
var _failures: Dictionary = {}


func before_each() -> void:
	_remove_tree(ProjectSettings.globalize_path(CACHE_DIRECTORY))
	_ready_keys.clear()
	_failures.clear()
	_renderer = MermaidRenderer.new()
	_renderer.setup(ProjectSettings.globalize_path(CACHE_DIRECTORY))
	_renderer.diagram_ready.connect(func(key: String, texture: Texture2D) -> void: _ready_keys[key] = texture)
	_renderer.diagram_failed.connect(func(key: String, message: String) -> void: _failures[key] = message)
	add_child_autofree(_renderer)


func after_all() -> void:
	_remove_tree(ProjectSettings.globalize_path(CACHE_DIRECTORY))


func test_every_diagram_type_renders() -> void:
	if not _has_browser():
		pending("No Chromium-based browser on this machine.")
		return
	var sources: Array[String] = _sample_diagrams()
	var keys: Array[String] = []

	for source: String in sources:
		keys.append(_renderer.request(source))
	await _wait_real(func() -> bool: return _ready_keys.size() + _failures.size() >= keys.size())

	assert_eq(_failures, {}, "every diagram renders without error")
	assert_eq(_ready_keys.size(), sources.size())


func test_rendered_image_is_cropped_and_transparent() -> void:
	if not _has_browser():
		pending("No Chromium-based browser on this machine.")
		return

	var key: String = _renderer.request("flowchart LR\n  A --> B")
	await _wait_real(func() -> bool: return _ready_keys.has(key) or _failures.has(key))

	var image: Image = (_ready_keys.get(key, PlaceholderTexture2D.new()) as Texture2D).get_image()
	assert_between(image.get_width(), 100, 600)
	assert_eq(image.get_pixel(0, image.get_height() - 1).a, 0.0)


func test_invalid_diagram_reports_the_mermaid_error() -> void:
	if not _has_browser():
		pending("No Chromium-based browser on this machine.")
		return

	var key: String = _renderer.request("flowchart LR\n  A --> --> B ((")
	await _wait_real(func() -> bool: return _ready_keys.has(key) or _failures.has(key))

	assert_string_contains(str(_failures.get(key, "")), "Parse error")


func test_second_request_is_served_from_the_cache() -> void:
	if not _has_browser():
		pending("No Chromium-based browser on this machine.")
		return
	var key: String = _renderer.request("pie\n  \"A\" : 1")
	await _wait_real(func() -> bool: return _ready_keys.has(key))
	_ready_keys.clear()

	_renderer.request("pie\n  \"A\" : 1")
	await wait_frames(2)

	assert_true(_ready_keys.has(key))


func _wait_real(condition: Callable) -> void:
	var deadline: int = Time.get_ticks_msec() + int(MAX_WAIT_SECONDS * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


func _has_browser() -> bool:
	return not BrowserLocator.new().find().is_empty()


func _sample_diagrams() -> Array[String]:
	var sources: Array[String] = []
	for child: RefCounted in MarkdownParser.parse(FileAccess.get_file_as_string("res://samples/diagrams.md")).children:
		var block: MdNode = child as MdNode
		if block.type == MdNode.Type.CODE_BLOCK and block.info == "mermaid":
			sources.append(block.literal.trim_suffix("\n"))
	return sources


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
