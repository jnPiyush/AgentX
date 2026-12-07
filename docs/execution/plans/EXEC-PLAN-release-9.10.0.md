# Frontier 9.10.0 Release

## Purpose / Big Picture
Release 9.10.0 from `feat/lean-instructions` (four commits on `master`
`3ce6e360`) through a release PR, so `auto-release.yml` creates the tag, the
GitHub release and the VSIX. Build and inspect the same VSIX locally.

## Progress
- [x] Confirm `master` has not moved and the branch fast-forwards.
- [x] Pin `cross-spawn` 7.1.1 in the four affected projects; audits clean.
- [x] Stamp 9.10.0, write the changelog, READMEs, release guide; resolve TD-023.
- [x] Regenerate the install manifest; build and inspect the VSIX.
- [x] Complete independent review and the quality loop.
- [ ] Open the release PR, merge it and confirm the auto-release run.

## Decision Log
- Minor bump (9.10.0): the release changes instruction, skill, agent and template
  content and the scaffold API, beyond fixes.
- Fix TD-023 in this release: the release preflight runs the same audit, so
  without the fix the merge would not create a release. The feed proxy now serves
  7.1.1; lockfile `resolved` URLs stay on registry.npmjs.org for CI.
- Leave the video-studio Remotion/zod dev advisories as a known issue; fixing them
  needs breaking Remotion upgrades and they do not ship.
- Let the workflow create `v9.10.0`; a pre-pushed tag would skip the release.

## Plan of Work
Pin and audit, stamp with `scripts/stamp-version.js --set 9.10.0`, document,
regenerate the install manifest, package, review, commit, PR, merge.

## Validation and Acceptance
Consistent versions across stamped files, strict install manifest, bundled-asset
parity, `npm audit --omit=dev --audit-level=high` clean for the extension and MCP
runtime, extension compile, lint and package, VSIX manifest inspection,
independent review, and a successful auto-release run after merge.

Validation command: `npm --prefix vscode-extension audit --omit=dev --audit-level=high`
Validation command: `pwsh -NoProfile -File scripts/install-manifest.ps1 -Action verify -Strict`

## Idempotence and Recovery
The stamper and manifest generator are idempotent. If the auto-release preflight
fails, fix the cause on a branch and merge again; no tag exists until it passes.
Rollback: revert the merge commit; delete the GitHub release and tag if created.

## Artifacts and Notes
Package: `vscode-extension/agentx-9.10.0.vsix` (generated, not committed; 3,561
files, 11.91 MB, SHA-256 `54A8222CF9AC7B096A30DB49899671F874EBAFB7D233C432C288490FF6719DAE`).
Verified: VSIX manifest, `package.json` and bundled MCP runtime report 9.10.0;
bundled `cross-spawn` is 7.1.1; isolated install lists `jnpiyush.agentx@9.10.0`;
extension tests 1,277 passing (86.32% lines); MCP runtime 29/29 plus smoke.
Evidence: PR [#487](https://github.com/jnPiyush/AgentX/pull/487) checks.
Compound Capture: skipped as duplicate mechanical release work.
