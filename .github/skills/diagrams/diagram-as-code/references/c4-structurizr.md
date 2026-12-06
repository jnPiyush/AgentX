# C4 Model and Structurizr DSL

Parent skill: [diagrams/diagram-as-code](../SKILL.md)

| Level | Scope | Format |
|-------|-------|--------|
| 1. Context | System, actors, external systems | Mermaid `C4Context`, Structurizr |
| 2. Container | Apps, services, datastores | Mermaid `C4Container`, Structurizr |
| 3. Component | Modules inside a container | PlantUML component, Structurizr |
| 4. Code | Classes (rare) | Mermaid/PlantUML class |

One level per diagram. Use Structurizr when several levels must come from one model:

```
workspace "CLM Platform" {
  model {
    client = person "Client"
    clm = softwareSystem "CLM Platform" {
      web = container "Web UI" "React SPA"
      api = container "Contract Service" "ASP.NET Core"
      db = container "Contracts DB" "Azure SQL"
    }
    esign = softwareSystem "E-Sign Provider" "External"
    client -> web "Uses"
    web -> api "JSON/HTTPS"
    api -> db "SQL"
    api -> esign "REST"
  }
  views {
    systemContext clm { include * autolayout }
    container clm { include * autolayout }
    theme default
  }
}
```

Mermaid equivalent for inline docs: `C4Container` with `Person`, `System_Boundary`,
`Container`, `ContainerDb`, `System_Ext`, `Rel(from, to, "JSON/HTTPS")` (context and
container levels only; see [mermaid-patterns.md](mermaid-patterns.md)).

Rules: one-sentence responsibility per element; every relationship has verb or
protocol; external systems styled distinctly (`System_Ext` or Structurizr tags);
legend via Structurizr `styles`/`theme`.
