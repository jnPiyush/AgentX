# Responsive Images, Forms and Layout Patterns

## Images and loading

```html
<head>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preload" href="hero.avif" as="image">
  <script src="app.js" defer></script>
</head>
<picture>
  <source srcset="photo-800.avif 800w, photo-1200.avif 1200w" type="image/avif" />
  <source srcset="photo-800.webp 800w, photo-1200.webp 1200w" type="image/webp" />
  <img src="photo-800.jpg" srcset="photo-400.jpg 400w, photo-800.jpg 800w, photo-1200.jpg 1200w"
    sizes="(max-width: 768px) 100vw, 800px" width="800" height="450"
    alt="Descriptive alt text" loading="lazy" class="w-full h-auto rounded-lg" />
</picture>
```

Lazy-load only below the fold; give images `width`/`height` to avoid layout shift.

## Form

```html
<form class="max-w-md mx-auto space-y-4">
  <div>
    <label for="name" class="block mb-2 font-medium">Name</label>
    <input id="name" name="name" type="text" required
      class="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-blue-500" />
  </div>
  <div class="flex items-center">
    <input id="terms" name="terms" type="checkbox" required class="w-4 h-4" />
    <label for="terms" class="ml-2">I agree to the terms</label>
  </div>
  <button type="submit" class="w-full px-6 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-300">Submit</button>
</form>
```

## Card grid

```html
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
  <article class="bg-white rounded-lg shadow-md overflow-hidden">
    <img src="card.jpg" alt="" class="w-full h-48 object-cover" />
    <div class="p-6">
      <h3 class="text-xl font-bold mb-2"><a href="/item/1">Card title</a></h3>
      <p class="text-gray-600">Card description</p>
    </div>
  </article>
</div>
```

## Tailwind configuration

`content` must glob every template file or classes are purged.

```js
// tailwind.config.js
module.exports = {
  content: ['./src/**/*.{html,js,jsx,ts,tsx}'],
  darkMode: 'class',
  theme: { extend: { colors: { primary: '#1E40AF' }, fontFamily: { sans: ['Inter', 'sans-serif'] } } },
  plugins: [require('@tailwindcss/forms'), require('@tailwindcss/typography'), require('@tailwindcss/aspect-ratio')],
}
```
