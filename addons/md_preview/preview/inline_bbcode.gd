@tool
extends RefCounted

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const LINK_META_PREFIX: String = "md-link:"
const HTML_TAG_MAP: Dictionary = {
	"b": "b", "strong": "b",
	"i": "i", "em": "i",
	"u": "u",
	"s": "s", "del": "s", "strike": "s",
	"code": "code", "kbd": "code",
}

static var _html_tag: RegEx = RegEx.create_from_string("^<(/?)([A-Za-z][A-Za-z0-9-]*)[^>]*?(/?)>$")

var _links: PackedStringArray = []
var _code_color: Color
var _code_background: Color
var _link_color: Color
var _muted_color: Color


func _init(code_color: Color, code_background: Color, link_color: Color, muted_color: Color) -> void:
	_code_color = code_color
	_code_background = code_background
	_link_color = link_color
	_muted_color = muted_color


func convert(container: MdNode) -> String:
	_links = []
	return _children(container)


func links() -> PackedStringArray:
	return _links


static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _children(node: MdNode) -> String:
	var parts: PackedStringArray = []
	for child: RefCounted in node.children:
		parts.append(_inline(child as MdNode))
	return "".join(parts)


func _inline(node: MdNode) -> String:
	match node.type:
		MdNode.Type.TEXT:
			return escape(node.literal)
		MdNode.Type.SOFT_BREAK:
			return " "
		MdNode.Type.HARD_BREAK:
			return "\n"
		MdNode.Type.EMPHASIS:
			return "[i]%s[/i]" % _children(node)
		MdNode.Type.STRONG:
			return "[b]%s[/b]" % _children(node)
		MdNode.Type.STRIKETHROUGH:
			return "[s]%s[/s]" % _children(node)
		MdNode.Type.CODE:
			return "[bgcolor=#%s][color=#%s][code]%s[/code][/color][/bgcolor]" % [_code_background.to_html(), _code_color.to_html(), escape(node.literal)]
		MdNode.Type.LINK:
			_links.append(node.destination)
			return "[url=%s%d][color=#%s]%s[/color][/url]" % [LINK_META_PREFIX, _links.size() - 1, _link_color.to_html(), _children(node)]
		MdNode.Type.IMAGE:
			_links.append(node.destination)
			return "[url=%s%d][color=#%s]🖼 %s[/color][/url]" % [LINK_META_PREFIX, _links.size() - 1, _link_color.to_html(), escape(node.plain_text())]
		MdNode.Type.HTML_INLINE:
			return _html(node.literal)
	return _children(node)


func _html(tag: String) -> String:
	var found: RegExMatch = _html_tag.search(tag)
	if found != null:
		var name: String = found.get_string(2).to_lower()
		if name == "br":
			return "\n"
		if HTML_TAG_MAP.has(name):
			return "[%s%s]" % ["/" if found.get_string(1) == "/" else "", HTML_TAG_MAP[name]]
	if tag.begins_with("<!--"):
		return ""
	return "[color=#%s]%s[/color]" % [_muted_color.to_html(), escape(tag)]
