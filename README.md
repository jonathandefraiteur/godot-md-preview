# Markdown & Mermaid Preview for Godot

![Markdown & Mermaid Preview: read and write your docs in the Godot script editor, with every Mermaid diagram rendered live](docs/images/featured.png)

Live preview of Markdown files right in the Godot script editor, with
[Mermaid](https://mermaid.js.org/) diagrams rendered by the real Mermaid
library: every diagram type, Font Awesome icons included.

## Features

- **Live preview** of the open `.md` file, unsaved edits included.
- **Three view modes** from the script editor menu: source only, split, and
  preview only. Click split again to stack the preview below the source.
- **Styled like Godot's built-in documentation** and following the editor
  theme, light or dark.
- **CommonMark compliant**: all 652 examples of the CommonMark 0.31.2 spec
  pass. GitHub tables, strikethrough and task lists too.
- **Every Mermaid diagram type**: flowchart, sequence, class, state, entity
  relationship, journey, Gantt, pie, quadrant, requirement, git graph, C4,
  mindmap, timeline, Sankey, XY chart, block, packet, kanban, architecture,
  radar, treemap.
- **Working links**: web pages open in the browser, project files open in the
  editor (another Markdown file opens with its preview), `#heading` links
  scroll the preview.
- **Local images**: PNG, JPEG, WebP, SVG and more, relative or `res://`.
- **Indentation kept**: Godot converts indentation when it saves open files
  (on save, when running the game, when closing). The plugin keeps the spaces
  of Markdown files and the tabs of fenced code blocks.

![Markdown source and its preview side by side in the Godot script editor](docs/images/split.png)

![Mermaid diagrams in preview-only mode](docs/images/diagrams.png)

## Requirements

- Godot **4.7 or 4.8** (both tested). Use the editor from
  [godotengine.org](https://godotengine.org/download): the Snap and Flatpak
  packages run in a sandbox that cannot start the system's browsers.
- For diagrams: a **Chromium-based browser** installed (Google Chrome,
  Chromium, Microsoft Edge or Brave). The plugin finds it on its own. Without
  one, each diagram shows a message instead; the rest of the preview works.

## Installation

1. Copy the `addons/md_preview` folder into your project's `addons` folder,
   or install it from the Godot Asset Store.
2. Enable **Markdown & Mermaid Preview** in *Project > Project Settings >
   Plugins*.
3. Open a `.md` file from the FileSystem dock.

The view mode, the width of the preview and its height when stacked are
remembered per project.

![Preview stacked below the source](docs/images/stacked.png)

## Editor settings

*Editor > Editor Settings > Markdown Preview > Mermaid*:

| Setting | Default | Effect |
|---|---|---|
| Browser Path | empty | Browser executable. Empty: found automatically. |
| Render Scale | 2 | Pixel density of diagram images. Higher is sharper and heavier. |
| Theme | follow_editor | Mermaid theme: `dark` or `default` from the editor theme, or a fixed theme. |

## How diagrams are rendered

Mermaid needs a browser to lay diagrams out, like the official `mermaid-cli`.
The first time a diagram is shown, the plugin starts the installed browser
**headless**, without a window, and drives it through the Chrome DevTools
Protocol over Godot's own WebSocket client. A diagram takes about 0.1 s.

- **Offline**: the bundled `mermaid.min.js` is used, and the browser is not
  allowed to reach the network.
- **Cached**: images are stored in the editor cache folder; an unchanged
  diagram shows instantly.
- **Stopped when idle**: the browser closes after a minute without diagrams.

## Limitations

- Not supported yet: syntax highlighting in code blocks, GitHub alerts
  (`> [!NOTE]`), bare links (`https://…` without `<>`), footnotes, scroll
  sync between the source and the preview.
- Raw HTML is shown as code, except comments (hidden) and a few inline tags
  (`<br>`, `<kbd>`, `<b>`, `<i>`…).
- The plugin hooks into the internal layout of the script editor, which has
  no public API for this. A future Godot version may break it; the plugin
  then prints a warning and stays inactive.

## Development

`make help` lists the commands. `make check` runs every check: unit and
rendering tests with GUT (including the CommonMark spec), and a smoke test
that drives a headless editor. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
for how the plugin works.

## License

MIT, see [LICENSE](LICENSE). Bundled third-party files (Mermaid, Font Awesome
Free, HTML entity names) are listed in
[THIRD_PARTY_NOTICES.md](addons/md_preview/THIRD_PARTY_NOTICES.md).
