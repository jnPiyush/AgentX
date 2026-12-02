# Tech Debt Tracker

> Known gaps, deferred work, and planned improvements.
> Add items as they are discovered. Remove items when resolved.

---

## Active Debt

### High Priority

| ID | Area | Description | Impact | Added |
|----|------|-------------|--------|-------|
| TD-001 | VS Code Extension | Test coverage gaps remain in `chat/`, `commands/`, and current harness integration paths | Regressions may go undetected in the live extension runtime | v8.0.0 |
| TD-002 | Bash CLI | `frontier.sh` missing parity with `frontier-cli.ps1` (config, loop, workflow commands) | Linux/macOS users have reduced CLI functionality | v8.0.0 |
| TD-004 | Documentation | No automated doc count validation in CI -- counts can drift from reality | Agents given wrong counts, confusion in routing | v8.0.0 |
| TD-012 | Harness Enforcement | Complex-task execution plan policy exists in docs but is not yet enforced by CI or workflow automation | Plan-first workflow can drift or be skipped | v8.2.0 |
| TD-013 | Harness Runtime | No explicit thread/turn/item/evidence runtime model in the visible extension and CLI surfaces | Limits durable progress tracking and rich agent legibility | v8.2.0 |

### Medium Priority

| ID | Area | Description | Impact | Added |
|----|------|-------------|--------|-------|
| TD-005 | Preview Agents | 7 internal sub-agents (GitHub Ops, ADO Ops, etc.) need field-testing hardening | Edge cases may cause unexpected behavior | v8.0.0 |
| TD-008 | Template Inputs | Not all templates declare `<!-- Inputs: -->` comment blocks | Agents may fill templates incorrectly | v8.0.0 |
| TD-014 | Entropy Cleanup | Weekly health reporting exists but doc-gardening, archival marking, and targeted cleanup automation are not implemented | Stale docs and agent drift may compound over time | v8.2.0 |
| TD-015 | Validation Evidence | Evidence-backed validation is now specified but not yet captured or checked consistently across workflows | Reviews remain partially narrative instead of evidence-driven | v8.2.0 |

### Low Priority

| ID | Area | Description | Impact | Added |
|----|------|-------------|--------|-------|
| TD-009 | Domain Skills | Only 5 domain verticals (oil & gas, financial, audit, tax, legal) | Limited domain coverage for consulting agents | v8.0.0 |
| TD-011 | README | Missing badges (CI status, coverage, version) and screenshots | Less professional first impression | v8.0.0 |
| TD-017 | Agent Tool IDs | Agent frontmatter uses legacy unnamespaced tool identifiers (`codebase`, `editFiles`, `runCommands`) rather than the namespaced forms (`search/codebase`, `edit/editFiles`) | None today -- both forms were verified working against Copilot CLI 1.0.83. Migration is deferred because unrecognized tool names are silently ignored, so an unverified per-tool mapping would disable tools without an error | v9.2.0 |
| TD-018 | Initialize CLI (symlink mode) | Workspace-root support assets (`docs/`, `scripts/`, `evaluation/`, `packs/`, `AGENTS.md`, `Skills.md`) are copied, not linked, and the activation refresh deliberately never overwrites them | Files already present keep older bundle content after an extension upgrade. Fixing this needs a hash-aware refresh (overwrite only when the on-disk hash still matches the previously shipped hash), because an unconditional overwrite on the every-activation path would destroy user-authored files in those shared namespaces | v9.2.0 |
| TD-019 | Agentic Runner | `agentic-runner-loop.ps1` is 966 lines because `Invoke-AgenticLoop` alone is 935 lines (the split moved code without edits), and the 19 module names are listed separately in the entry's dot-source lines, the sandbox, both Copilot CLI pack installers, the pack manifest, the install-manifest generator and `copy-assets.js` with no shared parity test | A new or renamed module can silently miss one consumer; the loop function stays hard to review | v9.9.0 |
| TD-020 | Git Hooks | `.github/hooks/pre-commit` holds 15 checks in 498 lines; splitting it into sourced modules needs every hook installer to copy the modules too | The hook is close to the 500-line module limit and hard to review | v9.9.0 |
| TD-021 | Meta-harness inventory | `scripts/meta-harness-inventory.js` and `docs/execution/plans/meta-harness-inventory.json` still map an import to `evaluation/skillopt/`, which F16 removed; both must change together so `--verify` keeps matching | The research inventory names a folder that no longer exists | v9.9.0 |
| TD-022 | Quality loop | No behavior test covers recovery rules R1/R5 for a failed plain iteration, which now fingerprints files through `snapshotFingerprint` instead of a preflight | A regression in failed-checkpoint recovery advice would go unnoticed | v9.9.0 |
| TD-023 | Dependencies | `cross-spawn` 7.0.6 (via `@modelcontextprotocol/sdk`) in `.frontier/runtime/mcp-server` and `vscode-extension` matches critical advisory GHSA-ghv9-86vm-4v8m (published 2026-12-01, fixed in 7.1.0, which the build network's registry did not yet serve) | npm audit fails the dependency scan and the extension step on master and PR branches until the override moves to 7.1.0 | v9.9.0 |
| TD-024 | Quality loop | With a minimum of one iteration, `loop status` reports "Minimum iterations met" after a plain checkpoint even though `loop complete` still needs the approved review iteration | The status line can suggest completing before the review is recorded | v9.9.0 |

---

## Resolved Debt

| ID | Area | Description | Resolved In | Resolution |
|----|------|-------------|-------------|------------|
| TD-R01 | AGENTS.md | Monolithic 920-line file crowding agent context | v8.0.0 | Split into slim AGENTS.md + docs/WORKFLOW.md |
| TD-R02 | Documentation | Stale agent/skill/template counts across 4 files | v8.0.0 | Audited and fixed all counts (commit 3850f1e) |
| TD-R03 | Frontmatter | validate-frontmatter.ps1 had terse error messages | v8.0.0 | Added remediation instructions to all error messages |
| TD-R04 | Documentation | No automated link validation in CI (TD-003) | v8.2.0 | Added `scripts/validate-references.ps1` + reference check step in `quality-gates.yml` |
| TD-R05 | Instruction Tokens | No automated token count enforcement (TD-007) | v8.2.0 | Added `scripts/token-counter.ps1`, `.token-limits.json`, token-optimizer skill, and CI token budget check |
| TD-R06 | Memory System | Git-backed observation store untested at scale (>1000 observations) (TD-006) | v8.2.0 | Added `tests/runtime/memory-scale-test.ps1` - validates JsonObservationStore pattern at 1500+ observations (all 11 tests pass, performance thresholds met) |
| TD-R07 | Comparison Docs | Point-in-time comparison and adoption review documents created documentation drift and clutter | v8.2.8 | Removed the stale comparison-review debt and unreferenced external adoption review during documentation cleanup |
| TD-016 | MCP Dependencies | Public MCP SDK 1.x dependency graph resolved a HIGH `fast-uri` advisory | v9.2.0 | Pinned patched upstream commit `412e40a` through HTTPS and moved MCP validation before release creation (#421) |

---

## How to Add Debt

When you discover a gap or defer work, add a row to the appropriate priority section:

```markdown
| TD-NNN | Area | Description | Impact | Added |
```

When resolving debt, move the row to the Resolved section with the version and resolution description.

---

**See Also**: [QUALITY_SCORE.md](QUALITY_SCORE.md) | [GOLDEN_PRINCIPLES.md](GOLDEN_PRINCIPLES.md) | [AGENTS.md](../AGENTS.md)
