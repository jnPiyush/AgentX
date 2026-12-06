# Graphviz DOT Patterns

Parent skill: [diagrams/diagram-as-code](../SKILL.md). Use for dependency/call graphs,
topologies and graphs generated from code.

```dot
digraph net {
  rankdir=LR;                       // LR for dependency flow, TB for trees
  node [shape=box, style=rounded];
  subgraph cluster_vnet {           // cluster_* groups VNets, namespaces, layers
    label="Azure VNet";
    "App Gateway" -> "App Service" -> "Azure SQL";
  }
  "Internet" -> "App Gateway";
  "App Service" -> "esign" [label="REST"];
  "esign" [style="rounded,dashed"];  // external
}
```

Render: `dot -Tsvg file.dot -o file.svg`. Keep <= 50 nodes; filter or split larger
graphs. For Visio, import the SVG into draw.io and export `.vsdx`.
