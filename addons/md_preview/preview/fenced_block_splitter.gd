@tool
extends RefCounted

const KIND_TEXT: String = "text"
const KIND_MERMAID: String = "mermaid"

static var _fence_open: RegEx = RegEx.create_from_string("^ {0,3}(`{3,}|~{3,})\\s*([^\\s`]*)")


static func split(markdown: String) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	var text_lines: Array[String] = []
	var mermaid_lines: Array[String] = []
	var fence: String = ""
	var in_mermaid: bool = false
	for line: String in markdown.split("\n"):
		if fence.is_empty():
			var opening: RegExMatch = _fence_open.search(line)
			if opening != null:
				fence = opening.get_string(1)
				in_mermaid = opening.get_string(2).to_lower() == KIND_MERMAID
				if in_mermaid:
					_flush(segments, KIND_TEXT, text_lines)
					continue
			text_lines.append(line)
			continue
		if _closes(line, fence):
			fence = ""
			if in_mermaid:
				_flush(segments, KIND_MERMAID, mermaid_lines)
				in_mermaid = false
				continue
			text_lines.append(line)
			continue
		if in_mermaid:
			mermaid_lines.append(line)
		else:
			text_lines.append(line)
	if in_mermaid:
		_flush(segments, KIND_MERMAID, mermaid_lines)
	_flush(segments, KIND_TEXT, text_lines)
	return segments


static func _closes(line: String, fence: String) -> bool:
	var stripped: String = line.strip_edges()
	return stripped.length() >= fence.length() and stripped == fence[0].repeat(stripped.length())


static func _flush(segments: Array[Dictionary], kind: String, lines: Array[String]) -> void:
	var content: String = "\n".join(PackedStringArray(lines))
	lines.clear()
	if kind == KIND_TEXT and content.strip_edges().is_empty():
		return
	segments.append({"kind": kind, "content": content})
