@tool
extends EditorPlugin

const MARKDOWN_FILE: String = "sample.md"
const TEXT_FILE: String = "notes.txt"
const DIAGRAM_FILE: String = "diagrams.md"
const FEATURES_FILE: String = "features.md"
const FEATURES_BLOCKS: int = 22
const DIAGRAM_COUNT: int = 22
const DIAGRAM_TIMEOUT_SECONDS: float = 60.0
const MODE_SOURCE: int = 0
const MODE_SPLIT: int = 1
const MODE_PREVIEW: int = 2
const STATUS_PENDING: int = 0
const SCREENSHOT_RATIO: Vector2 = Vector2(16, 9)
const SCREENSHOT_MODES: Dictionary = {"source": 0, "split": 1, "stacked": 1, "preview": 2}
const STATUS_READY: int = 1
const STATUS_FAILED: int = 2
const STARTUP_SECONDS: float = 2.0
const EDIT_WAIT_SECONDS: float = 0.6
const ADDED_LINE: String = "\nSmoke edit."

var _failures: PackedStringArray = []
var _checks: int = 0
var _opened_paths: PackedStringArray = []


func _enter_tree() -> void:
	if not OS.get_environment("MD_PREVIEW_SCREENSHOT").is_empty():
		_screenshot.call_deferred(OS.get_environment("MD_PREVIEW_SCREENSHOT"), OS.get_environment("MD_PREVIEW_SCREENSHOT_FILE"))
	elif OS.get_environment("MD_PREVIEW_SMOKE") == "1":
		_run.call_deferred()


func _screenshot(output: String, file_name: String) -> void:
	await get_tree().create_timer(STARTUP_SECONDS).timeout
	var panel: Control = EditorInterface.get_script_editor().find_child("MarkdownPreviewPanel", true, false) as Control
	EditorInterface.set_main_screen_editor("Script")
	var modes: Control = EditorInterface.get_script_editor().find_child("MarkdownPreviewModes", true, false) as Control
	var mode_name: String = OS.get_environment("MD_PREVIEW_SCREENSHOT_MODE")
	if modes != null:
		modes.call("select", SCREENSHOT_MODES.get(mode_name, MODE_SPLIT), mode_name == "stacked")
	await _open(file_name if not file_name.is_empty() else FEATURES_FILE)
	var deadline: int = Time.get_ticks_msec() + int(DIAGRAM_TIMEOUT_SECONDS * 1000.0)
	while panel != null and panel.call("diagram_count", STATUS_PENDING) > 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var anchor: String = OS.get_environment("MD_PREVIEW_SCREENSHOT_ANCHOR")
	if panel != null and not anchor.is_empty():
		await get_tree().process_frame
		panel.call("scroll_to_anchor", anchor)
	await get_tree().create_timer(STARTUP_SECONDS).timeout
	var image: Image = EditorInterface.get_base_control().get_viewport().get_texture().get_image()
	var height: int = mini(image.get_height(), int(image.get_width() * SCREENSHOT_RATIO.y / SCREENSHOT_RATIO.x))
	image.get_region(Rect2i(0, 0, image.get_width(), height)).save_png(output)
	for path: String in _opened_paths:
		EditorInterface.get_script_editor().close_file(path)
	get_tree().quit()


func _run() -> void:
	await get_tree().create_timer(STARTUP_SECONDS).timeout
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	var panel: Control = script_editor.find_child("MarkdownPreviewPanel", true, false) as Control
	var modes: Control = script_editor.find_child("MarkdownPreviewModes", true, false) as Control
	_check(panel != null, "the preview panel is added to the script editor")
	_check(modes != null, "the view mode buttons are added to the script editor menu")
	if panel == null or modes == null:
		_finish()
		return
	var tabs: Control = script_editor.find_children("*", "TabContainer", true, false).filter(func(node: Node) -> bool: return node.get_parent().get_parent() is SplitContainer).front()
	var column: Control = tabs.get_parent() as Control
	var split: Control = column.get_parent() as Control
	modes.call("select", MODE_SPLIT, false)
	await _open(TEXT_FILE)
	_check(not panel.visible, "the panel is hidden while a non-Markdown file is open")
	_check(not modes.visible, "the view mode buttons are hidden for a non-Markdown file")

	await _open(MARKDOWN_FILE)
	_check(panel.visible and modes.visible, "the panel and the view mode buttons show for a Markdown file")
	_check(panel.call("displayed_text").contains("Hello"), "the panel displays the file content")

	var code_edit: CodeEdit = script_editor.get_current_editor().get_base_editor() as CodeEdit
	code_edit.set_caret_line(code_edit.get_line_count() - 1)
	code_edit.insert_text_at_caret(ADDED_LINE)
	await get_tree().create_timer(EDIT_WAIT_SECONDS).timeout
	_check(panel.call("displayed_text").contains("Smoke edit."), "the panel follows unsaved edits")

	(modes.call("button", MODE_SOURCE) as Button).pressed.emit()
	_check(not panel.visible and column.visible, "source mode shows only the source")
	(modes.call("button", MODE_PREVIEW) as Button).pressed.emit()
	_check(panel.visible and not column.visible, "preview mode shows only the preview")
	(modes.call("button", MODE_SPLIT) as Button).pressed.emit()
	_check(panel.visible and column.visible and panel.get_parent() == split, "split mode shows the preview beside the source")
	(modes.call("button", MODE_SPLIT) as Button).pressed.emit()
	_check(panel.visible and column.visible and panel.get_parent() == column and panel.get_index() > tabs.get_index(), "clicking split again stacks the preview below the source")
	(modes.call("button", MODE_SPLIT) as Button).pressed.emit()
	_check(panel.get_parent() == split, "clicking split a third time puts them side by side again")

	(modes.call("button", MODE_PREVIEW) as Button).pressed.emit()
	await _open(TEXT_FILE)
	_check(column.visible and not panel.visible, "the source comes back for a non-Markdown file in preview mode")
	await _open(MARKDOWN_FILE)
	_check(not column.visible and panel.visible, "preview mode is kept when coming back to the Markdown file")
	modes.call("select", MODE_SPLIT, false)
	_check(panel.visible and column.visible, "the panel comes back in split mode")

	await _open(DIAGRAM_FILE)
	var deadline: int = Time.get_ticks_msec() + int(DIAGRAM_TIMEOUT_SECONDS * 1000.0)
	while panel.call("diagram_count", STATUS_PENDING) > 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var diagram_path: String = "res://samples/" + DIAGRAM_FILE
	var before_save: String = FileAccess.get_file_as_string(diagram_path)
	script_editor.close_file("res://samples/" + MARKDOWN_FILE)
	script_editor.save_all_scripts()
	_check(FileAccess.get_file_as_string(diagram_path) == before_save, "saving keeps the spaces of Markdown files")
	_check(panel.call("diagram_count", STATUS_READY) == DIAGRAM_COUNT, "every Mermaid diagram type renders in the panel (%d ready, %d failed)" % [panel.call("diagram_count", STATUS_READY), panel.call("diagram_count", STATUS_FAILED)])

	await _open(FEATURES_FILE)
	var features_path: String = "res://samples/" + FEATURES_FILE
	var features_before: String = FileAccess.get_file_as_string(features_path)
	script_editor.save_all_scripts()
	_check(FileAccess.get_file_as_string(features_path) == features_before, "saving keeps tab-indented code blocks of Markdown files")
	_check(panel.call("block_count") == FEATURES_BLOCKS, "every block of the features sample is rendered (%d)" % panel.call("block_count"))
	_check(panel.call("scroll_to_anchor", "tables"), "a heading anchor scrolls the preview")
	panel.call("activate_link", DIAGRAM_FILE)
	for frame: int in 5:
		await get_tree().process_frame
	_check(panel.call("current_path") == diagram_path, "a link to another Markdown file opens it")
	_finish()


func _open(file_name: String) -> void:
	var tree: Tree = EditorInterface.get_file_system_dock().find_children("*", "Tree", true, false)[0] as Tree
	var item: TreeItem = _find_item(tree.get_root(), file_name)
	if item == null:
		_check(false, "the file system dock lists %s" % file_name)
		return
	var parent: TreeItem = item.get_parent()
	while parent != null:
		parent.collapsed = false
		parent = parent.get_parent()
	item.select(0)
	tree.item_activated.emit()
	var path: String = str(item.get_metadata(0))
	if not _opened_paths.has(path):
		_opened_paths.append(path)
	for frame: int in 3:
		await get_tree().process_frame


func _find_item(item: TreeItem, text: String) -> TreeItem:
	if item == null:
		return null
	if item.get_text(0) == text:
		return item
	for child: TreeItem in item.get_children():
		var found: TreeItem = _find_item(child, text)
		if found != null:
			return found
	return null


func _check(condition: bool, description: String) -> void:
	_checks += 1
	print("%s %s" % ["PASS" if condition else "FAIL", description])
	if not condition:
		_failures.append(description)


func _finish() -> void:
	for path: String in _opened_paths:
		EditorInterface.get_script_editor().close_file(path)
	print("Smoke test: %d checks, %d failed" % [_checks, _failures.size()])
	get_tree().quit(1 if not _failures.is_empty() else 0)
