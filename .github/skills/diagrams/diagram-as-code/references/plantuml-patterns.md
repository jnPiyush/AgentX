# PlantUML Patterns

Parent skill: [diagrams/diagram-as-code](../SKILL.md). Use for UML semantics Mermaid
cannot express and role-column swimlanes ([swimlane-patterns.md](swimlane-patterns.md)).

```plantuml
@startuml
autonumber
actor User
participant API
database DB
User -> API : POST /contracts
API -> DB : INSERT
DB --> API : id=123
API --> User : 201 {id:123}
@enduml
```

Other forms: activity beta `|Role|` lanes with `start`/`stop`; component
`package "X" { [Svc] database "DB" }`; deployment `node "Azure App Service" { [API] }`;
state `[*] --> Drafting`.

Validate with `plantuml -tsvg file.puml`; share skinparams with `!include`; for Visio,
import the SVG into draw.io and export `.vsdx`.
