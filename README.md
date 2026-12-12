# Markdown Preview for Godot

Live preview of Markdown files beside the Godot script editor, with
[Mermaid](https://mermaid.js.org/) diagrams rendered by the real Mermaid
library: every diagram type, including Font Awesome icons (`fa:fa-anchor`).

> **Status: beta.** Everything below works; the plugin is not yet on the
> Asset Library.

What the preview shows, styled like Godot's built-in documentation and
following the editor theme: headings, emphasis, strikethrough, inline and
fenced code, links, block quotes, nested and task lists, tables with column
alignment, horizontal rules, local images (PNG, JPEG, WebP, SVG…) and Mermaid
diagrams. Links open web pages in the browser, project files in the editor
(another Markdown file opens in the script editor with its preview), and
`#heading` links scroll the preview.

## Roadmap

1. ✅ Preview panel beside the script editor, following the open `.md` file
   and its unsaved edits.
2. ✅ Mermaid diagrams, every diagram type, rendered by `mermaid.js` in the
   Chromium-based browser already installed, with a cache.
3. ✅ Markdown parser: CommonMark 0.31.2 (all 652 spec examples pass) and
   GitHub tables, strikethrough and task lists.
4. ✅ Rendering with Godot controls, matching the editor theme, with working
   links and anchors.
5. Release on the Godot Asset Library.

## Requirements

- Godot 4.7 or 4.8 (both tested; earlier 4.x versions untested).
- For diagrams: a Chromium-based browser (Google Chrome, Chromium, Microsoft
  Edge or Brave). It is found automatically, or set its path in the editor
  settings. Without one, the preview shows a message in place of each
  diagram.
- The Godot editor from [godotengine.org](https://godotengine.org/download),
  not a Snap or Flatpak package: their sandbox cannot start the browsers of
  the system.

## Usage

1. Copy `addons/md_preview` into your project.
2. Enable **Markdown Preview** in *Project > Project Settings > Plugins*.
3. Open a `.md` file from the FileSystem dock: the preview appears to the
   right of the editor. Three buttons in the script editor menu choose the
   view: **source only**, **split** and **preview only**. Clicking **split**
   again stacks the preview below the source, and back. Drag the separator to
   resize the preview. The view and the sizes are remembered per project.

### Editor settings

*Editor > Editor Settings > Markdown Preview > Mermaid*:

| Setting | Default | Effect |
|---|---|---|
| Browser Path | empty | Browser executable. Empty: detected automatically. |
| Render Scale | 2 | Pixel density of the diagram images. Higher is sharper and heavier. |
| Theme | follow_editor | Mermaid theme: `dark` or `default` from the editor theme, or a fixed theme. |

### How diagrams are rendered

The plugin starts the browser headless, without a window, the first time a
diagram is needed, and stops it after a minute without diagrams. Diagrams
are rendered offline: the browser is not allowed to reach the network.
Images are cached in the Godot editor cache folder, so an unchanged diagram
is shown instantly the next time.

### Indentation of Markdown files

By default, Godot converts indentation to tabs whenever it saves the files
open in the script editor: on save, when running the game and when the editor
closes. Tabs can break Markdown lists and some Mermaid diagrams, and spaces
would break tab-indented GDScript snippets. The plugin makes the script editor
indent Markdown files with spaces and leaves fenced code blocks untouched, so
saving keeps both.

## Development

`make help` lists the commands. `make check` runs every check: unit and
rendering tests with GUT, and a smoke test that drives a headless editor.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the plugin works.

## License

MIT, see [LICENSE](LICENSE). Bundled third-party files are listed in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
