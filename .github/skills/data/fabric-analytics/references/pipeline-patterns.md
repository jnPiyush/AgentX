# Pipeline Activity Patterns

Reference for the `fabric-analytics` skill.

## Copy Activity

| Setting | Full load | Incremental |
|---------|-----------|-------------|
| `table_action_option` | `Overwrite` | `Append` |
| Source query | `SELECT *` | `SELECT * WHERE modified_date > @lastRun` |

- Sources: Azure SQL, PostgreSQL, MySQL; files from ADLS Gen2, S3 (via shortcut), Azure Blob.
- File formats: CSV, Parquet, JSON, Avro, ORC. Destination: Lakehouse `Files/` (raw) or `Tables/` (auto-schema).
- Watermark load: Lookup (last watermark from control table) -> Copy (rows `> watermark`) -> Stored Procedure (update watermark).

## Dependency Chains

```text
Copy (Source -> Bronze) -> Notebook (Bronze -> Silver) -> Notebook (Silver -> Gold) -> Refresh semantic model
Copy Orders | Copy Products | Copy Customers (parallel) -> Notebook (join and transform)
Notebook (Validate): On Success -> Notebook (Gold); On Failure -> Web (alert); On Completion -> Stored Procedure (log run)
```

## Conventions

- Activities idempotent (Overwrite or MERGE) so retries are safe; parameterize environment (dev/test/prod).
- Every chain has an On Failure path with alerting; check runs in the Fabric Monitor hub.
- Pipeline name `PL_{domain}_{action}_{schedule}` (e.g. `PL_Sales_Ingest_Daily`); activity name `{ActivityType}_{source}_{target}` (e.g. `Copy_SQL_Bronze`).
- Triggers: scheduled (cron), tumbling window (fixed, non-overlapping), event (file arrival in ADLS), manual (API/UI).
- Control flow: If Condition, ForEach (multiple tables), Until (poll readiness), Wait, Set Variable, Web (Teams/Slack notify).
