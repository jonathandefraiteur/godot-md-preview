extends GutTest

const MarkdownParser := preload("res://addons/md_preview/markdown/markdown_parser.gd")
const HtmlRenderer := preload("res://tests/support/html_renderer.gd")


func test_gfm_example_renders_like_github(params: Variant = use_parameters([
	[
		"| foo | bar |\n| --- | --- |\n| baz | bim |\n",
		"<table>\n<thead>\n<tr>\n<th>foo</th>\n<th>bar</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>baz</td>\n<td>bim</td>\n</tr>\n</tbody>\n</table>\n",
	],
	[
		"| abc | defghi |\n:-: | -----------:\nbar | baz\n",
		"<table>\n<thead>\n<tr>\n<th align=\"center\">abc</th>\n<th align=\"right\">defghi</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td align=\"center\">bar</td>\n<td align=\"right\">baz</td>\n</tr>\n</tbody>\n</table>\n",
	],
	[
		"| f\\|oo  |\n| ------ |\n| b `\\|` az |\n| b **\\|** im |\n",
		"<table>\n<thead>\n<tr>\n<th>f|oo</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>b <code>|</code> az</td>\n</tr>\n<tr>\n<td>b <strong>|</strong> im</td>\n</tr>\n</tbody>\n</table>\n",
	],
	[
		"| abc | def |\n| --- | --- |\n| bar | baz |\n> bar\n",
		"<table>\n<thead>\n<tr>\n<th>abc</th>\n<th>def</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>bar</td>\n<td>baz</td>\n</tr>\n</tbody>\n</table>\n<blockquote>\n<p>bar</p>\n</blockquote>\n",
	],
	[
		"| abc | def |\n| --- | --- |\n| bar | baz |\nbar\n\nbar\n",
		"<table>\n<thead>\n<tr>\n<th>abc</th>\n<th>def</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>bar</td>\n<td>baz</td>\n</tr>\n<tr>\n<td>bar</td>\n<td></td>\n</tr>\n</tbody>\n</table>\n<p>bar</p>\n",
	],
	[
		"| abc | def |\n| --- |\n| bar |\n",
		"<p>| abc | def |\n| --- |\n| bar |</p>\n",
	],
	[
		"| abc | def |\n| --- | --- |\n| bar |\n| bar | baz | boo |\n",
		"<table>\n<thead>\n<tr>\n<th>abc</th>\n<th>def</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>bar</td>\n<td></td>\n</tr>\n<tr>\n<td>bar</td>\n<td>baz</td>\n</tr>\n</tbody>\n</table>\n",
	],
	[
		"| abc | def |\n| --- | --- |\n",
		"<table>\n<thead>\n<tr>\n<th>abc</th>\n<th>def</th>\n</tr>\n</thead>\n</table>\n",
	],
	[
		"Intro\n| a | b |\n| - | - |\n| 1 | 2 |\n",
		"<p>Intro</p>\n<table>\n<thead>\n<tr>\n<th>a</th>\n<th>b</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>1</td>\n<td>2</td>\n</tr>\n</tbody>\n</table>\n",
	],
	[
		"- [ ] foo\n- [x] bar\n",
		"<ul>\n<li><input disabled=\"\" type=\"checkbox\"> foo</li>\n<li><input checked=\"\" disabled=\"\" type=\"checkbox\"> bar</li>\n</ul>\n",
	],
	[
		"- [x] foo\n  - [ ] bar\n  - [x] baz\n- [ ] bim\n",
		"<ul>\n<li><input checked=\"\" disabled=\"\" type=\"checkbox\"> foo\n<ul>\n<li><input disabled=\"\" type=\"checkbox\"> bar</li>\n<li><input checked=\"\" disabled=\"\" type=\"checkbox\"> baz</li>\n</ul>\n</li>\n<li><input disabled=\"\" type=\"checkbox\"> bim</li>\n</ul>\n",
	],
	[
		"~~Hi~~ Hello, ~there~ world!\n",
		"<p><del>Hi</del> Hello, <del>there</del> world!</p>\n",
	],
	[
		"This ~~has a\n\nnew paragraph~~.\n",
		"<p>This ~~has a</p>\n<p>new paragraph~~.</p>\n",
	],
	[
		"This will ~~~not~~~ strike.\n",
		"<p>This will ~~~not~~~ strike.</p>\n",
	],
])) -> void:
	var markdown: String = params[0]

	var html: String = HtmlRenderer.new().render(MarkdownParser.parse(markdown))

	assert_eq(html, params[1])
