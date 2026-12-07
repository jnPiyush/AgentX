# Reset Vs Compaction Policy

When long-running work should continue in place, compact, or reset from durable
artifacts. Decide from artifacts and the available context budget, not from
transcript recall or a specific model family.

| Choice | Use when |
|--------|----------|
| Continue | Issue, plan and current slice are clear; harness thread and loop state are current; no blocker needs reframing; budget fits the next bounded step |
| Compact | Same issue and bounded slice; plan, progress, contract and evidence artifacts can reconstruct intent; the problem is token pressure (budget near threshold, repeated tool output or review loops), not confusion |
| Reset | Issue or slice changed materially; plan or progress is stale; contradictory assumptions or blocker drift; a fresh pass from artifacts is needed; a provider/model change alters the token budget or reasoning mode |

Artifact inputs: issue status, execution plan and progress log freshness, bounded
work contract, evidence summary, harness thread status, loop completion or
staleness, and relevant review findings or learnings.

Minimum safe rule: if durable artifacts cannot answer all four, reset rather than
compact:

1. What issue and bounded slice are active?
2. What changed already?
3. What checks passed or failed?
4. What blocker or next action remains?
