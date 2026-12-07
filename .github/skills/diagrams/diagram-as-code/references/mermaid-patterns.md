# Mermaid Patterns

Parent skill: [diagrams/diagram-as-code](../SKILL.md). Default format; renders in GitHub
and VS Code.

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant API
  participant DB
  U->>API: POST /contracts (payload)
  API->>DB: INSERT contract
  DB-->>API: id=123
  API-->>U: 201 Created {id: 123}
```

Type headers: `flowchart TD|LR` (decision `{Valid?}`, store `[(Persist)]`),
`sequenceDiagram`, `stateDiagram-v2` (`[*] --> Drafting`, `Review --> Approved: approve`),
`erDiagram` (`CONTRACT ||--o{ CLAUSE : contains`), `C4Context`/`C4Container`
(`Person`, `System`, `System_Ext`, `Rel`), `journey`, `gantt`.

Tips: `TD` for decision trees, `LR` for left-to-right stories; labels under ~30
characters; `autonumber` in sequences; for light and dark themes use
`%%{init: {'theme':'neutral'}}%%`.
