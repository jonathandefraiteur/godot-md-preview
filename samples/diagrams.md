# Mermaid diagram types

One block per diagram type supported by Mermaid 11. The smoke test and the
integration tests render every block of this file.

## Flowchart with Font Awesome icons

```mermaid
---
title: Cliffs
---
flowchart TB
    classDef power fill:#f99,stroke:#333,stroke-dasharray: 3 3,stroke-width:3
    classDef tool fill:#99f,stroke:#333,stroke-dasharray: 3 3,stroke-width:3
    Start(((Start))) -.- Village("Village\n[ ∅ ]")
    Village --- Glide{{"Glide fa:fa-feather"}}:::power --- Cliffs("Cliffs\n[ A ]")
    Village --- Grapple{{"Grapple fa:fa-anchor"}}:::tool --- Cave("Cave\n[ B ]")
    Cliffs -.-|"blocked by rocks fa:fa-hammer"| Cave
```

## Sequence

```mermaid
sequenceDiagram
    participant Editor
    participant Browser
    Editor->>Browser: Runtime.evaluate(render)
    Browser-->>Editor: bounding box
    Editor->>Browser: Page.captureScreenshot
    Browser-->>Editor: PNG
```

## Class

```mermaid
classDiagram
    class Bag {
        +Array items
        +add(item)
    }
    class Host {
        +float stamina
        +jump()
    }
    Host o-- Bag
```

## State

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Running: move
    Running --> Jumping: jump
    Jumping --> Idle: land
    Running --> [*]
```

## Entity relationship

```mermaid
erDiagram
    WORLD ||--o{ ZONE : contains
    ZONE ||--o{ PASSAGE : has
    PASSAGE }o--|| ABILITY : requires
```

## User journey

```mermaid
journey
    title First run
    section Cliffs
      Wake up: 5: Player
      Find the bag: 3: Player
    section Furnace
      Die in the heat: 1: Player
```

## Gantt

```mermaid
gantt
    title Plugin roadmap
    dateFormat YYYY-MM-DD
    section Build
    Editor hook       :done, a1, 2026-12-01, 3d
    Mermaid rendering :active, a2, after a1, 4d
    Markdown parser   :a3, after a2, 5d
```

## Pie

```mermaid
pie title Time spent
    "Level design" : 45
    "Code" : 35
    "Art" : 20
```

## Quadrant

```mermaid
quadrantChart
    title Ideas
    x-axis Low effort --> High effort
    y-axis Low impact --> High impact
    Glide: [0.3, 0.8]
    Grapple: [0.7, 0.6]
```

## Requirement

```mermaid
requirementDiagram
    requirement preview {
        id: 1
        text: Show Markdown beside the editor
        risk: low
        verifymethod: test
    }
    element plugin {
        type: addon
    }
    plugin - satisfies -> preview
```

## Git graph

```mermaid
gitGraph
    commit
    branch mermaid
    commit
    commit
    checkout main
    merge mermaid
```

## C4

```mermaid
C4Context
    title Markdown Preview
    Person(dev, "Developer")
    System(godot, "Godot editor")
    System_Ext(browser, "Headless browser")
    Rel(dev, godot, "Edits Markdown")
    Rel(godot, browser, "Renders diagrams")
```

## Mindmap

```mermaid
mindmap
  root((Preview))
    Markdown
      Headings
      Tables
    Mermaid
      Flowchart
      Sequence
```

## Timeline

```mermaid
timeline
    title Releases
    2026-12 : Editor hook
            : Mermaid rendering
    2027-01 : Markdown rendering
```

## Sankey

```mermaid
sankey-beta
Time,Code,35
Time,Design,45
Time,Art,20
```

## XY chart

```mermaid
xychart-beta
    title "Render time (ms)"
    x-axis [first, second, third]
    y-axis "ms" 0 --> 300
    bar [210, 95, 90]
    line [210, 95, 90]
```

## Block

```mermaid
block-beta
    columns 3
    Editor space Browser
    Editor --> Browser
```

## Packet

```mermaid
packet-beta
    0-15: "Source port"
    16-31: "Destination port"
    32-63: "Sequence number"
```

## Kanban

```mermaid
kanban
    todo[To do]
        parser[Markdown parser]
    doing[Doing]
        mermaid[Mermaid rendering]
    done[Done]
        hook[Editor hook]
```

## Architecture

```mermaid
architecture-beta
    group editor(server)[Godot editor]
    service plugin(server)[Plugin] in editor
    service browser(internet)[Browser]
    plugin:R --> L:browser
```

## Radar

```mermaid
radar-beta
    title Skills
    axis a["Jump"], b["Glide"], c["Climb"]
    curve host["Host"]{3, 4, 2}
```

## Treemap

```mermaid
treemap-beta
"Project"
    "Code": 35
    "Design": 45
    "Art": 20
```
