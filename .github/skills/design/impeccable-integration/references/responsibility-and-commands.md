---
description: 'Impeccable and Frontier check ownership, waiver protocol, command vocabulary and pitfalls.'
---

# Responsibility and Commands

MUST read before assigning checks, choosing an intervention, or accepting and
mirroring waivers. Raw detector status and Frontier review decisions stay separate.

## Division of responsibility

Never delete or duplicate a Frontier check because Impeccable has a
similar-sounding command.

| Concern | Owner | Note |
|---------|-------|------|
| Visual slop tells, typography drift, layout rhythm, motion discipline | Impeccable | 59 deterministic rules |
| Design-system conformance (font/color/radius/size outside `DESIGN.md`) | Impeccable | No Frontier equivalent |
| Fabricated metrics, testimonials, trust badges | Frontier | No Impeccable fabrication rules |
| Emoji as iconography, emoji-prefixed headings | Frontier | Frontier is ASCII-only |
| WCAG 2.1 AA: keyboard, focus, ARIA, traps, gestures | Frontier | Impeccable covers contrast, heading order, text sizing only |
| Nielsen H1-H10 severity scoring | Frontier | `/impeccable critique` is not a scored gate; see [Usability Heuristics](../../usability-heuristics/SKILL.md) |
| Visual-regression baselines | Frontier | Impeccable live mode is not snapshot diffing |
| Waivers and rationale | Frontier | One waiver system |

## Waivers: Frontier protocol is authoritative

- Record every accepted finding in the audit report through the
  [anti-slop](../../anti-slop/SKILL.md) Waiver Protocol, with rationale; MUST
  read it before accepting a waiver.
- Impeccable ignores (`impeccable ignores add-value`, `add-file`, inline
  `impeccable-disable`) only mirror an existing Frontier waiver, cited in the
  `--reason` string.
- Never put waivers in `DESIGN.md`: `/impeccable document` regenerates it.
- A rule that always fires and is always waived is a `DESIGN.md` bug; fix it.

## Command vocabulary

All 23 commands run as `/impeccable <command> [target]`.

| Group | Commands |
|-------|----------|
| Setup | `init`, `document`, `extract` |
| Plan | `shape`, `craft` (deprecated alias) |
| Review | `critique`, `audit`, `polish` |
| Intensity | `bolder`, `quieter`, `distill`, `overdrive`, `delight` |
| Craft | `typeset`, `layout`, `colorize`, `animate` |
| Robustness | `harden`, `onboard`, `clarify`, `adapt`, `optimize` |
| Iterate | `live` |

Choosing: wrong but unnamed -> `critique`; boring -> `bolder`; shouting ->
`quieter`; competing ideas -> `distill`; type, spacing or color -> `typeset`,
`layout`, `colorize`; missing empty/error/overflow states -> `harden`,
`onboard`; final pass -> `polish`; native iOS or Android -> `audit` (detector is
web-only).

## Anti-Patterns

- Frontier-only fallback without recording `DEGRADED`.
- Silencing rules upstream so they never reach the audit report.
- Treating the detector as an accessibility audit.
- Bare `npx` in a gate (non-reproducible, supply-chain risk).
- Re-listing deterministic tells in Frontier prose.

## Sources

Impeccable design language and detector by Paul Bakaus:
[upstream repository](https://github.com/pbakaus/impeccable) (Apache-2.0).
Frontier orchestrates, not vendors or forks, the tool; see repository NOTICE.
Upstream [documentation](https://impeccable.style/docs) and
[slop catalogue](https://impeccable.style/slop).
