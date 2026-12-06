---
name: "power-automate-desktop"
description: 'Design Power Automate desktop (RPA) flows with robust selectors, variables and error handling; use when UI automation is unavoidable because no connector or API exists.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "power-automate-desktop", "rpa"]
---

# Power Automate Desktop (RPA)

## When to Use
- Driving a legacy desktop app or an API-less website; screen-scraping or form-filling a system you cannot change.

## Why This Is a Skill
Fixes the RPA-last-resort order, the desktop flow model (`%Var%`, subflows, selectors, On block error) and how cloud flows invoke desktop flows.

## Prerequisites
- Power Automate for desktop and a machine or machine group to run on; credentials from the credential store, environment variables or Key Vault.

## Decision Guide
- Preference order: native connector -> custom connector over a documented API -> HTTP action -> desktop flow.
- Attended: a signed-in user watches; started by the user or a cloud flow; for human-in-the-loop.
- Unattended: no interactive user; scheduled or cloud-flow triggered, queued on a machine group; for lights-out batch.

## Core Rules
- A desktop flow is ordered actions in subflows (starting at `Main`) over variables written `%VarName%` (text, number, list, datatable, custom object).
- Selectors use stable attributes (id, name, accessible role), never screen coordinates or ordinal indexes.
- Prefer Excel, file, CSV and folder actions over UI automation of Office.
- Wrap fragile UI actions in On block error with retries and a fallback; set per-action timeouts.
- Cloud flows call it with "Run a flow built with Power Automate for desktop": inputs in, runs on a machine or machine group, outputs back.

## Workflow
1. Prove no connector, API or HTTP option works.
2. Pick attended or unattended; capture selectors on stable attributes.
3. Build `Main` and subflows with variables, error blocks and timeouts.
4. Wire the cloud flow trigger, see [power-automate-flow-json](../power-automate-flow-json/SKILL.md).

## Checklist
- Every UI action has error handling and a timeout.
- No hardcoded credentials; failures capture a screenshot and log.

## Pitfalls
- Choosing RPA when an API or connector exists.

## Troubleshooting
- Breaks after a resolution, theme or layout change: replace coordinate or ordinal selectors.
- Unattended run hangs: add timeouts to window waits.
- Undebuggable failure: log and screenshot in the error path.
