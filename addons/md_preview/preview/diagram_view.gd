@tool
extends VBoxContainer

enum Status { PENDING, READY, FAILED }

var _status: Status = Status.PENDING
var _image: TextureRect
var _message: Label
var _natural_size: Vector2 = Vector2.ZERO


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.text = "Rendering diagram…"
	add_child(_message)
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_image.visible = false
	add_child(_image)
	resized.connect(_fit)


func status() -> Status:
	return _status


func show_texture(texture: Texture2D, display_scale: float) -> void:
	_status = Status.READY
	_natural_size = texture.get_size() * display_scale
	_image.texture = texture
	_image.visible = true
	_message.visible = false
	_fit()


func show_error(message: String) -> void:
	_status = Status.FAILED
	_image.visible = false
	_message.visible = true
	_message.text = "Mermaid: " + message
	_message.add_theme_color_override("font_color", get_theme_color("error_color", "Editor"))


func _fit() -> void:
	if _natural_size.x <= 0.0 or size.x <= 0.0:
		return
	var width: float = minf(_natural_size.x, size.x)
	_image.custom_minimum_size = Vector2(width, _natural_size.y * width / _natural_size.x)
	_image.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
