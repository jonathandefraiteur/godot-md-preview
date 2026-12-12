# Asset Store listing

Text to paste into the forms of https://store.godotengine.org, following
[Submitting to the Asset Store](https://docs.godotengine.org/en/latest/community/asset_store/submitting_to_asset_store.html).

## Upload

| Field | Value |
|---|---|
| Asset name | Markdown & Mermaid Preview |
| Asset URL slug | markdown-mermaid-preview |
| Asset type | Addon |
| License | MIT |
| Source code | https://github.com/jonathandefraiteur/godot-md-preview |

## Summary

Live Markdown preview in the script editor, with every Mermaid diagram type.

## Description

Preview your Markdown files right in the Godot script editor, next to the
source, as you type.

- Three view modes: source only, split (side by side or stacked) and preview
  only.
- Styled like Godot's built-in documentation, light or dark.
- CommonMark compliant (all 652 spec examples pass), with GitHub tables,
  strikethrough and task lists.
- Every Mermaid diagram type, rendered by the real Mermaid library, offline:
  flowcharts, sequence, class, state, Gantt, mindmaps and more, Font Awesome
  icons included.
- Links to web pages, project files and headings; local images.
- Keeps the indentation of your Markdown files when Godot saves them.

Diagrams need a Chromium-based browser installed (Chrome, Chromium, Edge or
Brave): the plugin starts it headless, without network access, and stops it
when idle. Use the Godot editor from godotengine.org: the Snap and Flatpak
packages cannot start the system's browsers.

## Tags

markdown, mermaid, documentation, diagrams, editor, preview, tools

## AI usage

The plugin was written with the help of an AI coding assistant (Claude, by
Anthropic), under the author's direction and review.

## Media

| Field | File | Direct link once pushed |
|---|---|---|
| Thumbnail | `docs/images/icon.png` (256 × 256) | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/icon.png |
| Screenshot | `docs/images/split.png` | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/split.png |
| Screenshot | `docs/images/diagrams.png` | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/diagrams.png |
| Screenshot | `docs/images/stacked.png` | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/stacked.png |

## Version 1.0.0

| Field | Value |
|---|---|
| File | `dist/markdown-mermaid-preview-1.0.0.zip` (`make package`) |
| Minimum Godot version | 4.7 |
| Maximum Godot version | empty |
| Changelog | First release. See `CHANGELOG.md`. |
