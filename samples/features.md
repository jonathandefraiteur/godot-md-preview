# Markdown features

Every element the preview renders. See [the diagrams](diagrams.md) for every
Mermaid diagram type, or jump to [the tables](#tables).

## Text

Plain text with *emphasis*, **strong emphasis**, ***both***, ~~strikethrough~~
and `inline code`. A line ending with two spaces  
breaks here. Keys: <kbd>Ctrl</kbd> + <kbd>S</kbd>.

Links: [Godot](https://godotengine.org), [a project file](res://samples/sample.md),
[a relative file](notes.txt) and an autolink <https://mermaid.js.org>.

## Lists

- First item
- Second item with a nested list:
  1. one
  2. two
     - deeper
- Third item

3. Ordered list starting at three
4. Four

- [x] Done task
- [ ] Open task

## Quote

> A quote can hold several blocks.
>
> - including lists
> - and **inline markup**

## Code

```gdscript
func _ready() -> void:
	print("Hello from a fenced code block")
```

    indented code block

## Tables

| Element | Status | Note |
|:--------|:------:|-----:|
| Headings | ✅ | 1 to 6 |
| Tables | ✅ | aligned |
| Escaped \| pipe | ✅ | `a \| b` |

## Image

![A sample image](images/sample.svg "A sample image")

## Diagram

```mermaid
flowchart LR
    Markdown --> Parser --> Controls
    Parser --> Mermaid
```

---

<!-- A comment is not shown. -->

<details>
<summary>Raw HTML blocks are shown as code.</summary>
</details>
