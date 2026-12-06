---
name: "core-principles"
description: 'Apply SOLID, DRY, KISS and YAGNI and the standard layered C# project layout; use when refactoring, reviewing design quality, setting up project structure, or organizing modules.'
user-invocable: false
metadata:
 author: "Frontier"
 version: "2.1.0"
 created: "2025-01-15"
 updated: "2026-02-27"
compatibility:
 languages: ["csharp"]
---

# Core Principles and Code Organization

## When to Use
- Reviewing or refactoring code for maintainability, coupling or testability.
- Setting up a new C# solution or reorganizing modules and namespaces.
- Deciding whether an abstraction or pattern is justified.

## Why This Is a Skill
Pins the house project layout and naming and the judgment calls (when to abstract, when
to tolerate duplication) so reviews apply one standard; patterns live in references.

## Prerequisites
No prerequisites.

## Decision Guide
- New project -> `src/MyApp.Api`, `MyApp.Core`, `MyApp.Infrastructure`, `MyApp.Shared`; tests mirror as `tests/MyApp.<Layer>.Tests`.
- Class has several reasons to change -> split by responsibility.
- Behavior varies by type -> interface + implementations, not if/else chains.
- Hard to test -> inject abstractions through the constructor.
- Circular dependency -> invert it with an interface in Core.
- Second near-duplicate appears -> wait for a clear pattern before extracting.

## Core Rules
- Core holds domain and interfaces and references nothing in Infrastructure.
- Constructor injection only; no service locator or static global container.
- Prefer composition; flag inheritance deeper than 3 levels.
- Build only what is needed now (YAGNI); no factories or plugins for one implementation.
- Naming: PascalCase types, methods, properties and constants; `I` prefix for interfaces; camelCase locals; `_camelCase` private fields.
- Files over 500 lines or constructors with many parameters are split signals.

## Workflow
1. Identify the concern (responsibility, coupling, duplication, structure).
2. Route it through the Decision Guide and pick the smallest change.
3. Refactor behind existing tests; add tests where seams are new.
4. Confirm dependencies still point inward toward Core.

## Checklist
- [ ] Each class has one reason to change.
- [ ] No Core -> Infrastructure reference; dependencies injected.
- [ ] No speculative abstraction; naming follows the rules above.

## Pitfalls
- God classes, premature DRY with flag parameters, copy-paste classes.
- Patterns applied for their own sake (KISS violation).

## Troubleshooting
- Over-engineered design -> collapse to the concrete case until a second one exists.
- Feature code scattered across layers -> group by feature folders inside each layer.
- Too many constructor parameters -> introduce a facade or split the class.

## References
- [references/design-patterns.md](references/design-patterns.md)
- [references/code-org-patterns.md](references/code-org-patterns.md)
