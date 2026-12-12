@tool
extends VBoxContainer

const FittedTexture := preload("res://addons/md_preview/preview/fitted_texture.gd")

enum Status { PENDING, READY, FAILED }

var key: String = ""
var _status: Status = Status.PENDING
var _image: FittedTexture
var _message: Label


func _init(diagram_key: String = "") -> void:
	key = diagram_key
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.text = "Rendering diagram…"
	add_child(_message)
	_image = FittedTexture.new()
	_image.visible = false
	add_child(_image)


func status() -> Status:
	return _status


func show_texture(texture: Texture2D, display_scale: float) -> void:
	_status = Status.READY
	_image.show_texture(texture, display_scale)
	_image.visible = true
	_message.visible = false


func show_error(message: String, color: Color) -> void:
	_status = Status.FAILED
	_image.visible = false
	_message.visible = true
	_message.text = "Mermaid: " + message
	_message.add_theme_color_override("font_color", color)
