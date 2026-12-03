# Frontier 9.9.1 Local Release

## Purpose / Big Picture
Prepare the requested 9.9.1 release commit, annotated local `v9.9.1` tag and
versioned VSIX on the current branch. No push or publication is authorized.

## Progress
- [x] Confirm clean worktree, canonical stamper and available tag name.
- [x] Stamp release surfaces and regenerate the install manifest.
- [x] Build and inspect the VSIX; verify isolated installation.
- [ ] Complete independent review and required non-test release gates.
- [ ] Commit and annotate the release tag after verification.

## Decision Log
- Use `scripts/stamp-version.js --set 9.9.1`; do not hand-edit a partial subset
  of versioned installer, pack, extension and runtime metadata.
- Keep the tag local and point it at the verified release commit.
- Packaging and isolated installation are not extension-host behavior tests.
- Earlier focused tests yielded 81 passing and 3 fixture failures. The fixtures
  were repaired and reviewed, but that repaired suite has not been rerun. No
  fresh suite pass or release certification is implied by this patch release.

## Plan of Work
Stamp 9.9.1, date its changelog entry, regenerate install hashes, synchronize
bundled assets and build `vscode-extension/agentx-9.9.1.vsix`. Verify package
versions, required modules and isolated installation. Review the exact release
scope, complete the quality loop, then run commit gates and create the local tag.

## Validation and Acceptance
Validation command: portable Node running `scripts/stamp-version.js --set 9.9.1`.
Required checks: consistent JSON/installer versions, strict install-manifest
verification, extension compilation/packaging, VSIX manifest/content inspection,
isolated installation, independent review and staged commit gates.
Test suites remain separate and require post-loop consent.

## Artifacts and Notes
Package: `vscode-extension/agentx-9.9.1.vsix` (generated, not committed).
Review and command evidence will be retained outside tracked release inputs.
Verified: both VSIX manifests report 9.9.1, required Mission Control and agent
modules are present, isolated installation succeeded, strict manifest verification
reports no missing/modified files, and bundled-asset parity passed.
Compound Capture: skipped as duplicate, mechanical release work. The canonical
stamper and manifest guidance are already documented in the 9.9.0 release guide
and release learnings; no new implementation pattern was introduced.