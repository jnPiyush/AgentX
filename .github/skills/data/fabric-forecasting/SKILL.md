---
name: "fabric-forecasting"
description: 'Build time-series forecasting pipelines on Microsoft Fabric with profiling, clustering, features and LightGBM/Prophet training. Use when building demand or multi-series forecasts on Fabric.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-07-13"
 updated: "2025-07-13"
compatibility:
 languages: ["python", "pyspark", "sql"]
 frameworks: ["microsoft-fabric", "apache-spark", "lightgbm", "prophet", "optuna"]
 platforms: ["windows", "linux", "macos"]
prerequisites:
 - "Microsoft Fabric workspace with active capacity"
 - "Fabric MCP Server (ms-fabric-mcp-server)"
 - "Lakehouse with historical time-series data (12+ months recommended)"
 - "Python libraries: lightgbm, prophet, optuna, scikit-learn, plotly"
---

# Fabric Forecasting

## When to Use
- Demand or many-series forecasting (products, stores, regions) from Lakehouse history.
- Classifying series as regular, erratic, lumpy or intermittent and tuning models on Fabric.

## Why This Is a Skill
Defines the fixed five-phase, five-notebook (NB01-NB05) pipeline, its table naming,
customization risk gates and Fabric Livy rules so runs are reproducible.

## Prerequisites
- Fabric workspace on active capacity; Fabric MCP Server (ms-fabric-mcp-server).
- Lakehouse table with 12+ months (two full seasonal cycles) of history.
- lightgbm, prophet, optuna, scikit-learn, plotly.

## Decision Guide
- No history in a Lakehouse -> fabric-analytics first; chat Q&A -> fabric-data-agent.
- 100+ series or external features -> LightGBM; 1-10 series with strong seasonality -> Prophet.
- Intermittent or lumpy (high ADI) -> Croston, SBA or TSB.
- Unsure -> profile first (NB02), then choose. Have an approved plan -> start at notebook generation.

## Core Rules
- Phases: Intake -> Interpret (horizon, grain, seasonality, external factors) -> Plan -> Notebooks -> Finalize; checkpoint with the user after each.
- Notebooks run in order: NB01 Prep -> `{scenario}_prepared`, NB02 Profile -> `_profiled`, NB03 K-Means Cluster -> `_clustered`, NB04 Features -> `_features`, NB05 Train/Optuna -> `_forecasts`.
- Profile (CV squared and ADI) before choosing a model.
- Hold out the last forecast-horizon periods; never score on training data.
- Lags match grain (daily 1,7,14,28; weekly 1,4,13,52; monthly 1,3,6,12); features use past data only.
- Customization risk: Low (names, horizon) auto-apply; Medium (aggregation, lags, clusters) explain and confirm; High (model, regressors, new cells, new dependencies) written proposal plus approval.
- Validate all code in a Livy session before saving it (reuse idle sessions, name `forecasting-{scenario}-{timestamp}`, never close others).
- Mark changed lines `# CUSTOMIZED:`; never overwrite template notebooks or prior runs.

## Workflow
1. Gather workspace, lakehouse, table; map time, target and ID columns; confirm.
2. Fix scenario parameters and the customization plan; get approval for Medium/High.
3. Generate NB01-NB05 from the config template; after each, check rows, target nulls and date range.
4. Upload to Fabric, attach the default Lakehouse, run in sequence, check RMSE/MAE/MAPE/WAPE.
5. Save to `run/{scenario}_{YYYYMMDD}/` with `completion_report.md`.

## Checklist
- [ ] Column mapping confirmed; series profiled.
- [ ] Holdout evaluation reported; no leakage.
- [ ] Customizations logged with risk level and approval.

## Pitfalls
- One model for all series types, 100+ lags, untuned defaults, MAPE on series with zeros.

## Troubleshooting
- Not enough data: shorten horizon or aggregate to a coarser grain.
- Missing dates: fill gaps in NB01. Memory error: fewer features or batch the series.
- Optuna timeout: lower `n_trials` or use early stopping. One cluster holds 90%: change `n_clusters`.
- After 3 failed attempts, escalate with options: fix, skip cell, or user guidance.

## References
- [references/model-selection-guide.md](references/model-selection-guide.md) - models, Optuna space, metrics, splits
- [references/feature-engineering-catalog.md](references/feature-engineering-catalog.md) - feature formulas and code
- [assets/completion-report-template.md](assets/completion-report-template.md) - handover report
- [assets/notebook-config-template.py](assets/notebook-config-template.py) - notebook config cell
