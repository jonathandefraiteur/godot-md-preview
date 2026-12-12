@tool
extends RefCounted

const MARKDOWN_EXTENSIONS: PackedStringArray = ["md", "markdown"]
const TEXT_FILE_EXTENSIONS_SETTING: String = "docks/filesystem/textfile_extensions"

var _script_editor: ScriptEditor
var _split: HSplitContainer
var _tabs: TabContainer
var _script_list: ItemList
var _menu_bar: HBoxContainer


func _init(script_editor: ScriptEditor) -> void:
	_script_editor = script_editor
	for candidate: Node in script_editor.find_children("*", "HSplitContainer", true, false):
		if candidate.get_child_count() < 2 or candidate.get_parent() == null:
			continue
		var tabs: TabContainer = _first_child_of_type(candidate.get_child(1), "TabContainer") as TabContainer
		var script_list: ItemList = _first_descendant_of_type(candidate.get_child(0), "ItemList") as ItemList
		var menu_bar: HBoxContainer = _first_child_of_type(candidate.get_parent(), "HBoxContainer") as HBoxContainer
		if tabs != null and script_list != null and menu_bar != null:
			_split = candidate as HSplitContainer
			_tabs = tabs
			_script_list = script_list
			_menu_bar = menu_bar
			return


func is_supported() -> bool:
	return _menu_bar != null and _split != null and _tabs != null and _script_list != null


func split() -> HSplitContainer:
	return _split


func menu_bar() -> HBoxContainer:
	return _menu_bar


func tabs() -> TabContainer:
	return _tabs


func editor_column() -> Control:
	return _tabs.get_parent() as Control


func current_markdown_path() -> String:
	var path: String = _path_of_tab(_tabs.current_tab)
	return path if is_markdown(path) else ""


func markdown_code_edits() -> Array[CodeEdit]:
	var result: Array[CodeEdit] = []
	for tab: int in _tabs.get_tab_count():
		var editor: ScriptEditorBase = _tabs.get_tab_control(tab) as ScriptEditorBase
		if editor != null and is_markdown(_path_of_tab(tab)) and editor.get_base_editor() is CodeEdit:
			result.append(editor.get_base_editor() as CodeEdit)
	return result


func is_text_file(path: String) -> bool:
	var extensions: String = EditorInterface.get_editor_settings().get_setting(TEXT_FILE_EXTENSIONS_SETTING)
	return is_markdown(path) or extensions.split(",", false).has(path.get_extension().to_lower())


func open_text_file(path: String) -> bool:
	EditorInterface.select_file(path)
	var trees: Array[Node] = EditorInterface.get_file_system_dock().find_children("*", "Tree", true, false)
	if trees.is_empty():
		return false
	var tree: Tree = trees[0] as Tree
	var selected: TreeItem = tree.get_selected()
	if selected == null or str(selected.get_metadata(0)) != path:
		return false
	tree.item_activated.emit()
	return true


static func is_markdown(path: String) -> bool:
	return MARKDOWN_EXTENSIONS.has(path.get_extension().to_lower())


func current_code_edit() -> CodeEdit:
	var current: ScriptEditorBase = _script_editor.get_current_editor()
	if current == null:
		return null
	return current.get_base_editor() as CodeEdit


func _path_of_tab(tab_index: int) -> String:
	if tab_index < 0:
		return ""
	for item: int in _script_list.item_count:
		if _script_list.get_item_metadata(item) == tab_index:
			return _script_list.get_item_tooltip(item)
	return ""


func _first_child_of_type(parent: Node, type_name: String) -> Node:
	for child: Node in parent.get_children():
		if child.is_class(type_name):
			return child
	return null


func _first_descendant_of_type(parent: Node, type_name: String) -> Node:
	var found: Array[Node] = parent.find_children("*", type_name, true, false)
	return found[0] if not found.is_empty() else null
