@tool
extends VBoxContainer

const PANEL_NAME: StringName = &"MarkdownPreviewPanel"

@export_range(120, 2000, 10) var minimum_width: int = 320

var _title: Label
var _body: RichTextLabel


func _init() -> void:
	name = PANEL_NAME
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = Label.new()
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_title)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_body = RichTextLabel.new()
	_body.fit_content = true
	_body.selection_enabled = true
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)


func _ready() -> void:
	custom_minimum_size.x = minimum_width


func show_document(path: String, text: String) -> void:
	_title.text = path
	_title.tooltip_text = path
	_body.text = text


func displayed_text() -> String:
	return _body.text
