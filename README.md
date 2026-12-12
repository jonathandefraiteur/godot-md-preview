# Markdown Preview for Godot

Live preview of Markdown files beside the Godot script editor, with
[Mermaid](https://mermaid.js.org/) diagrams rendered by the real Mermaid
library.

> **Status: early development.** The preview panel is hooked into the script
> editor; Markdown rendering and Mermaid diagrams are not there yet.

## Roadmap

1. ✅ Preview panel beside the script editor, following the open `.md` file
   and its unsaved edits.
2. Mermaid diagrams, every diagram type, rendered by `mermaid.js` in the
   Chromium-based browser already installed (Chrome, Chromium, Edge, Brave),
   with a cache.
3. Markdown parser (CommonMark and GitHub extensions).
4. Rendering with Godot controls, matching the editor theme.
5. Release on the Godot Asset Library.

## Requirements

- Godot 4.7 or later (earlier 4.x versions untested).

## Usage

1. Copy `addons/md_preview` into your project.
2. Enable **Markdown Preview** in *Project > Project Settings > Plugins*.
3. Open a `.md` file from the FileSystem dock: the preview appears to the
   right of the editor. The **Preview** button in the script editor menu
   shows or hides it, and the choice is remembered per project.

## Development

`make help` lists the commands. `make check` runs every check, including a
smoke test that drives a headless editor.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how the plugin hooks
into the editor.

## License

MIT, see [LICENSE](LICENSE).
