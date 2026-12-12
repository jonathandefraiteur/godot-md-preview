@tool
extends Node

const ViewModeBar := preload("res://addons/md_preview/editor/view_mode_bar.gd")
const DragHandle := preload("res://addons/md_preview/editor/drag_handle.gd")
const PreviewWidthKeeper := preload("res://addons/md_preview/editor/preview_width_keeper.gd")
const METADATA_SECTION: String = "md_preview"
const METADATA_HEIGHT: String = "preview_height"

@export_range(0.1, 0.9, 0.05) var default_height_share: float = 0.45
@export_range(50, 1000, 10) var minimum_height: int = 120

var _split: SplitContainer
var _column: Control
var _tabs: Control
var _panel: Control
var _width_keeper: PreviewWidthKeeper
var _handle: DragHandle


func setup(split: SplitContainer, column: Control, tabs: Control, panel: Control, width_keeper: PreviewWidthKeeper) -> void:
	_split = split
	_column = column
	_tabs = tabs
	_panel = panel
	_width_keeper = width_keeper


func _ready() -> void:
	_handle = DragHandle.new()
	_handle.visible = false
	_handle.dragged.connect(_on_handle_dragged)
	_handle.released.connect(_save_height)


func _exit_tree() -> void:
	restore()


func is_stacked() -> bool:
	return _panel.get_parent() == _column


func apply(mode: ViewModeBar.Mode, stacked: bool, has_document: bool) -> void:
	var shows_preview: bool = has_document and mode != ViewModeBar.Mode.SOURCE
	var stack: bool = mode == ViewModeBar.Mode.SPLIT and stacked
	_move_panel(stack)
	_column.visible = not (has_document and mode == ViewModeBar.Mode.PREVIEW)
	_handle.visible = shows_preview and stack
	_panel.visible = shows_preview
	if shows_preview and stack:
		_place_height.call_deferred()
	elif shows_preview:
		_width_keeper.place.call_deferred()


func restore() -> void:
	if is_instance_valid(_column):
		_column.visible = true
	if is_instance_valid(_handle) and _handle.get_parent() != null:
		_handle.get_parent().remove_child(_handle)
	if is_instance_valid(_handle):
		_handle.queue_free()


func _move_panel(stack: bool) -> void:
	if stack == is_stacked():
		return
	_panel.get_parent().remove_child(_panel)
	if _handle.get_parent() != null:
		_handle.get_parent().remove_child(_handle)
	if stack:
		var index: int = _tabs.get_index() + 1
		_column.add_child(_handle)
		_column.move_child(_handle, index)
		_column.add_child(_panel)
		_column.move_child(_panel, index + 1)
		_panel.size_flags_vertical = Control.SIZE_FILL
	else:
		_split.add_child(_panel)
		_panel.custom_minimum_size.y = 0.0
		_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _place_height() -> void:
	if not is_stacked() or _column.size.y <= 0.0:
		return
	var wanted: float = EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, METADATA_HEIGHT, _column.size.y * default_height_share)
	_set_height(wanted)


func _set_height(height: float) -> void:
	var maximum: float = maxf(minimum_height, _column.size.y - minimum_height)
	_panel.custom_minimum_size.y = clampf(height, minimum_height, maximum)


func _on_handle_dragged(delta: float) -> void:
	_set_height(_panel.custom_minimum_size.y - delta)


func _save_height() -> void:
	EditorInterface.get_editor_settings().set_project_metadata(METADATA_SECTION, METADATA_HEIGHT, _panel.custom_minimum_size.y)
