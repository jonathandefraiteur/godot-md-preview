@tool
extends RefCounted

const ENTITIES_PATH: String = "res://addons/md_preview/markdown/html_entities.txt"
const ESCAPABLE: String = "[!\"#$%&'()*+,./:;<=>?@\\[\\\\\\]^_`{|}~-]"
const ENTITY: String = "&(?:#[xX][a-fA-F0-9]{1,6}|#[0-9]{1,7}|[a-zA-Z][a-zA-Z0-9]{1,31});"
const REPLACEMENT_CHARACTER: int = 0xFFFD
const MAX_CODE_POINT: int = 0x10FFFF
const SURROGATE_FIRST: int = 0xD800
const SURROGATE_LAST: int = 0xDFFF

static var _entities: Dictionary = {}
static var _escape_or_entity: RegEx = RegEx.create_from_string("\\\\" + ESCAPABLE + "|" + ENTITY)
static var _whitespace_run: RegEx = RegEx.create_from_string("[ \\t\\r\\n]+")


static func unescape(text: String) -> String:
	if not text.contains("\\") and not text.contains("&"):
		return text
	var result: String = ""
	var last: int = 0
	for found: RegExMatch in _escape_or_entity.search_all(text):
		result += text.substr(last, found.get_start() - last)
		var token: String = found.get_string()
		result += token.substr(1) if token.begins_with("\\") else decode_entity(token)
		last = found.get_end()
	return result + text.substr(last)


static func decode_entity(entity: String) -> String:
	var body: String = entity.substr(1, entity.length() - 2)
	if body.begins_with("#"):
		var code: int = body.substr(2).hex_to_int() if body.substr(1, 1).to_lower() == "x" else body.substr(1).to_int()
		if code == 0 or code > MAX_CODE_POINT or (code >= SURROGATE_FIRST and code <= SURROGATE_LAST):
			code = REPLACEMENT_CHARACTER
		return String.chr(code)
	var table: Dictionary = _entity_table()
	return table.get(body, entity)


static func normalize_label(label: String) -> String:
	var inner: String = label.substr(1, label.length() - 2).strip_edges()
	return _whitespace_run.sub(inner, " ", true).to_lower().replace("ß", "ss").to_upper()


static func _entity_table() -> Dictionary:
	if not _entities.is_empty():
		return _entities
	for line: String in FileAccess.get_file_as_string(ENTITIES_PATH).split("\n", false):
		var fields: PackedStringArray = line.split("\t")
		var text: String = ""
		for code: String in fields[1].split(" "):
			text += String.chr(code.hex_to_int())
		_entities[fields[0]] = text
	return _entities
