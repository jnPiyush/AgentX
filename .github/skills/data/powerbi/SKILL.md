---
name: "powerbi"
description: 'Build Power BI semantic models, DAX measures, Power Query (M), reports, RLS and PBIP deployments. Use when designing star schemas, writing DAX or M, tuning performance, or deploying Power BI content.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-03-04"
  updated: "2026-03-04"
compatibility:
  languages: ["dax", "m", "sql", "python"]
  frameworks: ["power-bi", "microsoft-fabric", "tabular-model", "xmla"]
  platforms: ["windows", "linux", "macos"]
---

# Power BI

## When to Use
- Star schema semantic models, DAX measures, Power Query (M) and report pages.
- RLS/OLS, incremental refresh, DirectLake, PBIP source control and deployment pipelines.

## Why This Is a Skill
Pins the house conventions (naming, PBIP layout, accessibility floors, licensing and
visual-compliance limits) and the Power BI behaviors that silently break models.

## Prerequisites
- Power BI Desktop (PBIP format enabled for TMDL/PBIP) or a Service/Fabric workspace.
- Access to the data source (SQL Server, Azure SQL, Fabric Lakehouse, etc.).

## Decision Guide
- Fabric Lakehouse/Warehouse -> DirectLake; fits in memory -> Import; real-time or huge -> DirectQuery; mixed -> Composite; reuse published model -> Live Connection.
- Aggregates -> measures; row-level calc only when unavoidable -> calculated column.
- Simple shaping -> Power Query with folding; heavy ETL -> Dataflow Gen2 or Spark.
- Dev/Test/Prod -> deployment pipelines; automation -> Power BI REST or Fabric APIs.
- Row access -> RLS (static or security-table dynamic); object access -> OLS.

## Core Rules
- Star schema only: `Fact_*`, `Dim_*`, `Bridge_*`, `Dim_Date` marked as date table with no gaps; no snowflaking; integer surrogate keys.
- Relationships one-to-many, single direction, one active path; use `USERELATIONSHIP()` or `CROSSFILTER` in DAX instead of bidirectional.
- DAX: use `VAR`, `DIVIDE`, `KEEPFILTERS`; column predicates in `CALCULATE` over `FILTER(ALL(...))` on large tables; display folders by domain.
- Keep query folding intact (check "View Native Query"); parameterize server and database.
- Disable auto date/time; remove unused and high-cardinality columns.
- Reports: max 8 visuals per page, KPI cards on top; every visual has alt text, tab order set, contrast 4.5:1 (3:1 large text), body text 12pt+, no meaning by color alone.
- Source control uses PBIP (`*.Report/`, `*.SemanticModel/definition/*.tmdl`), never PBIX.
- Custom visuals: certified (AppSource) or license-verified for commercial use; no copyrighted data, images or themes; demo data is synthetic, never production PII.
- Licensing: Free cannot share; Pro per user to share; PPU adds pipelines and larger models; P and F SKUs give unlimited viewers, XMLA and paginated reports.

## Workflow
1. Pick connection mode and design the star schema with a date table.
2. Build staged Power Query (connection query not loaded, then transforms) keeping folding.
3. Add relationships, then measures in display folders.
4. Add RLS and test with "View as role" in Desktop and Service.
5. Lay out pages, apply accessibility settings, save as PBIP, promote Dev -> Test -> Prod.

## Checklist
- [ ] Star schema, single-direction relationships, date table marked.
- [ ] No calculated columns used for aggregates; folding verified.
- [ ] RLS tested; alt text and contrast checked; visuals licensed.

## Pitfalls
- Bidirectional filters causing ambiguity, PBIX in Git, hardcoded M connections, untested RLS.

## Troubleshooting
- Step shows no native query: folding broke; move custom steps after foldable ones.
- Slow visuals: reduce visuals per page, pre-aggregate in source or add aggregation tables.
- Long refresh: incremental refresh on date-partitioned facts, or DirectLake on Fabric.
- Type errors in M: `try Number.From(_) otherwise 0` in `Table.TransformColumns`.
