---
description: 'React and TypeScript specific coding instructions for frontend development.'
applyTo: '**/*.tsx, **/*.jsx, **/components/**, **/hooks/**'
---

# React / TSX

- Function components with typed, destructured props; reusable logic in `use*`
  hooks.
- Server state in TanStack Query; client state in Zustand or Jotai.
- User HTML only through `DOMPurify`; no unsanitized `dangerouslySetInnerHTML`;
  validate forms with `zod`; no secrets or tokens in client code.
- Accessibility: WCAG 2.1 AA (4.5:1 text contrast), semantic elements, alt text,
  keyboard access; test with `axe-core` or `jest-axe`.
- Tests: React Testing Library queried by role or label (test IDs only as a last
  resort), `userEvent`, MSW for network mocking. Coverage 80%+.
