# Responsive Design Patterns

Mobile first: base styles target phones; `min-width` queries add layout. Custom
properties cannot be used inside media queries, so breakpoint values are literal.

```css
/* sm 640, md 768, lg 1024, xl 1280, 2xl 1536 */
.container { padding: 1rem; }
.grid { display: grid; gap: var(--space-4); grid-template-columns: 1fr; }

@media (min-width: 640px) { .grid { grid-template-columns: repeat(2, 1fr); } }
@media (min-width: 768px) { .container { padding: 2rem; } }
@media (min-width: 1024px) {
  .container { padding: 3rem; max-width: 1200px; margin: 0 auto; }
  .grid { grid-template-columns: repeat(3, 1fr); }
}

/* Breakpoint-free alternative */
.grid-auto { display: grid; gap: var(--space-4); grid-template-columns: repeat(auto-fit, minmax(min(100%, 300px), 1fr)); }
```
