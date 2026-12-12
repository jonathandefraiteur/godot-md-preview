@tool
extends Node

signal document_shown(path: String, text: String)
signal document_changed(path: String, text: String)
signal document_hidden

const ScriptEditorBridge := preload("res://addons/md_preview/editor/script_editor_bridge.gd")
const CODE_FENCES: PackedStringArray = ["```", "~~~"]

@export_range(0.0, 2.0, 0.05) var debounce_seconds: float = 0.25

var _bridge: ScriptEditorBridge
var _script_editor: ScriptEditor
var _path: String = ""
var _code_edit: CodeEdit
var _debounce: Timer


func setup(bridge: ScriptEditorBridge, script_editor: ScriptEditor) -> void:
	_bridge = bridge
	_script_editor = script_editor


func current_path() -> String:
	return _path


func _ready() -> void:
	_debounce = Timer.new()
	_debounce.one_shot = true
	_debounce.wait_time = maxf(debounce_seconds, 0.01)
	_debounce.timeout.connect(_emit_change)
	add_child(_debounce)
	_bridge.tabs().tab_changed.connect(_on_tab_changed)
	_script_editor.editor_script_changed.connect(_on_editor_script_changed)
	_script_editor.script_close.connect(_on_editor_script_changed)
	_refresh.call_deferred()


func _exit_tree() -> void:
	_detach_code_edit()
	if _bridge.tabs().tab_changed.is_connected(_on_tab_changed):
		_bridge.tabs().tab_changed.disconnect(_on_tab_changed)
	if _script_editor.editor_script_changed.is_connected(_on_editor_script_changed):
		_script_editor.editor_script_changed.disconnect(_on_editor_script_changed)
	if _script_editor.script_close.is_connected(_on_editor_script_changed):
		_script_editor.script_close.disconnect(_on_editor_script_changed)


func _on_tab_changed(_tab: int) -> void:
	_refresh.call_deferred()


func _on_editor_script_changed(_script: Script) -> void:
	_refresh.call_deferred()


func protect_markdown_indentation() -> void:
	for markdown_edit: CodeEdit in _bridge.markdown_code_edits():
		markdown_edit.indent_use_spaces = true
		for fence: String in CODE_FENCES:
			if not markdown_edit.has_string_delimiter(fence):
				markdown_edit.add_string_delimiter(fence, fence, false)


func _refresh() -> void:
	protect_markdown_indentation()
	var path: String = _bridge.current_markdown_path()
	var code_edit: CodeEdit = _bridge.current_code_edit() if not path.is_empty() else null
	if path == _path and code_edit == _code_edit:
		return
	_detach_code_edit()
	_path = path
	if code_edit == null:
		_path = ""
		document_hidden.emit()
		return
	_code_edit = code_edit
	_code_edit.text_changed.connect(_on_text_changed)
	document_shown.emit(_path, _code_edit.text)


func _detach_code_edit() -> void:
	if _debounce != null:
		_debounce.stop()
	if _code_edit != null and is_instance_valid(_code_edit) and _code_edit.text_changed.is_connected(_on_text_changed):
		_code_edit.text_changed.disconnect(_on_text_changed)
	_code_edit = null


func _on_text_changed() -> void:
	_debounce.start()


func _emit_change() -> void:
	if _code_edit != null and is_instance_valid(_code_edit):
		document_changed.emit(_path, _code_edit.text)
