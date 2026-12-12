@tool
extends RefCounted

const LinkTarget := preload("res://addons/md_preview/preview/link_target.gd")
const SUPPORTED_EXTENSIONS: PackedStringArray = ["png", "jpg", "jpeg", "webp", "svg", "bmp", "tga"]

var _cache: Dictionary = {}


func load_texture(destination: String, document_path: String) -> Texture2D:
	var target: LinkTarget = LinkTarget.new(destination, document_path)
	if target.kind != LinkTarget.Kind.FILE or not SUPPORTED_EXTENSIONS.has(target.target.get_extension().to_lower()):
		return null
	if not FileAccess.file_exists(target.target):
		return null
	var modified: int = FileAccess.get_modified_time(target.target)
	var cached: Dictionary = _cache.get(target.target, {})
	if cached.get("modified", -1) == modified:
		return cached["texture"]
	var image: Image = Image.new()
	var error: Error
	if target.target.get_extension().to_lower() == "svg":
		error = image.load_svg_from_buffer(FileAccess.get_file_as_bytes(target.target))
	else:
		error = image.load(target.target)
	if error != OK:
		return null
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_cache[target.target] = {"modified": modified, "texture": texture}
	return texture
