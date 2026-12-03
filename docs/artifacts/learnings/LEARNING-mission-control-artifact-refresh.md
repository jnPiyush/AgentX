# Mission Control Artifact Refresh

- 2026-12-02: A computed dashboard fallback is insufficient if no event refreshes
  the model. Mission Control previously watched configuration but not the plans,
  issues and loop artifacts agents update. Bind debounced artifact watchers to
  the open dashboard, resolve private-state locations, and dispose/rebind them
  with panel and workspace lifecycle. Evidence: Mission Control provider and
  authored chat-driven regression cases in this change.
- 2026-12-02: Saved feature pass flags can outlive their source implementation.
  This ask marked F2 passed while its branch still pointed at F1 and lacked the
  dedicated chat test. Check source and current evidence before resuming; do not
  report a historical flag as a fresh passing test.