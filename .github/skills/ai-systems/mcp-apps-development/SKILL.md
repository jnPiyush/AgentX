---
name: "mcp-apps-development"
description: 'Build MCP Apps (ext-apps) that render interactive UI inside MCP hosts such as Claude Desktop or VS Code Copilot Chat. Use when a tool needs visual output, dashboards, forms or rich media.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2025-07-15"
  updated: "2025-07-15"
compatibility:
  languages: ["typescript", "javascript"]
  frameworks: ["react", "vue", "svelte", "preact", "solid", "vanillajs"]
  platforms: ["windows", "linux", "macos"]
---

# MCP Apps Development

## When to Use
- MCP tools that show interactive UI (charts, forms, dashboards, maps, video, 3D) inside an AI chat host.
- Migrating OpenAI chat plugins to MCP Apps. Headless servers -> `mcp-server-development`.

## Why This Is a Skill
- New spec ([ext-apps](https://github.com/modelcontextprotocol/ext-apps), 2026-01-26) with classes, linking metadata, bundling and visibility rules models do not know.

## Prerequisites
- Node.js, `@modelcontextprotocol/sdk`, `@modelcontextprotocol/ext-apps`, Vite with `vite-plugin-singlefile`; the ext-apps repo for templates and `examples/basic-host`.

## Decision Guide
- Tool with visual output -> `registerAppTool()` declaring `_meta.ui.resourceUri` (`ui://...`) on the tool definition, plus a resource that renders via `App`.
- Standalone visual resource -> `registerAppResource()`; the host embeds it as an iframe.
- Templates (`ext-apps/templates/`): `basic-server-react` (component-heavy), `-vue`, `-svelte` (smallest bundle), `-preact`, `-solid`, `-vanillajs` (no framework).
- No UI -> `mcp-server-development`.

## Core Rules
- Layers: View `App` (entry `ext-apps`, runs in the iframe, PostMessage transport); Host `AppBridge` (`ext-apps/app-bridge`, embeds iframe, proxies MCP); Server helpers `registerAppTool()` / `registerAppResource()` (`ext-apps/server`).
- The tool definition declares `_meta: { ui: { resourceUri: "ui://..." } }` (on the registered tool, not in the call result); the host loads that `ui://` resource into the iframe.
- Register all handlers (`app.onToolCall`, `app.onResourceRead`, listeners) BEFORE `app.connect()` / `server.connect()`; later ones are missed.
- Resources are self-contained single-file HTML (`vite-plugin-singlefile`); the host loads `srcdoc`, so external `<script src>` / `<link>` never resolve.
- Mark UI-only tools (sort, filter, paginate) app-only so the model cannot call them; model-visible tools are for AI actions.
- Style with host variables (`var(--host-font-family)`, `--host-color`, `--host-background`) and `env(safe-area-inset-*)`.
- Use the `App` transport, never `window.parent` or raw `postMessage`.
- Streaming input: `ontoolinputpartial` in the `onToolCall` options. Fullscreen: `app.requestFullscreen()` / `app.exitFullscreen()` only when content needs it.
- React hooks (`ext-apps/react`): `useApp()`, `useHostStyles()`, `useAutoResize()`, `useDocumentTheme()`.

## Workflow
1. Clone `https://github.com/modelcontextprotocol/ext-apps` and copy a template; add packages with `npm install <pkg>`, not hand-edited versions.
2. Server: register the resource (bundled `dist/index.html`, `mimeType: "text/html"`) and the linked tool.
3. View: build UI with `App` or hooks; pause work off-screen via `IntersectionObserver`.
4. Build the single-file bundle with Vite.
5. Test: `cd ext-apps/examples/basic-host && npm install && npm start`, run your server with `npm run dev`.

## Checklist
- [ ] Tool links a resource via `_meta.ui.resourceUri`; handlers registered before connect
- [ ] Single-file bundle; host CSS variables; app-only tools marked

## Pitfalls
- God-tools mixing model and UI actions; fullscreen on load; timers running while hidden.

## Troubleshooting
- No logs: `console.log` in the iframe is invisible to the host; use `app.sendLog()`.
- Blank iframe: an external script or style reference; rebuild as a single file.
- Handlers never fire: `connect()` ran before registration.
- OpenAI plugin migration: check CSP, replace synchronous `window.chatgpt.*` with async `App` handlers, replace CORS with PostMessage transport.
