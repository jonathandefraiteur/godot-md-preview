# Third-party notices

The plugin ships the following files under `addons/md_preview/vendor/`. They
are read by the plugin and sent to a local headless browser; Godot does not
import them (the folder has a `.gdignore`).

| Component | Version | Files | License |
|---|---|---|---|
| [Mermaid](https://github.com/mermaid-js/mermaid) | 11.17.2 | `mermaid/mermaid.min.js` | MIT, see `mermaid/LICENSE`. The bundle includes Mermaid's own dependencies, under their licenses. |
| [Font Awesome Free](https://fontawesome.com) | 6.7.2 | `fontawesome/css/all.min.css`, `fontawesome/webfonts/*.woff2` | Icons: CC BY 4.0. Fonts: SIL OFL 1.1. Code: MIT. See `fontawesome/LICENSE.txt`. |

Font Awesome is used for the `fa:fa-<icon>` syntax of Mermaid diagrams.

`addons/md_preview/markdown/html_entities.txt` lists the HTML named character
references, generated from the [WHATWG HTML standard](https://html.spec.whatwg.org/entities.json)
(CC BY 4.0, © WHATWG).

## Development only

Not part of the plugin and excluded from release archives:

| Component | Version | License |
|---|---|---|
| [GUT](https://github.com/bitwes/Gut) | 9.7.1 | MIT |
| [CommonMark spec](https://spec.commonmark.org/0.31.2/) examples, `tests/fixtures/commonmark-spec-0.31.2.json` | 0.31.2 | CC BY-SA 4.0, © John MacFarlane |
