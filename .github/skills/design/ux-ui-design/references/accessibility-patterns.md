# Accessibility Implementation Patterns

## WCAG 2.1 AA checklist

- Perceivable: contrast 4.5:1 (3:1 large text); meaningful `alt`; color never the
  only signal; text resizes to 200% without loss.
- Operable: everything keyboard-operable; visible focus; no keyboard traps; skip
  link; adjustable time limits.
- Understandable: `<html lang="...">`; a `<label>` for every input; specific error
  messages; consistent navigation.
- Robust: valid HTML (no duplicate IDs); correct ARIA; screen-reader tested
  (NVDA, VoiceOver); status messages announced via live regions.

## Markup

```html
<a href="#main-content" class="skip-link">Skip to main content</a>
<nav aria-label="Main navigation">...</nav>
<main id="main-content">...</main>
<aside aria-label="Related articles">...</aside>

<label for="email">Email address</label>
<input type="email" id="email" required aria-describedby="email-hint">
<p id="email-hint">Used only for sign-in.</p>

<button type="button" aria-label="Close dialog">
  <svg aria-hidden="true" focusable="false"><!-- X icon --></svg>
</button>

<div role="status" aria-live="polite" class="sr-only">Loading complete. 5 results found.</div>
<div role="alert">Payment failed. Check the card number and try again.</div>
```

## Focus trap

Prefer native `<dialog>` with `showModal()` (inert background, Escape closes).
For a custom modal:

```javascript
function trapFocus(container) {
  container.addEventListener('keydown', (e) => {
    if (e.key !== 'Tab') return;
    const items = container.querySelectorAll('a[href], button:not([disabled]), textarea, input, select, [tabindex]:not([tabindex="-1"])');
    const first = items[0];
    const last = items[items.length - 1];
    if (e.shiftKey && document.activeElement === first) { e.preventDefault(); last.focus(); }
    else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
  });
}
```
