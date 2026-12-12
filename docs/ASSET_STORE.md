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
| Thumbnail | `docs/images/thumbnail.png` (1280 × 720, 16:9 as required) | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/thumbnail.png |
| Screenshot | `docs/images/split.png` (1920 × 1080) | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/split.png |
| Screenshot | `docs/images/diagrams.png` (1920 × 1080) | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/diagrams.png |
| Screenshot | `docs/images/stacked.png` (1920 × 1080) | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/stacked.png |
| Featured image | `docs/images/featured.png` (1920 × 1080) | https://raw.githubusercontent.com/jonathandefraiteur/godot-md-preview/main/docs/images/featured.png |

The thumbnail and the featured image are drawn from `docs/images/thumbnail.html`
and `docs/images/featured.html`, which reuse the icon and the screenshots. To
render them again after `make screenshots`:

```bash
cd docs/images
google-chrome --headless=new --hide-scrollbars --window-size=1280,720 \
  --allow-file-access-from-files --virtual-time-budget=3000 \
  --screenshot=thumbnail.png "file://$PWD/thumbnail.html"
google-chrome --headless=new --hide-scrollbars --window-size=1920,1080 \
  --allow-file-access-from-files --virtual-time-budget=3000 \
  --screenshot=featured.png "file://$PWD/featured.html"
```

## Version 1.0.0

| Field | Value |
|---|---|
| File | `dist/markdown-mermaid-preview-1.0.0.zip` (`make package`) |
| Minimum Godot version | 4.7 |
| Maximum Godot version | empty |
| Changelog | First release. See `CHANGELOG.md`. |
