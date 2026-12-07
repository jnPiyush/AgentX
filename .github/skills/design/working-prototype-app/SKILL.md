---
name: "working-prototype-app"
description: 'Build a runnable SPA prototype (Vite, React, Tailwind, Framer Motion, Lucide) with data-driven pages and persisted state; use when static HTML cannot show routing, state or dynamic flows.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-12"
  updated: "2026-05-12"
compatibility:
  agents: ["ux-designer", "engineer", "prototype-auditor"]
  frameworks: ["react", "vite", "tailwind", "framer-motion"]
  output-formats: ["spa", "static-build"]
---

# Working Prototype App

## When to Use
- The prototype needs routing, state that survives reloads, data-driven views or filtering, or an interactive stakeholder demo.

## Why This Is a Skill
Fixes the Frontier prototype stack, folder contract and audit thresholds so SPA
prototypes plug into prototype-audit without rework.

## Prerequisites
- Node.js and npm with registry access; theme tokens from [design-system-reasoning](../design-system-reasoning/SKILL.md).

## Decision Guide
- One page or a short visual flow, or up to 3 click-through screens -> static HTML via [prototype-craft](../prototype-craft/SKILL.md).
- Routing, persisted state, dynamic lists or filtering -> this skill.
- Real backend integration -> a product spike, not a UX prototype. When in doubt, start static.

## Core Rules
- Stack: Vite, React 18, React Router (optional), Tailwind, Framer Motion, Lucide React; Vue, Svelte or Solid allowed with the same structure.
- Folders under `src/`: `components/` (no router hooks), `pages/` (one per route, owns page state), `hooks/` (side effects only in `useEffect`), `lib/`, `data/` (single source of all content), `styles/tokens.css` loaded before the `@tailwind` directives.
- A catch-all `<Route path="*">` 404 page is mandatory.
- Persist UI state with a `useDebouncedStorage(key, initial, delayMs = 250)` hook (lazy read, debounced write, try/catch on quota); never store sensitive data in localStorage.
- Import individual Lucide icons; split heavy routes with `React.lazy` + `Suspense` and a skeleton; initial route under 250 KB gzip.
- Skip link to `<main id="main" tabIndex={-1}>`, global reduced-motion guard, route-level `ErrorBoundary` with a recoverable state.

## Workflow
1. `npm create vite@latest <name> -- --template react-ts`, then `npm install react-router-dom framer-motion lucide-react` and `npm install -D tailwindcss postcss autoprefixer`; `npx tailwindcss init -p`.
2. Point Tailwind at `src/**/*.{ts,tsx,html}`; add tokens to `src/styles/tokens.css`.
3. Put content in `src/data/`; render pages from it.
4. Add routes plus the 404 and the storage hook where state must survive a reload.
5. Verify, then run [prototype-audit](../prototype-audit/SKILL.md) passes 0-9.

## Checklist
- [ ] `npm run build` with zero TypeScript errors and zero Vite warnings
- [ ] Every route plus an invented path checked; axe-core per route
- [ ] Lighthouse on the production preview: Performance >= 85, Accessibility >= 95

## Pitfalls
- Hard-coding lists inside components, importing the whole `lucide-react` namespace, or a blank screen on error.

## Troubleshooting
- Refresh 404s on a static host -> add an SPA rewrite to `index.html`.
- Token utilities missing -> load `tokens.css` before Tailwind and use `bg-[var(--surface)]`.
