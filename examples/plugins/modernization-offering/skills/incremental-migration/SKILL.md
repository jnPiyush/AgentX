---
name: incremental-migration
description: Strangler fig, branch by abstraction and parallel run patterns for reversible migration.
---

# Incremental migration

1. Pick the slice with the best value-to-coupling ratio first.
2. Put a seam in front of it (facade, router or interface) before moving logic.
3. Run old and new side by side; compare outputs (parallel run) before switching traffic.
4. Switch behind a flag; keep the rollback path until parity holds in production.
5. Remove the legacy path only after the agreed observation window.