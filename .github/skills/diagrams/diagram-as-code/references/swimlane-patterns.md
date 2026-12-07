# Swimlane and Cross-Functional Flowchart Patterns

Parent skill: [diagrams/diagram-as-code](../SKILL.md). Use for processes with handoffs
across two or more roles or systems.

## Format choice (Mermaid-first; record any fallback reason in the header)

| Format | Lanes | Phase bands | Visio path | Pick when |
|--------|-------|-------------|------------|-----------|
| Mermaid flowchart + subgraphs | Partial | No | Visio-for-web import | Default; up to ~4 lanes |
| PlantUML activity beta | Native `\|Role\|` | `partition` | SVG -> draw.io -> `.vsdx` | Mermaid lanes too weak |
| draw.io CFF | Native pools/lanes | Yes | Native `.vsdx` | Must round-trip to Visio |
| BPMN via draw.io | Pools/lanes | Yes | draw.io `.vsdx` | Formal BPMN events/gateways/messages |

## PlantUML activity beta

```plantuml
@startuml
title End-to-End Corporate Contract Workflow
skinparam swimlaneWidth same
|Client|
start
:Submit contract request;
|Contract Manager|
partition "Request Triage" {
  :Classify contract type;
  :Assign priority and owner;
}
|Attorney|
partition "Drafting" {
  :Draft initial terms;
}
|LegalOps|
partition "Internal Review and Approvals" {
  :Run compliance checks;
}
|Client|
partition "Execution" {
  :Sign contract;
}
stop
@enduml
```

## Mermaid subgraph lanes

```mermaid
flowchart LR
  subgraph Client
    C1[Submit request]
    C2[Sign contract]
  end
  subgraph Attorney
    A1[Draft]
  end
  subgraph LegalOps
    L1[Compliance check]
  end
  C1 -->|Send request| A1 -->|Send draft| L1 -->|Approved draft| C2
```

## draw.io CFF
Build the pool, lanes (`shape=swimlane;horizontal=0;`) and phase-band rectangles in the
draw.io UI; commit the `.drawio` and export `.vsdx` on demand (see
[visio-interop.md](visio-interop.md)).

## Rules
1. Each activity in exactly one lane; handoffs are labeled arrows (`"Send draft (PDF)"`).
2. Phase bands ordered top-to-bottom in execution order.
3. Explicit, distinct start and end shapes.
4. At most 7 lanes and 6 phases; split larger processes into linked sub-flows.
5. Legend for non-default colors or shapes; title and source-of-truth link in the header.
6. `needs:visio`: `.vsdx` export beside the source.
