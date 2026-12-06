# Visio Interop

Parent skill: [diagrams/diagram-as-code](../SKILL.md). Use only when a consumer
explicitly requires `.vsdx`.

| Source | To `.vsdx` | From `.vsdx` | Fidelity |
|--------|------------|--------------|----------|
| draw.io | File -> Export as -> Advanced -> VSDX | File -> Import | High (recommended) |
| Mermaid | Visio for the web Mermaid import (flowchart, sequence, ER; check release notes) | n/a | Medium |
| PlantUML, Graphviz | Export SVG -> draw.io Import -> export VSDX | n/a | Medium/low; shapes become generic |
| BPMN (bpmn.io) | XML -> draw.io BPMN shapes -> export VSDX | n/a | Medium |

## draw.io path
1. Author in draw.io (desktop, web or the VS Code "Draw.io Integration" extension).
2. Commit the `.drawio` source and the exported `.vsdx` in the same folder.
3. Edits come back through the `.drawio`; regenerate the `.vsdx`, never edit it.
4. Use draw.io's built-in Azure/AWS/CFF libraries; Visio stencil shapes degrade.

```
docs/artifacts/adr/ADR-42/diagrams/
  ADR-42-context.drawio   <- source
  ADR-42-context.vsdx     <- export (when needs:visio)
  ADR-42-context.svg      <- optional preview
```

Legacy `.vsdx`: import into draw.io once, then maintain the `.drawio`.
