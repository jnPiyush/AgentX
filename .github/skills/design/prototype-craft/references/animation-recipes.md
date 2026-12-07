---
description: 'Conditional motion recipes with reduced-motion handling for HTML/CSS and React prototypes.'
---

# Animation Recipes

MUST read before adding motion. Target `DESIGN.md`, product posture, WCAG 2.1 AA
and [anti-slop](../../anti-slop/SKILL.md) override these examples.

## Rules

- Duration 200-280 ms (cap micro-interactions at 280 ms); longer needs a reason.
- Easing `cubic-bezier(0.2, 0, 0, 1)` (emphasised) or `cubic-bezier(0.4, 0, 0.2, 1)` (standard); never linear for UI motion.
- Every recipe honors `prefers-reduced-motion: reduce`, via the global guard in
  [theme presets](../../design-system-reasoning/references/theme-presets.md) or a runtime check.
- Animate `transform` and `opacity` only, never `width`/`height`/`top`/`left`.
- Hover scale <= 1.03, tap >= 0.97; springs only on delight surfaces, not form controls.
- Modals: pair `AnimatePresence` with a focus trap (mandatory). No auto-playing video or carousels.
- Scroll reveal suits long marketing pages, not dashboards where data must appear instantly.

## Framer Motion: page entrance with staggered children

```jsx
import { motion, useReducedMotion } from "framer-motion";

const ease = [0.2, 0, 0, 1];
const page = { initial: { opacity: 0, y: 8 }, animate: { opacity: 1, y: 0, transition: { duration: 0.24, ease, staggerChildren: 0.04 } } };
const item = { initial: { opacity: 0, y: 6 }, animate: { opacity: 1, y: 0, transition: { duration: 0.22, ease } } };

export function CardPage({ items }) {
  const reduce = useReducedMotion();
  return (
    <motion.ul variants={reduce ? {} : page} initial="initial" animate="animate">
      {items.map((it) => (
        <motion.li key={it.id} variants={reduce ? {} : item}>
          <motion.button whileHover={reduce ? undefined : { scale: 1.02 }} whileTap={reduce ? undefined : { scale: 0.98 }}
            transition={{ type: "spring", stiffness: 380, damping: 28 }}>{it.label}</motion.button>
        </motion.li>
      ))}
    </motion.ul>
  );
}
```

## Vanilla: scroll reveal, skeleton shimmer, live pulse

```js
function revealOnScroll(selector = "[data-reveal]") {
  const els = document.querySelectorAll(selector);
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) {
    els.forEach((el) => el.classList.add("is-revealed"));
    return;
  }
  const io = new IntersectionObserver((entries) => {
    for (const e of entries) if (e.isIntersecting) { e.target.classList.add("is-revealed"); io.unobserve(e.target); }
  }, { rootMargin: "0px 0px -10% 0px", threshold: 0.1 });
  els.forEach((el) => io.observe(el));
}
```

```css
[data-reveal] { opacity: 0; transform: translateY(8px);
  transition: opacity 220ms var(--ease-emphasised), transform 220ms var(--ease-emphasised); }
[data-reveal].is-revealed { opacity: 1; transform: none; }

.skeleton {
  background: linear-gradient(90deg, var(--surface-sunken) 0%, var(--surface) 50%, var(--surface-sunken) 100%);
  background-size: 200% 100%;
  animation: shimmer 1200ms linear infinite;
}
@keyframes shimmer { to { background-position: -200% 0; } }

.pulse-dot { position: relative; }
.pulse-dot::after { content: ""; position: absolute; inset: 0; border-radius: 9999px;
  animation: pulse 1.6s var(--ease-emphasised) infinite; }
@keyframes pulse {
  0% { box-shadow: 0 0 0 0 var(--brand); opacity: 0.6; }
  70%, 100% { box-shadow: 0 0 0 12px transparent; opacity: 0; }
}
```

The global reduced-motion guard collapses shimmer and pulse to static states.
