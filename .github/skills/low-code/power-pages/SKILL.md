---
name: "power-pages"
description: 'Author Power Pages site source (pages, templates, snippets, forms, lists, table permissions, web roles) for pac pages; use when generating or securing a Dataverse-backed external portal.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "power-pages", "dataverse", "liquid"]
---

# Power Pages Site Source

## When to Use
- Generating an external, partner or customer portal over Dataverse from a PRD-LOWCODE.
- Adding a page, web template, secured form or list, or reviewing permissions before go-live.

## Why This Is a Skill
The site is Dataverse data (`adx_*`/`mspp_*` rows) that `pac pages download` writes to disk as YAML plus content files; this pins that layout, the Liquid objects and the default-deny security model.

## Prerequisites
- `pac` CLI. `pac pages download` and `pac pages upload --path ./<site-root>` talk to an environment and are maker-run against a dev site.

## Decision Guide
- External, lightly privileged audience: Power Pages. Heavy internal CRUD: [model-driven-app](../model-driven-app/SKILL.md).
- One record insert/edit/read: basic form (table + form name + mode). Grid over a view with search, filter, row actions: list (table + view).
- Dataverse-side roles: [security-roles](../security-roles/SKILL.md).

## Core Rules
```text
<site-root>/
  websites/<site>.website.yml
  web-pages/<page>/<page>.webpage.yml        # metadata, parent, page template
  web-pages/<page>/content-pages/<page>.<lang>.webpage.copy.html   # body HTML/Liquid
  web-templates/<name>.webtemplate.yml + <name>.webtemplate.source.html
  content-snippets/<name>.contentsnippet.yml
  basic-forms/<name>.basicform.yml    lists/<name>.list.yml
  table-permissions/<name>.tablepermission.yml    web-roles/<name>.webrole.yml
  page-templates/<name>.pagetemplate.yml
```
- Default deny: no Dataverse access until a table permission grants it and a web role maps users to it; forms, lists and Liquid grant nothing themselves.
- Table permission keys: `adx_name`, `adx_entitylogicalname`, `adx_scope` (Global/Contact/Account/Self/Parent; `756150000` = Global) and privilege flags such as `adx_read: true` (Read/Create/Write/Delete/Append/AppendTo).
- Never give the anonymous web role Global scope with Write or Delete; default to Contact or Account scope.
- Liquid renders server-side with the visitor's web roles. Objects: `page`, `user`, `website`, `request`, `settings`, `snippets`; tags `entityform`, `entitylist` and `{% fetchxml name %}...{% endfetchxml %}` (rows in `name.results.entities`).
- Content snippets are readable per role: no secrets in snippets or Liquid.

## Workflow
1. Write pages, templates and snippets in the layout above.
2. Add a table permission and web role mapping for every table touched.
3. Bind basic forms and lists to their table, form and view.
4. Hand the maker `pac pages upload --path ./<site-root>` for a dev site.

## Checklist
- Every table read or written has a scoped table permission and web role.
- No anonymous Global write or delete; no secrets in snippets.

## Pitfalls
- Treating pages as static files: they are Dataverse rows; round-trip with pac pages.

## Troubleshooting
- Visitors see no data: missing table permission or web role mapping.
- Visitors see other people's rows: scope is Global; switch to Contact or Account.
