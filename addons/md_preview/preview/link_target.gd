@tool
extends RefCounted

enum Kind { NONE, WEB, FILE, ANCHOR }

const WEB_SCHEMES: PackedStringArray = ["http://", "https://", "mailto:"]
const PROJECT_SCHEMES: PackedStringArray = ["res://", "user://"]

static var _scheme: RegEx = RegEx.create_from_string("^[A-Za-z][A-Za-z0-9+.-]*:")
static var _slug_removed: RegEx = RegEx.create_from_string("[^\\p{L}\\p{N}\\p{M} _-]")

var kind: Kind = Kind.NONE
var target: String = ""
var anchor: String = ""


func _init(destination: String = "", document_path: String = "") -> void:
	var link: String = destination.strip_edges()
	if link.is_empty():
		return
	if link.begins_with("#"):
		kind = Kind.ANCHOR
		anchor = link.substr(1).uri_decode()
		return
	for scheme: String in WEB_SCHEMES:
		if link.to_lower().begins_with(scheme):
			kind = Kind.WEB
			target = link
			return
	var fragment: int = link.find("#")
	var path: String = (link.substr(0, fragment) if fragment >= 0 else link).uri_decode()
	var is_project_path: bool = false
	for scheme: String in PROJECT_SCHEMES:
		if path.begins_with(scheme):
			is_project_path = true
	if not is_project_path:
		if _scheme.search(path) != null or path.begins_with("/") or document_path.is_empty():
			return
		path = document_path.get_base_dir().path_join(path).simplify_path()
	kind = Kind.FILE
	target = path
	anchor = link.substr(fragment + 1).uri_decode() if fragment >= 0 else ""


static func slug(heading: String) -> String:
	return _slug_removed.sub(heading.strip_edges().to_lower(), "", true).replace(" ", "-")


static func unique_slugs(headings: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	var seen: Dictionary = {}
	for heading: String in headings:
		var base: String = slug(heading)
		var candidate: String = base
		var count: int = seen.get(base, 0)
		if count > 0:
			candidate = "%s-%d" % [base, count]
		seen[base] = count + 1
		result.append(candidate)
	return result
