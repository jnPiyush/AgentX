---
name: "fabric-analytics"
description: 'Build Microsoft Fabric Lakehouse, Warehouse, Spark notebook, pipeline and DirectLake semantic model solutions on OneLake. Use when creating or changing Fabric data engineering assets.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-07-13"
 updated: "2025-07-13"
compatibility:
 languages: ["python", "sql", "pyspark", "dax"]
 frameworks: ["microsoft-fabric", "apache-spark", "delta-lake"]
 platforms: ["windows", "linux", "macos"]
prerequisites:
 - "Microsoft Fabric workspace with active capacity"
 - "Fabric MCP Server (ms-fabric-mcp-server) for tool-based workflows"
 - "PySpark / Python 3.14+ for notebook development"
---

# Fabric Analytics

## When to Use
- Building medallion Lakehouses (Bronze -> Silver -> Gold) or T-SQL Warehouses on OneLake.
- Writing PySpark notebooks, Fabric data pipelines or DirectLake semantic models.

## Why This Is a Skill
Captures Fabric-specific behavior: read-only Lakehouse SQL endpoint, Livy session costs,
DirectLake fallback, Fabric limits and error signatures that general knowledge misses.

## Prerequisites
- Fabric workspace on an active (not paused) capacity; Contributor or higher role.
- Fabric MCP Server (ms-fabric-mcp-server) for tool-driven work; PySpark for notebooks.

## Decision Guide
- Schema evolution, ML, Spark ETL -> Lakehouse (default when unsure).
- Full T-SQL DML, stored procedures, multi-table transactions -> Warehouse.
- Plain copy -> Pipeline Copy Activity; light transforms -> Dataflow Gen2; complex logic -> Notebook.
- Reporting -> Semantic Model in DirectLake mode over Gold tables.
- Conversational Q&A over Lakehouse -> fabric-data-agent skill.

## Core Rules
- Lakehouse SQL endpoint is read-only (SELECT only); all Lakehouse writes go through Spark.
- Keep Bronze (append raw), Silver (MERGE clean), Gold (star schema) as separate Delta tables; never load raw data into Gold.
- Production ETL runs as scheduled notebook jobs; interactive Livy is for dev only.
- Livy: reuse an idle session before creating one (cold start 3-6+ min, idle timeout 20 min); never close sessions you did not open.
- DirectLake needs Gold Delta star schema; complex DAX or unsupported types fall back to DirectQuery. Prefer measures over calculated columns.
- Schedule OPTIMIZE (Z-Order on filter keys) and VACUUM (default 168h retention).
- Parameterize workspace and lakehouse names; never hardcode them.
- Every notebook code cell is preceded by a markdown cell stating purpose and expected output.

## Workflow
1. Confirm workspace name (case-sensitive), capacity state and Lakehouse vs Warehouse choice.
2. Ingest to Bronze (Copy Activity or Spark append with ingestion metadata).
3. Clean and dedupe into Silver with Delta MERGE; validate schema and row counts.
4. Build Gold fact/dim tables with surrogate keys and a continuous date dimension.
5. Chain activities in a pipeline with On Failure alerting; then refresh the semantic model.

## Checklist
- [ ] Notebooks idempotent (MERGE or overwrite) and parameterized.
- [ ] Row counts and schema checked between layers.
- [ ] Delta maintenance scheduled; semantic model uses measures and single-direction relationships.

## Pitfalls
- Skipping Silver, wide denormalized tables in DirectLake, interactive sessions in production.
- Notebook jobs over 24 hours fail; split into stages.

## Troubleshooting
- `FabricWorkspaceNotFoundError`: workspace name is case-sensitive.
- `CapacityNotActive`: capacity paused; resume in Azure Portal.
- Session creation timeout: raise timeout to 600s+ and reuse sessions.
- Notebook fails silently: Python errors go to stdout; search for Traceback.
- Copy Activity Lakehouse source invalid: use SQL fallback source mode.

## References
- [references/spark-patterns.md](references/spark-patterns.md) - PySpark, SCD2, optimization, quality checks
- [references/pipeline-patterns.md](references/pipeline-patterns.md) - Copy, watermark, dependency and naming patterns
- [references/semantic-model-guide.md](references/semantic-model-guide.md) - DirectLake, star schema, DAX
- [assets/sql-query-patterns.sql](assets/sql-query-patterns.sql) - T-SQL discovery and profiling
- [assets/pyspark-transforms.py](assets/pyspark-transforms.py) - medallion transform helpers
- [assets/dax-measures.dax](assets/dax-measures.dax) - DAX measure templates
