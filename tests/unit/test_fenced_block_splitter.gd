extends GutTest

const FencedBlockSplitter := preload("res://addons/md_preview/preview/fenced_block_splitter.gd")


func _kinds(segments: Array[Dictionary]) -> Array[String]:
	var kinds: Array[String] = []
	for segment: Dictionary in segments:
		kinds.append(segment["kind"])
	return kinds


func test_text_without_diagram_is_one_segment() -> void:
	var segments: Array[Dictionary] = FencedBlockSplitter.split("# Title\n\nBody")

	assert_eq(segments, [{"kind": "text", "content": "# Title\n\nBody"}])


func test_mermaid_block_is_split_out(params: Variant = use_parameters([
	"Intro\n```mermaid\npie\n```\nOutro",
	"Intro\n~~~mermaid\npie\n~~~\nOutro",
	"Intro\n```` Mermaid\npie\n````\nOutro",
	"Intro\n   ```mermaid\npie\n   ```\nOutro",
])) -> void:
	var markdown: String = params

	var segments: Array[Dictionary] = FencedBlockSplitter.split(markdown)

	assert_eq(segments, [
		{"kind": "text", "content": "Intro"},
		{"kind": "mermaid", "content": "pie"},
		{"kind": "text", "content": "Outro"},
	])


func test_other_code_blocks_stay_in_the_text() -> void:
	var segments: Array[Dictionary] = FencedBlockSplitter.split("```gdscript\n```mermaid\n```")

	assert_eq(_kinds(segments), ["text"])


func test_shorter_fence_does_not_close_a_longer_one() -> void:
	var segments: Array[Dictionary] = FencedBlockSplitter.split("````mermaid\npie\n```\n````")

	assert_eq(segments, [{"kind": "mermaid", "content": "pie\n```"}])


func test_unclosed_block_runs_to_the_end() -> void:
	var segments: Array[Dictionary] = FencedBlockSplitter.split("Intro\n```mermaid\npie")

	assert_eq(segments, [{"kind": "text", "content": "Intro"}, {"kind": "mermaid", "content": "pie"}])


func test_every_block_of_the_diagram_sample_is_found() -> void:
	var markdown: String = FileAccess.get_file_as_string("res://samples/diagrams.md")

	var segments: Array[Dictionary] = FencedBlockSplitter.split(markdown)

	assert_eq(_kinds(segments).count("mermaid"), 22)
