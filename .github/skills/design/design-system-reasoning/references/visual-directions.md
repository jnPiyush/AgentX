<!--
Source: Visual-direction starter set distilled from the "five schools,
twenty design philosophies" framing in alchaincyf/huashu-design, via
nexu-io/open-design (Apache-2.0). See repository NOTICE.
-->

# Visual Directions Reference

Pick exactly one direction per project unless the brief requires a hybrid. A
direction is wrong when it violates audience expectation (for example D4 for a
bank), cannot meet WCAG AA, or collides with the extracted brand spec. Record why
a direction was rejected.

## Palettes

OKLch values `L C H`, light / dark.

| Dir | `--bg` | `--surface` | `--text` | `--muted` | `--accent` |
|-----|--------|-------------|----------|-----------|------------|
| D1 | 98% 0.005 80 / 16% 0.01 80 | 95% 0.01 80 / 20% 0.012 80 | 18% 0.02 80 / 92% 0.01 80 | 48% 0.02 80 / 68% 0.01 80 | 40% 0.12 30 / 70% 0.14 30 |
| D2 | 99% 0.003 250 / 14% 0.008 250 | 97% 0.005 250 / 18% 0.01 250 | 20% 0.015 260 / 94% 0.008 250 | 50% 0.015 260 / 70% 0.008 250 | 58% 0.16 250 / 72% 0.16 250 |
| D3 | 96% 0.005 220 / 12% 0.01 220 | 93% 0.008 220 / 16% 0.012 220 | 22% 0.02 220 / 92% 0.01 220 | 50% 0.02 220 / 68% 0.012 220 | 70% 0.18 145 / 78% 0.18 145 |
| D4 | 98% 0.005 90 / 10% 0.01 250 | 96% 0.01 90 / 14% 0.012 250 | 10% 0.02 90 / 96% 0.01 90 | - | 68% 0.22 30 / 72% 0.22 30 |
| D5 | 98% 0.012 60 / 20% 0.015 50 | 95% 0.018 55 / 24% 0.02 50 | 22% 0.03 40 / 94% 0.015 60 | 50% 0.03 40 / 72% 0.015 60 | 70% 0.16 40 / 76% 0.16 40 |

## D1. Editorial Monocle
- Use: long-form, content-led, trust-anchored surfaces (publications, research portals, policy sites, doc-heavy SaaS landing pages). Posture: serious, literate, generous whitespace, restrained color.
- Type: serif display (Source Serif, Newsreader, Fraunces) + neutral sans (Inter Tight, Geist); mono for inline code only.
- Cues: column layout; rules and small caps over color; captioned figures; hover is a subtle weight or color shift, not motion.
- Avoid: gradients, neon accents, oversized hero illustration, emoji icons.

## D2. Modern Minimal
- Use: SaaS product UI, dashboards, settings, B2B apps where chrome must recede. Posture: calm, efficient, neutral-first, accent once per screen.
- Type: one geometric sans (Inter, Geist, IBM Plex Sans) at 400/500/600; no display face.
- Cues: 8px grid; outlined cards; 1px hairlines; status colors only on status surfaces; primary CTA is the only filled element on a screen.
- Avoid: shadows above `--elevation-1`; gradient buttons; filled secondary buttons.

## D3. Tech Utility
- Use: developer tools, IaC consoles, observability, terminals, prompt workbenches. Posture: dense, monospace-forward, dark by default, signal over chrome.
- Type: mono for data and identifiers (JetBrains Mono, Geist Mono); neutral sans for chrome (Inter); the mono is the display face.
- Cues: `font-variant-numeric: tabular-nums`; visible keyboard-shortcut hints; small square status chips; charts use one accent plus greys.
- Avoid: pastel palettes; rounded-2xl data tables; emoji status icons.

## D4. Brutalist
- Use: editorial portfolio, creative studio, internal manifesto pages, only when the audience expects character. NEVER for financial, healthcare or compliance surfaces. Posture: opinionated, high contrast, raw.
- Type: one strong display (Space Grotesk, PP Neue Montreal, Sohne) + mono captions.
- Cues: 2-3px borders instead of shadows; oversized type; left-aligned; limited animation; visible grid lines.
- Avoid: gradient washes, glassmorphism, soft pastels, rounded-3xl chips.

## D5. Soft Warm
- Use: consumer wellness, education, community products where warmth is the promise. Posture: friendly, warm, gentle motion.
- Type: humanist or rounded sans (Nunito, Plus Jakarta Sans, DM Sans); optional soft serif headings (Fraunces).
- Cues: 16-24px radii; warm off-white surfaces; soft elevation; spring easing; simple geometric illustration, never AI-generated hand-drawn humans.
- Avoid: stock photos of laughing people, purple/teal gradients, system emoji as iconography.

## Selection Rubric

Score each direction 1-5 on audience fit, content fit, constraint fit (regulated,
dense data, mobile-first), brand fit and accessibility headroom. Highest wins; a
tie goes to the more restrained. Record scores in the design log.
