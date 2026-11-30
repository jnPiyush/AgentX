# Frontier 9.9.0 - Local Package Verification

Superseded on 2026-11-30: this record covers the package built on 2026-10-19
from `2b6fedf9`, before the rebase onto master `f9da12f5` (Mission Control, the
modular CLI and task records). Its SHA-256 does not identify the 9.9.0 release
package; the auto-release workflow builds that VSIX in CI on merge.

Prepared on 2026-10-19 from base commit `2b6fedf9` plus uncommitted release
metadata and documentation. Publication, source commit and tag creation are
outside this preparation.

## Artifact

- Package: `vscode-extension/agentx-9.9.0.vsix`
- Identity: `jnPiyush.agentx`, version `9.9.0`
- VS Code engine: `^1.134.0`
- Size: 14,040,192 bytes (approximately 13.39 MiB)
- Archive entries: 3,818
- SHA-256: `833774C5629D76D386D2E771139038E44DA2578B667214738FE751581FBF1D79`

## Executed non-test checks

| Check | Result |
| --- | --- |
| `node scripts\stamp-version.js --set 9.9.0` | PASS |
| `npm --prefix vscode-extension run package` | PASS; prepublish includes TypeScript compilation |
| `npm --prefix vscode-extension run lint` | PASS |
| `pwsh -NoProfile -File scripts\validate-frontmatter.ps1` | PASS |
| `pwsh -NoProfile -File scripts\validate-references.ps1` | PASS; 1,305 local links, zero broken |
| `pwsh -NoProfile -File scripts\install-manifest.ps1 -Action verify -Strict` | PASS; 365 files, zero missing or modified |
| `node vscode-extension\scripts\copy-assets.js --check --json` | PASS; zero mismatches |
| `git diff --check` | PASS; Git emitted line-ending conversion notices |
| `npm --prefix vscode-extension audit --omit=dev --json` | PASS; zero reported vulnerabilities |

Direct ZIP inspection confirmed package identity, the compiled extension
entry point, MCP server and SDK, four new runtime scripts and the bundled
release guide. Top-level source, compiled test/E2E directories, lint baseline
and nested VSIX packages were absent.

VSCE reported a file-count/performance advisory (3,818 entries, including
1,667 JavaScript files). Bundle optimization is deferred: no new bundler,
dependency upgrade or packaging exclusion was introduced in this scope.

## Approved focused post-preparation tests

After loop completion, the user approved focused tests:

- `node --test tests\stamp-version.test.js tests\frontier-hve-adoption.test.cjs tests\plugin-architecture.test.cjs tests\cursor-install-manifest.test.cjs`:
  PASS, 10 tests, zero failures.
- From `vscode-extension`, with Git Bash first on PATH:
  `node node_modules\mocha\bin\mocha.js --no-config --require .\out\test\register.js --timeout 60000 out\test\commands\initialize.test.js out\test\commands\adapters.test.js out\test\commands\llmAdapters.test.js out\test\runtime\verificationLoop.test.js`:
  PASS, 70 tests, zero failures.

These are focused regressions, not a full-repository test or coverage result.
The bundled release guide conservatively leaves testing conditional; this
report records the checks executed after the archive was built.

## Not executed

- Full-repository, E2E or coverage suites.
- Interactive extension-host installation, provider authentication or MCP startup.
- Marketplace upload, GitHub release, tag, commit or push.

No claim of full runtime certification is made. The retained compliance,
Bash-selection, registry and mock-audit issues are described in the
[manual release guide](../../guides/RELEASE-9.9.0.md).
