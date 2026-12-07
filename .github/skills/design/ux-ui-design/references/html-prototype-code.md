# HTML/CSS Prototype Code Reference

One complete, accessible single-file skeleton: page shell, token-driven component
CSS, a native `<dialog>` form and minimal JS. `styles/tokens.css` holds the custom
properties from [prototype tokens](../../prototype-craft/assets/prototype-tokens.css);
components never hardcode values. Split into `css/` and `js/` files for larger
prototypes. Replace bracketed text with real or honestly labeled placeholder content.

```html
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Projects - [Product] prototype</title>
  <link rel="stylesheet" href="styles/tokens.css">
  <style>
    *, *::before, *::after { box-sizing: border-box; }
    body { margin: 0; font-family: var(--font-sans); font-size: var(--text-base); line-height: var(--leading-normal);
      color: var(--color-neutral-900); background: var(--color-neutral-50); }
    .skip-link { position: absolute; left: var(--space-4); top: -100px; }
    .skip-link:focus { top: var(--space-4); }
    .navbar { display: flex; flex-wrap: wrap; gap: var(--space-4); align-items: center; justify-content: space-between;
      padding: var(--space-3) var(--space-4); background: var(--color-neutral-0); border-bottom: 1px solid var(--color-neutral-200); }
    .navbar ul { display: flex; gap: var(--space-4); list-style: none; margin: 0; padding: 0; }
    [aria-current="page"] { font-weight: 600; text-decoration: underline; }
    main { max-width: 1200px; margin: 0 auto; padding: var(--space-4); }
    .grid { display: grid; gap: var(--space-4); grid-template-columns: repeat(auto-fit, minmax(min(100%, 280px), 1fr)); }
    .card { background: var(--color-neutral-0); border: 1px solid var(--color-neutral-200); border-radius: var(--radius-lg); padding: var(--space-6); }
    .btn { min-height: 44px; padding: var(--space-2) var(--space-4); border: 1px solid transparent; border-radius: var(--radius-md);
      font: inherit; cursor: pointer; transition: background-color var(--duration-fast) var(--ease-out); }
    .btn-primary { background: var(--color-primary-600); color: var(--color-neutral-0); }
    .btn-secondary { background: var(--color-neutral-0); border-color: var(--color-neutral-300); color: var(--color-neutral-900); }
    .btn:disabled { opacity: 0.5; cursor: not-allowed; }
    :focus-visible { outline: 2px solid var(--color-primary-600); outline-offset: 2px; }
    .field { display: grid; gap: var(--space-1); margin-bottom: var(--space-4); }
    .field input { min-height: 44px; padding: var(--space-2) var(--space-3); border: 1px solid var(--color-neutral-300);
      border-radius: var(--radius-md); font: inherit; }
    .field input[aria-invalid="true"] { border-color: var(--color-error); }
    .hint { color: var(--color-neutral-600); font-size: var(--text-sm); }
    .error { color: var(--color-error); font-size: var(--text-sm); }
    dialog { width: min(90vw, 480px); border: none; border-radius: var(--radius-lg); box-shadow: var(--shadow-xl); padding: var(--space-6); }
    dialog::backdrop { background: rgb(0 0 0 / 0.5); }
    @media (prefers-reduced-motion: reduce) { * { transition: none !important; animation: none !important; } }
  </style>
</head>
<body>
  <a class="skip-link" href="#main">Skip to main content</a>
  <header class="navbar">
    <a href="/">[Product]</a>
    <nav aria-label="Main">
      <ul>
        <li><a href="/projects" aria-current="page">Projects</a></li>
        <li><a href="/settings">Settings</a></li>
      </ul>
    </nav>
    <button class="btn btn-primary" type="button" data-open>New project</button>
  </header>

  <main id="main">
    <h1>Projects</h1>
    <p id="status" role="status" aria-live="polite"></p>
    <section aria-labelledby="recent-heading">
      <h2 id="recent-heading">Recent projects</h2>
      <div class="grid">
        <article class="card">
          <h3><a href="/projects/1">[Project name]</a></h3>
          <p>[One-line description from the PRD]</p>
          <p class="hint">Updated [time]</p>
        </article>
      </div>
      <p class="hint" hidden>No projects yet. <button class="btn btn-secondary" type="button" data-open>Create your first project</button></p>
    </section>
  </main>

  <dialog id="new-project" aria-labelledby="new-project-title">
    <form method="dialog" id="new-project-form" novalidate>
      <h2 id="new-project-title">New project</h2>
      <div class="field">
        <label for="project-name">Project name (required)</label>
        <input id="project-name" name="name" required aria-describedby="project-name-hint project-name-error">
        <span id="project-name-hint" class="hint">Shown on the dashboard.</span>
        <span id="project-name-error" class="error"></span>
      </div>
      <button class="btn btn-secondary" type="button" data-close>Cancel</button>
      <button class="btn btn-primary" type="submit">Create project</button>
    </form>
  </dialog>

  <script>
    const dialog = document.getElementById('new-project');
    const form = document.getElementById('new-project-form');
    const projectName = document.getElementById('project-name');
    const nameError = document.getElementById('project-name-error');
    let opener = null;
    document.querySelectorAll('[data-open]').forEach((btn) => btn.addEventListener('click', () => {
      opener = btn;
      dialog.showModal();
    }));
    dialog.querySelector('[data-close]').addEventListener('click', () => dialog.close());
    dialog.addEventListener('close', () => opener?.focus());
    form.addEventListener('submit', (event) => {
      const valid = projectName.value.trim() !== '';
      projectName.setAttribute('aria-invalid', String(!valid));
      nameError.textContent = valid ? '' : 'Enter a project name.';
      if (!valid) { event.preventDefault(); projectName.focus(); return; }
      document.getElementById('status').textContent = `Project "${projectName.value.trim()}" created.`;
    });
  </script>
</body>
</html>
```

`showModal()` makes the page inert, traps focus and closes on Escape; focus
returns to the opener on close. Add loading, error and success states for every
data region before handoff.
