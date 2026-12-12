extends GutTest

const MarkdownParser := preload("res://addons/md_preview/markdown/markdown_parser.gd")
const HtmlRenderer := preload("res://tests/support/html_renderer.gd")
const SPEC_PATH: String = "res://tests/fixtures/commonmark-spec-0.31.2.json"
const KNOWN_FAILURES: Array[int] = []


func test_commonmark_examples_match_the_spec() -> void:
	var examples: Array = JSON.parse_string(FileAccess.get_file_as_string(SPEC_PATH))
	var failures: Array[int] = []
	var details: PackedStringArray = []

	for example: Dictionary in examples:
		var html: String = HtmlRenderer.new().render(MarkdownParser.parse(example["markdown"]))
		if html != example["html"]:
			failures.append(int(example["example"]))
			details.append("#%d [%s]\n  markdown: %s\n  expected: %s\n  actual:   %s" % [example["example"], example["section"], str(example["markdown"]).c_escape(), str(example["html"]).c_escape(), html.c_escape()])

	gut.p("CommonMark %d/%d examples pass" % [examples.size() - failures.size(), examples.size()])
	var unexpected: Array[int] = failures.filter(func(number: int) -> bool: return not KNOWN_FAILURES.has(number))
	if not unexpected.is_empty():
		gut.p("\n".join(details))
	assert_eq(unexpected, [] as Array[int], "only known differences with the CommonMark spec")
