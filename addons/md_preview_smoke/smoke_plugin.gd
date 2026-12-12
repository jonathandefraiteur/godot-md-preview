@tool
extends EditorPlugin

const MARKDOWN_FILE: String = "sample.md"
const TEXT_FILE: String = "notes.txt"
const DIAGRAM_FILE: String = "diagrams.md"
const FEATURES_FILE: String = "features.md"
const FEATURES_BLOCKS: int = 22
const DIAGRAM_COUNT: int = 22
const DIAGRAM_TIMEOUT_SECONDS: float = 60.0
const STATUS_PENDING: int = 0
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
	await _open(file_name if not file_name.is_empty() else FEATURES_FILE)
	var deadline: int = Time.get_ticks_msec() + int(DIAGRAM_TIMEOUT_SECONDS * 1000.0)
	while panel != null and panel.call("diagram_count", STATUS_PENDING) > 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	var anchor: String = OS.get_environment("MD_PREVIEW_SCREENSHOT_ANCHOR")
	if panel != null and not anchor.is_empty():
		await get_tree().process_frame
		panel.call("scroll_to_anchor", anchor)
	await get_tree().create_timer(STARTUP_SECONDS).timeout
	EditorInterface.get_base_control().get_viewport().get_texture().get_image().save_png(output)
	for path: String in _opened_paths:
		EditorInterface.get_script_editor().close_file(path)
	get_tree().quit()


func _run() -> void:
	await get_tree().create_timer(STARTUP_SECONDS).timeout
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	var panel: Control = script_editor.find_child("MarkdownPreviewPanel", true, false) as Control
	var toggle: Button = script_editor.find_child("MarkdownPreviewToggle", true, false) as Button
	_check(panel != null, "the preview panel is added to the script editor")
	_check(toggle != null, "the preview toggle is added to the script editor menu")
	if panel == null or toggle == null:
		_finish()
		return
	await _open(TEXT_FILE)
	_check(not panel.visible, "the panel is hidden while a non-Markdown file is open")

	await _open(MARKDOWN_FILE)
	_check(panel.visible, "the panel shows when a Markdown file is open")
	_check(toggle.visible, "the toggle shows when a Markdown file is open")
	_check(panel.call("displayed_text").contains("Hello"), "the panel displays the file content")

	var code_edit: CodeEdit = script_editor.get_current_editor().get_base_editor() as CodeEdit
	code_edit.set_caret_line(code_edit.get_line_count() - 1)
	code_edit.insert_text_at_caret(ADDED_LINE)
	await get_tree().create_timer(EDIT_WAIT_SECONDS).timeout
	_check(panel.call("displayed_text").contains("Smoke edit."), "the panel follows unsaved edits")

	toggle.button_pressed = false
	_check(not panel.visible, "the toggle hides the panel")
	toggle.button_pressed = true
	_check(panel.visible, "the toggle shows the panel again")

	await _open(TEXT_FILE)
	_check(not panel.visible, "the panel hides for a non-Markdown file")
	_check(not toggle.visible, "the toggle hides for a non-Markdown file")

	await _open(MARKDOWN_FILE)
	_check(panel.visible, "the panel comes back when switching to the Markdown file")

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
