# Application Modernization Plugin

Reference offering plugin for Frontier (`contoso-modernization-practice.modernization-offering`).
It shows every part a plugin can pack and how the plugin engine applies them.

## Contents

- Agents: `modernization-architect` (lead for assessment and design), `modernization-engineer`
- Skills: `legacy-assessment`, `incremental-migration`, `modernization-testing`
- Templates: `assessment`, `technicalDesign`, `migrationPlan`
- Workflow: `flows/modernization-delivery.flow.json` (assess, design, plan, execute, evaluate)
- Rubric: `evaluation/modernization-rubric.json` (pass threshold 0.8)
- Routing test cases: `tests/routing.json`

## Use

```
frontier plugin -Action inspect -Target examples/plugins/modernization-offering
frontier plugin -Action install -Target examples/plugins/modernization-offering -ConfirmHash <sha256>
frontier plugin -Action activate -Target "Modernize our legacy billing monolith"
frontier plugin -Action evaluate -Target docs/modernization/ASSESSMENT-billing.md
```