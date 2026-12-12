@tool
extends RefCounted

const HEADING_SCALES: Array[float] = [1.0, 1.75, 1.45, 1.25, 1.1, 1.0, 0.9]
const FALLBACK_TEXT_SIZE: int = 16
const FALLBACK_SOURCE_SIZE: int = 15
const BULLETS: PackedStringArray = ["•", "◦", "▪"]

var regular_font: Font
var bold_font: Font
var italic_font: Font
var mono_font: Font
var text_size: int = FALLBACK_TEXT_SIZE
var mono_size: int = FALLBACK_SOURCE_SIZE
var text_color: Color = Color(0.85, 0.85, 0.85)
var heading_color: Color = Color.WHITE
var muted_color: Color = Color(0.6, 0.6, 0.6)
var link_color: Color = Color(0.45, 0.7, 1.0)
var code_color: Color = Color(0.85, 0.85, 0.85)
var code_background: Color = Color(0.1, 0.1, 0.1)
var border_color: Color = Color(0.4, 0.4, 0.4)
var quote_bar_color: Color = Color(0.4, 0.4, 0.4)
var table_header_background: Color = Color(0.2, 0.2, 0.2)
var checked_icon: Texture2D
var unchecked_icon: Texture2D
var scale: float = 1.0
var block_spacing: int = 12
var list_spacing: int = 4
var indent: int = 20
var padding: int = 8
var corner_radius: int = 4
var quote_bar_width: int = 3


func heading_size(level: int) -> int:
	return roundi(text_size * HEADING_SCALES[clampi(level, 1, HEADING_SCALES.size() - 1)])


func bullet(depth: int) -> String:
	return BULLETS[depth % BULLETS.size()]


func scaled(value: int) -> int:
	return roundi(value * scale)


func read_theme(theme: Theme, editor_scale: float) -> void:
	scale = editor_scale
	regular_font = _font(theme, "doc", "main")
	bold_font = _font(theme, "doc_bold", "bold")
	italic_font = _font(theme, "doc_italic", "italic")
	mono_font = _font(theme, "doc_source", "source")
	text_size = _font_size(theme, "doc_size", "main_size", FALLBACK_TEXT_SIZE)
	mono_size = _font_size(theme, "doc_source_size", "source_size", FALLBACK_SOURCE_SIZE)
	text_color = _color(theme, "text_color", "EditorHelp", text_color)
	heading_color = _color(theme, "headline_color", "EditorHelp", heading_color)
	link_color = _color(theme, "title_color", "EditorHelp", _color(theme, "accent_color", "Editor", link_color))
	code_color = _color(theme, "code_color", "EditorHelp", code_color)
	code_background = _color(theme, "code_bg_color", "EditorHelp", code_background)
	muted_color = _color(theme, "font_readonly_color", "Editor", muted_color)
	border_color = _color(theme, "contrast_color_1", "Editor", border_color)
	quote_bar_color = border_color
	table_header_background = _color(theme, "kbd_bg_color", "EditorHelp", code_background)
	checked_icon = theme.get_icon("GuiChecked", "EditorIcons") if theme.has_icon("GuiChecked", "EditorIcons") else null
	unchecked_icon = theme.get_icon("GuiUnchecked", "EditorIcons") if theme.has_icon("GuiUnchecked", "EditorIcons") else null
	block_spacing = scaled(block_spacing)
	list_spacing = scaled(list_spacing)
	indent = scaled(indent)
	padding = scaled(padding)
	corner_radius = scaled(corner_radius)
	quote_bar_width = maxi(1, scaled(quote_bar_width))


func _font(theme: Theme, name: StringName, fallback: StringName) -> Font:
	if theme.has_font(name, "EditorFonts"):
		return theme.get_font(name, "EditorFonts")
	if theme.has_font(fallback, "EditorFonts"):
		return theme.get_font(fallback, "EditorFonts")
	return ThemeDB.fallback_font


func _font_size(theme: Theme, name: StringName, fallback: StringName, default_size: int) -> int:
	if theme.has_font_size(name, "EditorFonts"):
		return theme.get_font_size(name, "EditorFonts")
	if theme.has_font_size(fallback, "EditorFonts"):
		return theme.get_font_size(fallback, "EditorFonts")
	return default_size


func _color(theme: Theme, name: StringName, type: StringName, default_color: Color) -> Color:
	return theme.get_color(name, type) if theme.has_color(name, type) else default_color
