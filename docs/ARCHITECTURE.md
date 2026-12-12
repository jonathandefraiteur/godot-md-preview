# Architecture

## Hooking into the script editor

Godot opens `.md` files in the script editor as text files: `md` is part of
the default `docks/filesystem/textfile_extensions` editor setting. The public
API does not expose the path of an open text file nor a place for a side
panel, so the plugin relies on the script editor's internal layout, observed
in Godot 4.7.1 (Godot 4.8 wraps it in a `DocumentEditorContainer` and puts the
script list in a `DocumentList`):

```
ScriptEditor
└─ VBoxContainer
   ├─ HBoxContainer          menu bar: the Preview toggle is added here
   └─ HSplitContainer        the preview panel is added as a third child
      ├─ VSplitContainer     script list (ItemList) and members overview
      └─ VBoxContainer
         └─ TabContainer     one ScriptEditorBase per open file
```

- **Path of the current file**: the script list item whose metadata is the
  current tab index has the file path as its tooltip.
- **Text of the current file**: `ScriptEditorBase.get_base_editor()` returns
  the `CodeEdit`; the preview follows its `text_changed` signal, so unsaved
  edits are shown.
- **Side panel**: in Godot 4.7 `SplitContainer` lays out more than two
  children, so the panel is a third column of the existing split. No editor
  node is moved or reparented.

All of this lives in `editor/script_editor_bridge.gd`. It does not follow a
fixed path: it looks for the `HSplitContainer` whose right column holds the
`TabContainer`, whose left column holds an `ItemList` and whose parent holds
the menu bar, which works in both 4.7 and 4.8. If the layout is not
found, the plugin prints a warning and stays inactive instead of failing.
`make smoke` checks the hook against the installed Godot version.

## Keeping spaces in Markdown files

Before saving, Godot applies `text_editor/behavior/files/convert_indent_on_save`
(on by default) to every open text file, and it saves all open files when the
editor closes. The conversion follows the `indent_use_spaces` flag of each
tab's `CodeEdit`, which comes from the editor-wide indent type (tabs by
default). The tracker sets `indent_use_spaces` on every open Markdown tab, on
each tab change and after each editor settings change, so Markdown files keep
their spaces. The smoke test saves an open Markdown file and checks it is
unchanged.

## Rendering Mermaid diagrams

Mermaid needs a browser to measure text and lay diagrams out, so the plugin
drives a real one, like `mermaid-cli` does, through the Chrome DevTools
Protocol:

1. `BrowserLocator` finds a Chromium-based browser (setting, then known paths
   per platform).
2. `DevToolsBrowser` starts it headless with `--remote-debugging-port=0` and a
   profile folder of its own in the editor cache, reads the port from
   `DevToolsActivePort`, opens a page with `PUT /json/new` and talks to it over
   Godot's `WebSocketPeer`. Network access is disabled with
   `--host-resolver-rules`. Profile folders left by a crash are removed at the
   next start when their port no longer answers.
3. `MermaidRenderer` loads `mermaid.min.js` and the Font Awesome stylesheet
   (fonts inlined as data URIs) into the page once, then for each diagram:
   `Runtime.evaluate` runs `mermaid.render` and returns the bounding box, and
   `Page.captureScreenshot` clips it at the render scale on a transparent
   background. Renders are queued one at a time.
4. `MermaidCache` stores the PNG under a SHA-256 key of the Mermaid version,
   theme, scale and source. Syntax errors are remembered in memory, so an
   invalid diagram is not re-rendered on every keystroke.

The browser starts on the first diagram (about 100 ms, plus 200 ms to load
Mermaid) and stops after `idle_seconds` without work. A render takes about
100 ms. Idle time is measured in real time, so it also works when Godot runs
with `--fixed-fps`.

## Parsing Markdown

The parser follows the two-phase algorithm of the CommonMark spec, modelled on
[commonmark.js](https://github.com/commonmark/commonmark.js), the reference
implementation:

1. `BlockParser` reads the document line by line and keeps the stack of open
   blocks. Each line first continues the open container blocks (block quotes,
   list items, fenced code…), then may start new blocks, then is added to the
   innermost block as text. Link reference definitions are collected when a
   paragraph closes. GitHub tables start when a paragraph line is followed by
   a delimiter row with as many cells; task list markers are read from the
   first paragraph of list items.
2. `InlineParser` parses the text of paragraphs, headings and table cells:
   code spans, autolinks, raw HTML, entities, then emphasis, strong emphasis,
   strikethrough and links with the delimiter and bracket stacks of the spec.

The result is a tree of `MdNode`. Link destinations are kept as written
(unescaped, not percent-encoded), so `res://` paths stay usable. Each block
knows its first and last source line, for scroll synchronisation later.

`tests/unit/test_commonmark_spec.gd` runs the 652 examples of the CommonMark
0.31.2 spec through a test-only HTML renderer (`tests/support/html_renderer.gd`)
and expects every one to pass; GitHub extensions are checked against
examples of the GFM spec. Parsing takes about 10 ms for a 14 KB document and
50 ms for 70 KB.

Not supported yet: GitHub extended autolinks (bare `www.` and `https://`
links), footnotes.

## Components

| File | Role |
|---|---|
| `md_preview_plugin.gd` | Creates the panel, the toggle and the renderer, registers the editor settings, wires everything, remembers the toggle per project. |
| `editor/script_editor_bridge.gd` | The only code that knows the script editor's internal layout. |
| `editor/markdown_document_tracker.gd` | Emits `document_shown`, `document_changed` (debounced) and `document_hidden` as the current file changes. |
| `preview/preview_panel.gd` | Displays a document: raw text, and Mermaid blocks as images. Reuses diagram views across edits. |
| `preview/diagram_view.gd` | One diagram: pending message, image fitted to the panel width, or error. |
| `preview/fenced_block_splitter.gd` | Splits a document into text and Mermaid blocks. Temporary: replaced by the Markdown tree in step 4. |
| `markdown/markdown_parser.gd` | Entry point: `parse(text) -> MdNode`. |
| `markdown/md_node.gd` | Node of the Markdown tree: type, children and the fields of each type. |
| `markdown/block_parser.gd` | Block structure, reference definitions, tables, task lists. |
| `markdown/inline_parser.gd` | Inline structure. |
| `markdown/table_rows.gd` | Splits table rows into cells and reads column alignments. |
| `markdown/md_text.gd` | Backslash escapes, entities, link label normalisation. |
| `mermaid/browser_locator.gd` | Finds the browser executable. |
| `mermaid/devtools_browser.gd` | Starts, talks to and stops the headless browser. |
| `mermaid/mermaid_page_script.gd` | Builds the JavaScript sent to the page. |
| `mermaid/mermaid_renderer.gd` | Queue, browser lifecycle and cache; emits `diagram_ready` and `diagram_failed`. |
| `mermaid/mermaid_cache.gd` | Cache keys and PNG files on disk. |

`addons/md_preview_smoke/` is a development-only plugin: it does nothing
unless `MD_PREVIEW_SMOKE=1`, and is excluded from release archives.

## Open points

- Minimum Godot version: 4.7.1 and 4.8 are tested (`make check GODOT=...`). The multi-child
  `SplitContainer` it relies on may exist in earlier versions: to test.
- Only tested on Linux with Google Chrome. Windows, macOS, Edge, Brave and
  Chromium are detected but not tried yet.
- A Godot editor installed as a Snap or Flatpak cannot see nor start the
  browsers of the system (checked with the godot-4 snap): the preview says so
  in place of each diagram. A Chromium installed as a snap may not be allowed
  to write its profile in
  the hidden editor cache folder: to test.
- If the editor crashes, the headless browser keeps running until the user
  closes it or logs out; its profile folder is cleaned at the next start.
- Optional online fallback (mermaid.ink) for machines without a browser: not
  done. It would send diagram sources to a third party, so it must stay
  opt-in.
