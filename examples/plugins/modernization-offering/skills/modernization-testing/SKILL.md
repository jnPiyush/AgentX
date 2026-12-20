---
name: modernization-testing
description: Characterization and parity testing for migrated behavior.
---

# Modernization testing

1. Capture current behavior as characterization tests before refactoring.
2. Use golden-master files for complex outputs (reports, exports, messages).
3. Run the same suite against legacy and migrated paths; any diff blocks cutover.
4. Add contract tests at every new seam.