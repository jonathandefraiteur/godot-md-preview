# Architecture

## Hooking into the script editor

Godot opens `.md` files in the script editor as text files: `md` is part of
the default `docks/filesystem/textfile_extensions` editor setting. The public
API does not expose the path of an open text file nor a place for a side
panel, so the plugin relies on the script editor's internal layout, observed
in Godot 4.7.1:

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

All of this lives in `editor/script_editor_bridge.gd`. If the layout is not
found, the plugin prints a warning and stays inactive instead of failing.
`make smoke` checks the hook against the installed Godot version.

## Components

| File | Role |
|---|---|
| `md_preview_plugin.gd` | Creates the panel and the toggle, wires the tracker to the panel, remembers the toggle per project. |
| `editor/script_editor_bridge.gd` | The only code that knows the script editor's internal layout. |
| `editor/markdown_document_tracker.gd` | Emits `document_shown`, `document_changed` (debounced) and `document_hidden` as the current file changes. |
| `preview/preview_panel.gd` | Displays a document. Raw text for now. |

`addons/md_preview_smoke/` is a development-only plugin: it does nothing
unless `MD_PREVIEW_SMOKE=1`, and is excluded from release archives.

## Open points

- Minimum Godot version: 4.7 is the only one tested. The multi-child
  `SplitContainer` it relies on may exist in earlier versions: to test.
