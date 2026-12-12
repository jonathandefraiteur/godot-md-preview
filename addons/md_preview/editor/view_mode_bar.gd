@tool
extends HBoxContainer

signal mode_changed(mode: Mode, stacked: bool)

enum Mode { SOURCE, SPLIT, PREVIEW }

const BAR_NAME: StringName = &"MarkdownPreviewModes"
const ICON_SOURCE: StringName = &"TextFile"
const ICON_SIDE_BY_SIDE: StringName = &"HSplitContainer"
const ICON_STACKED: StringName = &"VSplitContainer"
const ICON_PREVIEW: StringName = &"GuiVisibilityVisible"

var mode: Mode = Mode.SPLIT
var stacked: bool = false
var _buttons: Dictionary = {}
var _icons: Theme


func _init() -> void:
	name = BAR_NAME
	for button_mode: Mode in [Mode.SOURCE, Mode.SPLIT, Mode.PREVIEW]:
		var button: Button = Button.new()
		button.flat = true
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_pressed.bind(button_mode))
		add_child(button)
		_buttons[button_mode] = button


func set_icons(theme: Theme) -> void:
	_icons = theme
	_refresh()


func select(new_mode: Mode, new_stacked: bool) -> void:
	mode = new_mode
	stacked = new_stacked
	_refresh()
	mode_changed.emit(mode, stacked)


func button(button_mode: Mode) -> Button:
	return _buttons[button_mode]


func _on_pressed(button_mode: Mode) -> void:
	if button_mode == Mode.SPLIT and mode == Mode.SPLIT:
		select(Mode.SPLIT, not stacked)
	else:
		select(button_mode, stacked)


func _refresh() -> void:
	for button_mode: Mode in _buttons:
		(_buttons[button_mode] as Button).set_pressed_no_signal(button_mode == mode)
	_set_button(Mode.SOURCE, ICON_SOURCE, "Source only")
	if stacked:
		_set_button(Mode.SPLIT, ICON_STACKED, "Source above the preview. Click again to put them side by side.")
	else:
		_set_button(Mode.SPLIT, ICON_SIDE_BY_SIDE, "Source beside the preview. Click again to stack them.")
	_set_button(Mode.PREVIEW, ICON_PREVIEW, "Preview only")


func _set_button(button_mode: Mode, icon: StringName, tooltip: String) -> void:
	var target: Button = _buttons[button_mode]
	target.tooltip_text = tooltip
	if _icons != null and _icons.has_icon(icon, "EditorIcons"):
		target.icon = _icons.get_icon(icon, "EditorIcons")
		target.text = ""
	else:
		target.text = tooltip.get_slice(".", 0)
