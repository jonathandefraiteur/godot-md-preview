@tool
extends Node

const METADATA_SECTION: String = "md_preview"
const METADATA_WIDTH: String = "preview_width"

@export_range(0.1, 0.9, 0.05) var default_share: float = 0.45
@export_range(100, 1000, 10) var minimum_editor_width: int = 300

var _split: SplitContainer
var _panel: Control
var _placing: bool = false


func setup(split: SplitContainer, panel: Control) -> void:
	_split = split
	_panel = panel


func _ready() -> void:
	_split.resized.connect(place)
	_split.dragged.connect(_on_dragged)
	_panel.visibility_changed.connect(place)


func _exit_tree() -> void:
	if is_instance_valid(_split):
		if _split.resized.is_connected(place):
			_split.resized.disconnect(place)
		if _split.dragged.is_connected(_on_dragged):
			_split.dragged.disconnect(_on_dragged)
	if is_instance_valid(_panel) and _panel.visibility_changed.is_connected(place):
		_panel.visibility_changed.disconnect(place)


func place() -> void:
	if not _panel.visible or _panel.get_parent() != _split or _split.size.x <= 0.0:
		return
	var offsets: PackedInt32Array = _split.split_offsets
	var panel_index: int = _panel.get_index()
	if offsets.size() < panel_index:
		offsets.resize(panel_index)
	var start: int = offsets[panel_index - 2] if panel_index >= 2 else 0
	var available: float = _split.size.x - start
	var wanted: float = EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, METADATA_WIDTH, available * default_share)
	var width: float = clampf(wanted, float(_panel.get_combined_minimum_size().x), maxf(available - minimum_editor_width, float(_panel.get_combined_minimum_size().x)))
	var separation: int = _split.get_theme_constant("separation")
	offsets[panel_index - 1] = int(_split.size.x - width - separation)
	_placing = true
	_split.split_offsets = offsets
	_placing = false


func _on_dragged(_offset: int) -> void:
	if _placing or not _panel.visible or _panel.get_parent() != _split:
		return
	_save_width.call_deferred()


func _save_width() -> void:
	EditorInterface.get_editor_settings().set_project_metadata(METADATA_SECTION, METADATA_WIDTH, _panel.size.x)
