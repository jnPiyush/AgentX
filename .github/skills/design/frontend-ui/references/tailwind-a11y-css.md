# Tailwind CSS, Accessibility and CSS

## Mobile-first page shell (Tailwind)

Base classes target mobile; `md:`/`lg:` add larger layouts. Pair `dark:` variants
with `darkMode: 'class'` in the config.

```html
<a href="#main" class="sr-only focus:not-sr-only focus:absolute focus:top-4 focus:left-4">Skip to main content</a>
<nav aria-label="Main navigation" class="sticky top-0 z-50 bg-white dark:bg-gray-900 shadow-md">
  <button aria-expanded="false" aria-controls="menu" aria-label="Open menu"
    class="p-2 md:hidden focus:outline-none focus-visible:ring-2 focus-visible:ring-blue-500 focus-visible:ring-offset-2">
    <svg aria-hidden="true" focusable="false"><!-- icon --></svg>
  </button>
  <ul id="menu" role="list" class="hidden md:flex gap-4">
    <li><a href="/" aria-current="page">Home</a></li>
    <li><a href="/about">About</a></li>
  </ul>
</nav>
<main id="main" class="flex flex-col md:flex-row gap-4 md:gap-6 p-4 md:p-6 lg:p-8">
  <aside class="w-full md:w-1/3">Sidebar</aside>
  <section class="w-full md:w-2/3">
    <h1 class="text-2xl md:text-4xl lg:text-5xl font-bold leading-tight">Heading</h1>
    <label for="email" class="block mb-2">Email address <span aria-hidden="true">*</span></label>
    <input id="email" type="email" required aria-describedby="email-hint" class="w-full p-2 border rounded" />
    <p id="email-hint" class="text-sm text-gray-600">Used only for sign-in.</p>
  </section>
</main>
```

## Custom CSS when utilities are not enough

```css
.layout {
  display: grid;
  grid-template-areas: "header header" "sidebar main" "footer footer";
  grid-template-columns: 250px 1fr;
  gap: 1rem;
}
@keyframes fade-in { from { opacity: 0; transform: translateY(10px); } to { opacity: 1; transform: none; } }
.animate-fade-in { animation: fade-in 0.3s ease-out; }
@media (prefers-reduced-motion: reduce) { .animate-fade-in { animation: none; } }
```
