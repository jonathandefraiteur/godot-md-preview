extends GutTest

const MermaidCache := preload("res://addons/md_preview/mermaid/mermaid_cache.gd")
const DIRECTORY: String = "user://test_mermaid_cache"

var _cache: MermaidCache


func before_each() -> void:
	_cache = MermaidCache.new(DIRECTORY, "1.0.0")


func after_each() -> void:
	if not DirAccess.dir_exists_absolute(DIRECTORY):
		return
	for file_name: String in DirAccess.get_files_at(DIRECTORY):
		DirAccess.remove_absolute(DIRECTORY.path_join(file_name))
	DirAccess.remove_absolute(DIRECTORY)


func test_same_inputs_give_the_same_key() -> void:
	var first: String = _cache.key_for("pie", "default", 2.0)

	var second: String = _cache.key_for("pie", "default", 2.0)

	assert_eq(first, second)


func test_key_changes_with_each_input(params: Variant = use_parameters([
	["pie title A", "default", 2.0, "1.0.0"],
	["pie", "dark", 2.0, "1.0.0"],
	["pie", "default", 3.0, "1.0.0"],
	["pie", "default", 2.0, "2.0.0"],
])) -> void:
	var reference: String = _cache.key_for("pie", "default", 2.0)
	var other_cache: MermaidCache = MermaidCache.new(DIRECTORY, params[3])

	var key: String = other_cache.key_for(params[0], params[1], params[2])

	assert_ne(key, reference)


func test_stored_image_is_loaded_back() -> void:
	var image: Image = Image.create(3, 2, false, Image.FORMAT_RGBA8)
	var key: String = _cache.key_for("pie", "default", 2.0)

	_cache.store(key, image.save_png_to_buffer())

	assert_eq(_cache.load_image(key).get_size(), Vector2i(3, 2))


func test_unknown_key_loads_nothing() -> void:
	var image: Image = _cache.load_image("unknown")

	assert_null(image)
