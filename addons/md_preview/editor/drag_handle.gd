@tool
extends Control

signal dragged(delta: float)
signal released

@export_range(2, 32, 1) var thickness: int = 8

var _dragging: bool = false


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_VSPLIT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	custom_minimum_size.y = thickness


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		if not _dragging:
			released.emit()
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		dragged.emit(motion.relative.y)
		accept_event()


func _draw() -> void:
	var line_color: Color = get_theme_color("contrast_color_1", "Editor") if has_theme_color("contrast_color_1", "Editor") else Color(0.5, 0.5, 0.5)
	var middle: float = size.y / 2.0
	draw_line(Vector2(0.0, middle), Vector2(size.x, middle), line_color, 1.0)
