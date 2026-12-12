extends RefCounted

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const URL_SAFE: String = ";/?:@&=+$,-_.!~*'()#"
const ALIGNMENT_NAMES: Dictionary = {
	MdNode.Alignment.LEFT: "left",
	MdNode.Alignment.CENTER: "center",
	MdNode.Alignment.RIGHT: "right",
}

static var _percent_escape: RegEx = RegEx.create_from_string("^%[0-9a-fA-F]{2}")

var _output: String = ""


func render(document: MdNode) -> String:
	_output = ""
	_render_children(document, [] as Array[MdNode])
	return _output


func _cr() -> void:
	if not _output.is_empty() and not _output.ends_with("\n"):
		_output += "\n"


func _render_children(node: MdNode, ancestors: Array[MdNode]) -> void:
	var path: Array[MdNode] = ancestors.duplicate()
	path.append(node)
	for child: RefCounted in node.children:
		_render(child as MdNode, path)


func _render(node: MdNode, ancestors: Array[MdNode]) -> void:
	match node.type:
		MdNode.Type.PARAGRAPH:
			var grandparent: MdNode = ancestors[ancestors.size() - 2] if ancestors.size() >= 2 else null
			if grandparent != null and grandparent.type == MdNode.Type.LIST and grandparent.tight:
				_render_children(node, ancestors)
				return
			_cr()
			_output += "<p>"
			_render_children(node, ancestors)
			_output += "</p>"
			_cr()
		MdNode.Type.HEADING:
			_cr()
			_output += "<h%d>" % node.level
			_render_children(node, ancestors)
			_output += "</h%d>" % node.level
			_cr()
		MdNode.Type.BLOCK_QUOTE:
			_cr()
			_output += "<blockquote>"
			_cr()
			_render_children(node, ancestors)
			_cr()
			_output += "</blockquote>"
			_cr()
		MdNode.Type.LIST:
			var tag: String = "ol" if node.ordered else "ul"
			_cr()
			_output += "<%s%s>" % [tag, " start=\"%d\"" % node.start if node.ordered and node.start != 1 else ""]
			_cr()
			_render_children(node, ancestors)
			_cr()
			_output += "</%s>" % tag
			_cr()
		MdNode.Type.ITEM:
			_output += "<li>"
			if node.task != MdNode.Task.NONE:
				_output += "<input %sdisabled=\"\" type=\"checkbox\"> " % ("checked=\"\" " if node.task == MdNode.Task.CHECKED else "")
			_render_children(node, ancestors)
			_output += "</li>"
			_cr()
		MdNode.Type.CODE_BLOCK:
			var language: String = node.info.split(" ", false)[0] if not node.info.strip_edges().is_empty() else ""
			_cr()
			_output += "<pre><code%s>%s</code></pre>" % [" class=\"language-%s\"" % _escape(language) if not language.is_empty() else "", _escape(node.literal)]
			_cr()
		MdNode.Type.HTML_BLOCK:
			_cr()
			_output += node.literal
			_cr()
		MdNode.Type.THEMATIC_BREAK:
			_cr()
			_output += "<hr />"
			_cr()
		MdNode.Type.TABLE:
			_render_table(node, ancestors)
		MdNode.Type.TEXT:
			_output += _escape(node.literal)
		MdNode.Type.SOFT_BREAK:
			_output += "\n"
		MdNode.Type.HARD_BREAK:
			_output += "<br />\n"
		MdNode.Type.EMPHASIS:
			_wrap("em", node, ancestors)
		MdNode.Type.STRONG:
			_wrap("strong", node, ancestors)
		MdNode.Type.STRIKETHROUGH:
			_wrap("del", node, ancestors)
		MdNode.Type.CODE:
			_output += "<code>%s</code>" % _escape(node.literal)
		MdNode.Type.HTML_INLINE:
			_output += node.literal
		MdNode.Type.LINK:
			_output += "<a href=\"%s\"%s>" % [_escape(normalize_url(node.destination)), " title=\"%s\"" % _escape(node.title) if not node.title.is_empty() else ""]
			_render_children(node, ancestors)
			_output += "</a>"
		MdNode.Type.IMAGE:
			_output += "<img src=\"%s\" alt=\"%s\"%s />" % [_escape(normalize_url(node.destination)), _escape(node.plain_text()), " title=\"%s\"" % _escape(node.title) if not node.title.is_empty() else ""]


func _wrap(tag: String, node: MdNode, ancestors: Array[MdNode]) -> void:
	_output += "<%s>" % tag
	_render_children(node, ancestors)
	_output += "</%s>" % tag


func _render_table(table: MdNode, ancestors: Array[MdNode]) -> void:
	_cr()
	_output += "<table>\n"
	var in_body: bool = false
	for child: RefCounted in table.children:
		var row: MdNode = child as MdNode
		if row.header:
			_output += "<thead>\n"
		elif not in_body:
			_output += "<tbody>\n"
			in_body = true
		_output += "<tr>\n"
		for column: int in row.children.size():
			var tag: String = "th" if row.header else "td"
			var alignment: String = ALIGNMENT_NAMES.get(table.alignments[column], "")
			_output += "<%s%s>" % [tag, " align=\"%s\"" % alignment if not alignment.is_empty() else ""]
			_render_children(row.children[column] as MdNode, ancestors)
			_output += "</%s>\n" % tag
		_output += "</tr>\n"
		if row.header:
			_output += "</thead>\n"
	if in_body:
		_output += "</tbody>\n"
	_output += "</table>\n"


static func normalize_url(url: String) -> String:
	var result: String = ""
	var index: int = 0
	while index < url.length():
		var character: String = url[index]
		if character == "%" and _percent_escape.search(url.substr(index, 3)) != null:
			result += url.substr(index, 3)
			index += 3
			continue
		if _is_url_safe(character):
			result += character
		else:
			for byte: int in character.to_utf8_buffer():
				result += "%%%02X" % byte
		index += 1
	return result


static func _is_url_safe(character: String) -> bool:
	var code: int = character.unicode_at(0)
	var alphanumeric: bool = (code >= 0x30 and code <= 0x39) or (code >= 0x41 and code <= 0x5A) or (code >= 0x61 and code <= 0x7A)
	return alphanumeric or URL_SAFE.contains(character)


static func _escape(text: String) -> String:
	return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;")
