@tool
extends TextureRect

var _natural_size: Vector2 = Vector2.ZERO


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_fit)


func show_texture(shown: Texture2D, display_scale: float) -> void:
	texture = shown
	_natural_size = shown.get_size() * display_scale
	custom_minimum_size.y = _natural_size.y
	_fit()


func natural_size() -> Vector2:
	return _natural_size


func _fit() -> void:
	if _natural_size.x <= 0.0 or size.x <= 0.0:
		return
	var height: float = _natural_size.y * minf(_natural_size.x, size.x) / _natural_size.x
	if not is_equal_approx(custom_minimum_size.y, height):
		custom_minimum_size.y = height
