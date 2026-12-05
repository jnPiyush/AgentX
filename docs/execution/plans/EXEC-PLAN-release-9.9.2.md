# Frontier 9.9.2 Local Release

## Purpose / Big Picture
Prepare the 9.9.2 release commit, a local annotated `v9.9.2` tag and the
versioned VSIX on branch `release/9.9.2` from `master` (`208fc1c8`). No push or
publication is authorized.

## Progress
- [x] Confirm clean worktree, canonical stamper and an unused tag name.
- [x] Stamp release surfaces, date the changelog and write the release guide.
- [x] Regenerate the install manifest; build and inspect the VSIX.
- [x] Complete independent review and the quality loop.
- [ ] Commit and create the annotated tag.

## Decision Log
- Version 9.9.2, not 9.9.1: the local `v9.9.1` tag points to an older commit
  and was never published, while `master` now also holds the Mission Control
  repairs. A patch bump fits because the changes are fixes.
- Use `scripts/stamp-version.js --set 9.9.2` rather than hand-editing a subset of
  versioned files.
- Keep the tag local. The cross-spawn advisory (TD-023) stays a documented known
  issue because 7.1.0 cannot be fetched from this network.

## Plan of Work
Stamp 9.9.2, add the changelog, README and release-guide entries, regenerate
install hashes, build `vscode-extension/agentx-9.9.2.vsix`, verify manifest
versions, strict install manifest, bundled-asset parity and isolated install.
Review the release scope, complete the loop, commit and tag.

## Validation and Acceptance
Required checks: consistent versions across stamped files, strict install
manifest, extension compile and package, VSIX manifest and content inspection,
isolated installation and independent review.

## Artifacts and Notes
Package: `vscode-extension/agentx-9.9.2.vsix` (generated, not committed; 3,546
files, 12.65 MB, SHA-256 `9C8A72C2EF2358A3787EAE54D9E436DF1E78E5ED9328EF47FA819998EB370A7F`).
Verified: `extension.vsixmanifest`, `package.json` and the bundled MCP runtime
report 9.9.2; the Mission Control modules and the bundled-agent fix are packaged;
no test files are included; the strict install manifest is clean; bundled-asset
parity passed; and an isolated install listed `jnpiyush.agentx@9.9.2`.
Test evidence: Quality Gates run 47121352534 on the identical source tree
`e71a744f` failed overall on the cross-spawn audit, after passing the unit,
coverage and E2E suites. The MCP runtime suite (29 tests plus smoke) and ESLint
were run locally because the failed audit skipped them in CI.
Compound Capture: skipped as duplicate mechanical release work; the stamper and
manifest steps are already documented in the release guides.
