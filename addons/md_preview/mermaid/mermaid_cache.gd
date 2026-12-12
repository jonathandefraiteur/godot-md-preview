@tool
extends RefCounted

var _directory: String
var _engine_version: String


func _init(directory: String, engine_version: String) -> void:
	_directory = directory
	_engine_version = engine_version


func key_for(source: String, theme: String, scale: float) -> String:
	return ("%s|%s|%s|%s" % [_engine_version, theme, str(scale), source]).sha256_text()


func has(key: String) -> bool:
	return FileAccess.file_exists(_path_for(key))


func load_image(key: String) -> Image:
	if not has(key):
		return null
	return Image.load_from_file(_path_for(key))


func store(key: String, png: PackedByteArray) -> Error:
	var error: Error = DirAccess.make_dir_recursive_absolute(_directory)
	if error != OK:
		return error
	var file: FileAccess = FileAccess.open(_path_for(key), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(png)
	file.close()
	return OK


func _path_for(key: String) -> String:
	return _directory.path_join(key + ".png")
