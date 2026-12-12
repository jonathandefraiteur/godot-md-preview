@tool
extends RefCounted

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const MdText := preload("res://addons/md_preview/markdown/md_text.gd")

const TAG_NAME: String = "[A-Za-z][A-Za-z0-9-]*"
const ATTRIBUTE_NAME: String = "[a-zA-Z_:][a-zA-Z0-9:._-]*"
const ATTRIBUTE_VALUE: String = "(?:[^\"'=<>`\\x00-\\x20]+|'[^']*'|\"[^\"]*\")"
const ATTRIBUTE: String = "(?:\\s+" + ATTRIBUTE_NAME + "(?:\\s*=\\s*" + ATTRIBUTE_VALUE + ")?)"
const OPEN_TAG: String = "<" + TAG_NAME + ATTRIBUTE + "*\\s*/?>"
const CLOSE_TAG: String = "</" + TAG_NAME + "\\s*[>]"
const HTML_COMMENT: String = "<!-->|<!--->|<!--[\\s\\S]*?-->"
const PROCESSING_INSTRUCTION: String = "[<][?][\\s\\S]*?[?][>]"
const DECLARATION: String = "<![A-Za-z]+[^>]*>"
const CDATA: String = "<!\\[CDATA\\[[\\s\\S]*?\\]\\]>"
const HTML_TAG: String = "(?:" + OPEN_TAG + "|" + CLOSE_TAG + "|" + HTML_COMMENT + "|" + PROCESSING_INSTRUCTION + "|" + DECLARATION + "|" + CDATA + ")"
const ESCAPED_CHAR: String = "\\\\" + MdText.ESCAPABLE
const WHITESPACE_CLASS: String = "[\\t\\n\\x{0B}\\x{0C}\\r \\x{A0}\\x{1680}\\x{2000}-\\x{200A}\\x{202F}\\x{205F}\\x{3000}]"
const MAX_LABEL_LENGTH: int = 1001
const OPENERS_BOTTOM_SLOTS: int = 15

static var _html_tag: RegEx = _anchored(HTML_TAG, true)
static var _entity_here: RegEx = _anchored(MdText.ENTITY, false)
static var _escapable: RegEx = _anchored(MdText.ESCAPABLE, false)
static var _ticks_here: RegEx = _anchored("`+", false)
static var _ticks: RegEx = RegEx.create_from_string("`+")
static var _email_autolink: RegEx = _anchored("<([a-zA-Z0-9.!#$%&'*+\\/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*)>", false)
static var _autolink: RegEx = _anchored("<[A-Za-z][A-Za-z0-9.+-]{1,31}:[^<>\\x00-\\x20]*>", false)
static var _spaces_and_newline: RegEx = _anchored(" *(?:\\n *)?", false)
static var _whitespace_char: RegEx = RegEx.create_from_string("^[ \\t\\n\\x{0B}\\x{0C}\\r]$")
static var _unicode_whitespace: RegEx = RegEx.create_from_string("^" + WHITESPACE_CLASS + "$")
static var _punctuation: RegEx = RegEx.create_from_string("^[\\p{P}\\p{S}]$")
static var _link_title: RegEx = _anchored("(?:\"(?:" + ESCAPED_CHAR + "|\\\\[^\\\\]|[^\\\\\"\\x00])*\"|'(?:" + ESCAPED_CHAR + "|\\\\[^\\\\]|[^\\\\'\\x00])*'|\\((?:" + ESCAPED_CHAR + "|\\\\[^\\\\]|[^\\\\()\\x00])*\\))", false)
static var _link_destination_braces: RegEx = _anchored("<(?:[^<>\\n\\\\\\x00]|\\\\.)*>", false)
static var _link_label: RegEx = _anchored("\\[(?:[^\\\\\\[\\]]|\\\\.){0,1000}\\]", false, true)
static var _space_at_end_of_line: RegEx = _anchored(" *(?:\\n|$)", false)
static var _main_text: RegEx = _anchored("[^\\n`\\[\\]\\\\!<&*_~'\"]+", false)
static var _initial_spaces: RegEx = _anchored(" *", false)
static var _final_spaces: RegEx = RegEx.create_from_string(" *$")
static var _not_space: RegEx = RegEx.create_from_string("[^ ]")

var _subject: String = ""
var _pos: int = 0
var _delimiters: Dictionary = {}
var _brackets: Dictionary = {}
var _references: Dictionary = {}
var _parents: Dictionary = {}
var _created_links: Array[Dictionary] = []


func _init(references: Dictionary) -> void:
	_references = references


func parse(block: MdNode, content: String) -> void:
	_subject = content.strip_edges()
	_pos = 0
	_delimiters = {}
	_brackets = {}
	_parents = {}
	while _parse_one(block):
		pass
	_process_emphasis({})
	_merge_text(block)
	_parents = {}
	for created: Dictionary in _created_links:
		created.clear()
	_created_links.clear()


func parse_reference(content: String) -> int:
	_subject = content
	_pos = 0
	var label_length: int = _parse_link_label()
	if label_length == 0:
		return 0
	var raw_label: String = _subject.substr(0, label_length)
	if _peek() != ":":
		_pos = 0
		return 0
	_pos += 1
	_skip_spaces_and_newline()
	var destination: Variant = _parse_link_destination()
	if destination == null:
		_pos = 0
		return 0
	var before_title: int = _pos
	_skip_spaces_and_newline()
	var title: Variant = null
	if _pos != before_title:
		title = _parse_link_title()
	if title == null:
		_pos = before_title
	var at_line_end: bool = true
	if _match(_space_at_end_of_line) == null:
		if title == null:
			at_line_end = false
		else:
			title = null
			_pos = before_title
			at_line_end = _match(_space_at_end_of_line) != null
	if not at_line_end:
		_pos = 0
		return 0
	var label: String = MdText.normalize_label(raw_label)
	if label.is_empty():
		_pos = 0
		return 0
	if not _references.has(label):
		_references[label] = {"destination": destination, "title": title if title != null else ""}
	return _pos


static func _anchored(pattern: String, ignore_case: bool, dot_all: bool = false) -> RegEx:
	var flags: String = ("i" if ignore_case else "") + ("s" if dot_all else "")
	return RegEx.create_from_string(("(?" + flags + ")" if not flags.is_empty() else "") + "\\G(?:" + pattern + ")")


func _peek(offset: int = 0) -> String:
	var index: int = _pos + offset
	return _subject[index] if index < _subject.length() else ""


func _match(regex: RegEx) -> Variant:
	var found: RegExMatch = regex.search(_subject, _pos)
	if found == null:
		return null
	_pos = found.get_end()
	return found.get_string()


func _skip_spaces_and_newline() -> void:
	_match(_spaces_and_newline)


func _parse_one(block: MdNode) -> bool:
	var character: String = _peek()
	if character.is_empty():
		return false
	var handled: bool = false
	match character:
		"\n":
			handled = _parse_newline(block)
		"\\":
			handled = _parse_backslash(block)
		"`":
			handled = _parse_backticks(block)
		"*", "_", "~":
			handled = _handle_delimiter(character, block)
		"[":
			handled = _parse_open_bracket(block)
		"!":
			handled = _parse_bang(block)
		"]":
			handled = _parse_close_bracket(block)
		"<":
			handled = _parse_autolink(block) or _parse_html_tag(block)
		"&":
			handled = _parse_entity(block)
		_:
			handled = _parse_string(block)
	if not handled:
		_pos += 1
		_append(block, _text(character))
	return true


func _text(content: String) -> MdNode:
	var node: MdNode = MdNode.new(MdNode.Type.TEXT)
	node.literal = content
	return node


func _append(parent: MdNode, child: MdNode) -> void:
	parent.append(child)
	_parents[child.get_instance_id()] = parent


func _unlink(node: MdNode) -> void:
	var parent: MdNode = _parents.get(node.get_instance_id(), null)
	if parent != null:
		parent.children.erase(node)
		_parents.erase(node.get_instance_id())


func _insert_after(reference: MdNode, node: MdNode) -> void:
	var parent: MdNode = _parents[reference.get_instance_id()]
	parent.children.insert(parent.children.find(reference) + 1, node)
	_parents[node.get_instance_id()] = parent


func _following_siblings(node: MdNode) -> Array[MdNode]:
	var result: Array[MdNode] = []
	var parent: MdNode = _parents[node.get_instance_id()]
	var index: int = parent.children.find(node)
	for sibling: RefCounted in parent.children.slice(index + 1):
		result.append(sibling as MdNode)
	return result


func _parse_newline(block: MdNode) -> bool:
	_pos += 1
	var last: MdNode = block.last_child() as MdNode
	if last != null and last.type == MdNode.Type.TEXT and last.literal.ends_with(" "):
		var hard: bool = last.literal.ends_with("  ")
		last.literal = _final_spaces.sub(last.literal, "")
		_append(block, MdNode.new(MdNode.Type.HARD_BREAK if hard else MdNode.Type.SOFT_BREAK))
	else:
		_append(block, MdNode.new(MdNode.Type.SOFT_BREAK))
	_match(_initial_spaces)
	return true


func _parse_backslash(block: MdNode) -> bool:
	_pos += 1
	if _peek() == "\n":
		_pos += 1
		_append(block, MdNode.new(MdNode.Type.HARD_BREAK))
	elif _escapable.search(_subject, _pos) != null:
		_append(block, _text(_peek()))
		_pos += 1
	else:
		_append(block, _text("\\"))
	return true


func _parse_backticks(block: MdNode) -> bool:
	var ticks: Variant = _match(_ticks_here)
	if ticks == null:
		return false
	var after_open: int = _pos
	while true:
		var found: RegExMatch = _ticks.search(_subject, _pos)
		if found == null:
			break
		_pos = found.get_end()
		if found.get_string() == ticks:
			var contents: String = _subject.substr(after_open, found.get_start() - after_open).replace("\n", " ")
			var node: MdNode = MdNode.new(MdNode.Type.CODE)
			if contents.length() > 2 and _not_space.search(contents) != null and contents.begins_with(" ") and contents.ends_with(" "):
				node.literal = contents.substr(1, contents.length() - 2)
			else:
				node.literal = contents
			_append(block, node)
			return true
	_pos = after_open
	_append(block, _text(ticks))
	return true


func _scan_delimiters(character: String) -> Dictionary:
	var start: int = _pos
	var count: int = 0
	while _peek(count) == character:
		count += 1
	if count == 0:
		return {}
	var before: String = _subject[start - 1] if start > 0 else "\n"
	var after: String = _peek(count) if not _peek(count).is_empty() else "\n"
	var after_whitespace: bool = _unicode_whitespace.search(after) != null
	var after_punctuation: bool = _punctuation.search(after) != null
	var before_whitespace: bool = _unicode_whitespace.search(before) != null
	var before_punctuation: bool = _punctuation.search(before) != null
	var left_flanking: bool = not after_whitespace and (not after_punctuation or before_whitespace or before_punctuation)
	var right_flanking: bool = not before_whitespace and (not before_punctuation or after_whitespace or after_punctuation)
	var can_open: bool = left_flanking
	var can_close: bool = right_flanking
	if character == "_":
		can_open = left_flanking and (not right_flanking or before_punctuation)
		can_close = right_flanking and (not left_flanking or after_punctuation)
	return {"count": count, "can_open": can_open, "can_close": can_close}


func _handle_delimiter(character: String, block: MdNode) -> bool:
	var scan: Dictionary = _scan_delimiters(character)
	if scan.is_empty():
		return false
	var count: int = scan["count"]
	if character == "~" and count > 2:
		_pos += count
		_append(block, _text(character.repeat(count)))
		return true
	var node: MdNode = _text(character.repeat(count))
	_pos += count
	_append(block, node)
	var delimiter: Dictionary = {
		"character": character,
		"count": count,
		"original_count": count,
		"node": node,
		"previous": _delimiters,
		"next": {},
		"can_open": scan["can_open"],
		"can_close": scan["can_close"],
	}
	if not _delimiters.is_empty():
		_delimiters["next"] = delimiter
	_delimiters = delimiter
	_created_links.append(delimiter)
	return true


func _remove_delimiter(delimiter: Dictionary) -> void:
	var previous: Dictionary = delimiter["previous"]
	var next: Dictionary = delimiter["next"]
	if not previous.is_empty():
		previous["next"] = next
	if next.is_empty():
		_delimiters = previous
	else:
		next["previous"] = previous


func _remove_delimiters_between(bottom: Dictionary, top: Dictionary) -> void:
	if not _same(bottom["next"], top):
		bottom["next"] = top
		top["previous"] = bottom


func _same(first: Dictionary, second: Dictionary) -> bool:
	return (first.is_empty() and second.is_empty()) or is_same(first, second)


func _openers_bottom_index(closer: Dictionary) -> int:
	match closer["character"]:
		"_":
			return 2 + (3 if closer["can_open"] else 0) + int(closer["original_count"]) % 3
		"*":
			return 8 + (3 if closer["can_open"] else 0) + int(closer["original_count"]) % 3
	return 14


func _process_emphasis(stack_bottom: Dictionary) -> void:
	var openers_bottom: Array[Dictionary] = []
	for slot: int in OPENERS_BOTTOM_SLOTS:
		openers_bottom.append(stack_bottom)
	var closer: Dictionary = _delimiters
	while not closer.is_empty() and not _same(closer["previous"], stack_bottom):
		closer = closer["previous"]
	while not closer.is_empty():
		if not closer["can_close"]:
			closer = closer["next"]
			continue
		var index: int = _openers_bottom_index(closer)
		var opener: Dictionary = closer["previous"]
		var opener_found: bool = false
		while not opener.is_empty() and not _same(opener, stack_bottom) and not _same(opener, openers_bottom[index]):
			if _can_match(opener, closer):
				opener_found = true
				break
			opener = opener["previous"]
		var old_closer: Dictionary = closer
		if opener_found:
			closer = _apply_emphasis(opener, closer)
		else:
			closer = closer["next"]
			openers_bottom[index] = old_closer["previous"]
			if not old_closer["can_open"]:
				_remove_delimiter(old_closer)
	while not _delimiters.is_empty() and not _same(_delimiters, stack_bottom):
		_remove_delimiter(_delimiters)


func _can_match(opener: Dictionary, closer: Dictionary) -> bool:
	if opener["character"] != closer["character"] or not opener["can_open"]:
		return false
	if closer["character"] == "~":
		return opener["count"] == closer["count"]
	var odd_match: bool = (closer["can_open"] or opener["can_close"]) and int(closer["original_count"]) % 3 != 0 and (int(opener["original_count"]) + int(closer["original_count"])) % 3 == 0
	return not odd_match


func _apply_emphasis(opener: Dictionary, closer: Dictionary) -> Dictionary:
	var used: int
	var type: MdNode.Type
	if closer["character"] == "~":
		used = closer["count"]
		type = MdNode.Type.STRIKETHROUGH
	else:
		used = 2 if int(closer["count"]) >= 2 and int(opener["count"]) >= 2 else 1
		type = MdNode.Type.STRONG if used == 2 else MdNode.Type.EMPHASIS
	var opener_node: MdNode = opener["node"]
	var closer_node: MdNode = closer["node"]
	opener["count"] = int(opener["count"]) - used
	closer["count"] = int(closer["count"]) - used
	opener_node.literal = opener_node.literal.substr(0, opener_node.literal.length() - used)
	closer_node.literal = closer_node.literal.substr(0, closer_node.literal.length() - used)
	var wrapper: MdNode = MdNode.new(type)
	for sibling: MdNode in _following_siblings(opener_node):
		if is_same(sibling, closer_node):
			break
		_unlink(sibling)
		_append(wrapper, sibling)
	_insert_after(opener_node, wrapper)
	_remove_delimiters_between(opener, closer)
	if int(opener["count"]) == 0:
		_unlink(opener_node)
		_remove_delimiter(opener)
	if int(closer["count"]) == 0:
		_unlink(closer_node)
		var next: Dictionary = closer["next"]
		_remove_delimiter(closer)
		return next
	return closer


func _add_bracket(node: MdNode, index: int, image: bool) -> void:
	if not _brackets.is_empty():
		_brackets["bracket_after"] = true
	_brackets = {
		"node": node,
		"previous": _brackets,
		"previous_delimiter": _delimiters,
		"index": index,
		"image": image,
		"active": true,
		"bracket_after": false,
	}
	_created_links.append(_brackets)


func _remove_bracket() -> void:
	_brackets = _brackets["previous"]


func _parse_open_bracket(block: MdNode) -> bool:
	var start: int = _pos
	_pos += 1
	var node: MdNode = _text("[")
	_append(block, node)
	_add_bracket(node, start, false)
	return true


func _parse_bang(block: MdNode) -> bool:
	var start: int = _pos
	_pos += 1
	if _peek() == "[":
		_pos += 1
		var node: MdNode = _text("![")
		_append(block, node)
		_add_bracket(node, start + 1, true)
	else:
		_append(block, _text("!"))
	return true


func _parse_close_bracket(block: MdNode) -> bool:
	_pos += 1
	var start: int = _pos
	var opener: Dictionary = _brackets
	if opener.is_empty():
		_append(block, _text("]"))
		return true
	if not opener["active"]:
		_append(block, _text("]"))
		_remove_bracket()
		return true
	var is_image: bool = opener["image"]
	var saved: int = _pos
	var matched: bool = false
	var destination: Variant = null
	var title: Variant = null
	if _peek() == "(":
		_pos += 1
		_skip_spaces_and_newline()
		destination = _parse_link_destination()
		if destination != null:
			_skip_spaces_and_newline()
			if _whitespace_char.search(_subject[_pos - 1]) != null:
				title = _parse_link_title()
			_skip_spaces_and_newline()
			if _peek() == ")":
				_pos += 1
				matched = true
		if not matched:
			_pos = saved
	if not matched:
		var before_label: int = _pos
		var label_length: int = _parse_link_label()
		var reference_label: String = ""
		if label_length > 2:
			reference_label = _subject.substr(before_label, label_length)
		elif not opener["bracket_after"]:
			reference_label = _subject.substr(int(opener["index"]), start - int(opener["index"]))
		if label_length == 0:
			_pos = saved
		if not reference_label.is_empty():
			var reference: Dictionary = _references.get(MdText.normalize_label(reference_label), {})
			if not reference.is_empty():
				destination = reference["destination"]
				title = reference["title"]
				matched = true
	if not matched:
		_remove_bracket()
		_pos = start
		_append(block, _text("]"))
		return true
	var link: MdNode = MdNode.new(MdNode.Type.IMAGE if is_image else MdNode.Type.LINK)
	link.destination = destination
	link.title = title if title != null else ""
	var opener_node: MdNode = opener["node"]
	for sibling: MdNode in _following_siblings(opener_node):
		_unlink(sibling)
		_append(link, sibling)
	_append(block, link)
	_process_emphasis(opener["previous_delimiter"])
	_remove_bracket()
	_unlink(opener_node)
	if not is_image:
		var earlier: Dictionary = _brackets
		while not earlier.is_empty():
			if not earlier["image"]:
				earlier["active"] = false
			earlier = earlier["previous"]
	return true


func _parse_link_destination() -> Variant:
	var braced: Variant = _match(_link_destination_braces)
	if braced != null:
		return MdText.unescape((braced as String).substr(1, (braced as String).length() - 2))
	if _peek() == "<":
		return null
	var saved: int = _pos
	var open_parens: int = 0
	var character: String = _peek()
	while not character.is_empty():
		if character == "\\" and _escapable.search(_subject, _pos + 1) != null:
			_pos += 2
		elif character == "(":
			_pos += 1
			open_parens += 1
		elif character == ")":
			if open_parens < 1:
				break
			_pos += 1
			open_parens -= 1
		elif _whitespace_char.search(character) != null or character.unicode_at(0) < 0x20 or character.unicode_at(0) == 0x7F:
			break
		else:
			_pos += 1
		character = _peek()
	if _pos == saved and character != ")":
		return null
	if open_parens != 0:
		return null
	return MdText.unescape(_subject.substr(saved, _pos - saved))


func _parse_link_title() -> Variant:
	var title: Variant = _match(_link_title)
	if title == null:
		return null
	return MdText.unescape((title as String).substr(1, (title as String).length() - 2))


func _parse_link_label() -> int:
	var found: RegExMatch = _link_label.search(_subject, _pos)
	if found == null or found.get_string().length() > MAX_LABEL_LENGTH:
		return 0
	_pos = found.get_end()
	return found.get_string().length()


func _parse_autolink(block: MdNode) -> bool:
	var email: Variant = _match(_email_autolink)
	var destination: String = ""
	var label: String = ""
	if email != null:
		label = (email as String).substr(1, (email as String).length() - 2)
		destination = "mailto:" + label
	else:
		var uri: Variant = _match(_autolink)
		if uri == null:
			return false
		label = (uri as String).substr(1, (uri as String).length() - 2)
		destination = label
	var link: MdNode = MdNode.new(MdNode.Type.LINK)
	link.destination = destination
	_append(link, _text(label))
	_append(block, link)
	return true


func _parse_html_tag(block: MdNode) -> bool:
	var tag: Variant = _match(_html_tag)
	if tag == null:
		return false
	var node: MdNode = MdNode.new(MdNode.Type.HTML_INLINE)
	node.literal = tag
	_append(block, node)
	return true


func _parse_entity(block: MdNode) -> bool:
	var entity: Variant = _match(_entity_here)
	if entity == null:
		return false
	_append(block, _text(MdText.decode_entity(entity)))
	return true


func _parse_string(block: MdNode) -> bool:
	var text: Variant = _match(_main_text)
	if text == null:
		return false
	_append(block, _text(text))
	return true


func _merge_text(node: MdNode) -> void:
	var merged: Array[RefCounted] = []
	for child: RefCounted in node.children:
		var current: MdNode = child as MdNode
		if current.type == MdNode.Type.TEXT and current.literal.is_empty():
			continue
		var previous: MdNode = merged.back() as MdNode if not merged.is_empty() else null
		if previous != null and previous.type == MdNode.Type.TEXT and current.type == MdNode.Type.TEXT:
			previous.literal += current.literal
		else:
			merged.append(current)
			_merge_text(current)
	node.children = merged
