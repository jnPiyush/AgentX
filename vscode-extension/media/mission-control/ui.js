'use strict';
// Mission Control webview helpers: safe DOM building (text nodes only, never HTML strings) and line icons.
(function (root) {
  const SVG_NS = 'http://www.w3.org/2000/svg';
  const ICONS = {
    refresh: ['M20 5v5h-5M4 19v-5h5', 'M19 9A7 7 0 0 0 6.3 6.3M4.9 15a7 7 0 0 0 12.8 2.7'],
    expand: ['M14 4h6v6', 'M10 20H4v-6', 'M20 4l-7 7', 'M4 20l7-7'],
    check: ['m5 12.5 4.5 4.5L19 7'],
    alert: ['M12 3.5 2.5 20h19Z', 'M12 10v4.5', 'M12 17.2v.1'],
    info: [{ cx: 12, cy: 12, r: 9 }, 'M12 11v6', 'M12 7.5v.1'],
    clock: [{ cx: 12, cy: 12, r: 9 }, 'M12 7v5l3 2'],
    map: ['M9 4.5 3.5 6.5v13l5.5-2 6 2 5.5-2v-13l-5.5 2Z', 'M9 4.5v13m6-11v13'],
    flag: ['M5.5 21V4', 'M5.5 4.5h11l-2 4 2 4h-11'],
    loop: ['M17 2.5l3 3-3 3', 'M4 11.5v-1a5 5 0 0 1 5-5h11', 'M7 21.5l-3-3 3-3', 'M20 12.5v1a5 5 0 0 1-5 5H4'],
    eye: ['M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z', { cx: 12, cy: 12, r: 3 }],
    list: ['M9 6.5h11M9 12h11M9 17.5h11', 'M4.5 6.5h.1M4.5 12h.1M4.5 17.5h.1'],
    box: ['m12 3 8.5 4.7v8.6L12 21l-8.5-4.7V7.7Z', 'm3.5 7.7 8.5 4.7 8.5-4.7M12 12.4V21'],
    gear: [{ cx: 12, cy: 12, r: 3.2 }, 'M12 2.5v3m0 13v3M2.5 12h3m13 0h3M5.3 5.3l2.1 2.1m9.2 9.2 2.1 2.1M5.3 18.7l2.1-2.1m9.2-9.2 2.1-2.1'],
    home: ['M3.5 11 12 4l8.5 7', 'M5.5 9.5V20h13V9.5'],
    terminal: ['m5 7.5 4.5 4.5L5 16.5', 'M12 17h7'],
    copy: ['M8 8h11v12H8Z', 'M5 16V4h11'],
    chat: ['M4 4.5h16v11.5H9.5L4 20.5Z'],
    file: ['M6 2.5h8l4 4V21.5H6Z', 'M14 2.5V7h4'],
    chevron: ['m9.5 6 6 6-6 6'],
    play: ['M7 4.5v15l12-7.5Z'],
    plus: ['M12 5v14M5 12h14'],
    search: [{ cx: 11, cy: 11, r: 6.5 }, 'm20 20-4.3-4.3'],
    dot: [{ cx: 12, cy: 12, r: 4 }],
    circle: [{ cx: 12, cy: 12, r: 8 }],
    pulse: ['M2.5 12h4l2.5-6 5 12 2.5-6h5'],
    graph: [{ cx: 6, cy: 6, r: 2.5 }, { cx: 18, cy: 8, r: 2.5 }, { cx: 9, cy: 18, r: 2.5 }, 'M8.4 6.4l7.1 1.2M6.6 8.4l1.8 7.2M16.4 10l-5.7 6.2'],
    download: ['M12 4v11', 'm7 10.5 5 5 5-5', 'M5 20h14'],
    power: ['M12 3v8', 'M7 6.3a7 7 0 1 0 10 0'],
    trash: ['M4.5 6.5h15', 'M9.5 6.5V4h5v2.5', 'm6.5 6.5 1 14h9l1-14'],
  };

  /** Build an element. Strings and numbers become text nodes; null/false children are skipped. */
  function h(tag, attrs, ...children) {
    const node = document.createElement(tag);
    for (const [key, value] of Object.entries(attrs || {})) {
      if (value === undefined || value === null || value === false) continue;
      if (key === 'on') { for (const [type, handler] of Object.entries(value)) node.addEventListener(type, handler); continue; }
      if (key === 'dataset') { Object.assign(node.dataset, value); continue; }
      node.setAttribute(key, value === true ? '' : String(value));
    }
    append(node, children);
    return node;
  }

  function append(node, children) {
    for (const child of children.flat(Infinity)) {
      if (child === undefined || child === null || child === false) continue;
      node.appendChild(child instanceof Node ? child : document.createTextNode(String(child)));
    }
    return node;
  }

  /** Return a decorative line icon (hidden from screen readers). */
  function icon(name, extra) {
    const svg = document.createElementNS(SVG_NS, 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('aria-hidden', 'true');
    svg.setAttribute('focusable', 'false');
    svg.setAttribute('class', `icon${extra ? ` ${extra}` : ''}`);
    for (const part of ICONS[name] || ICONS.dot) {
      const shape = typeof part === 'string' ? document.createElementNS(SVG_NS, 'path') : document.createElementNS(SVG_NS, 'circle');
      if (typeof part === 'string') shape.setAttribute('d', part);
      else { shape.setAttribute('cx', String(part.cx)); shape.setAttribute('cy', String(part.cy)); shape.setAttribute('r', String(part.r)); }
      svg.appendChild(shape);
    }
    return svg;
  }

  /** A button that sends one action to the host. kind: primary | secondary | icon | link. */
  function button(label, onClick, options) {
    const opts = options || {};
    const kind = opts.kind || 'secondary';
    return h('button', {
      type: 'button',
      id: opts.id,
      class: `btn ${kind}`,
      title: opts.title || (kind === 'icon' ? label : undefined),
      'aria-label': kind === 'icon' ? label : opts.ariaLabel,
      disabled: opts.disabled,
      on: { click: onClick },
    }, opts.icon ? icon(opts.icon) : null, kind === 'icon' ? null : h('span', null, label));
  }

  function plural(value, noun) { return `${value} ${noun}${value === 1 ? '' : 's'}`; }

  /** Relative time such as "5 min ago"; empty for missing or invalid timestamps. */
  function ago(iso, now) {
    const at = Date.parse(iso || '');
    if (!Number.isFinite(at)) return '';
    const minutes = Math.max(0, Math.round((now - at) / 60000));
    if (minutes < 1) return 'just now';
    if (minutes < 60) return `${minutes} min ago`;
    const hours = Math.round(minutes / 60);
    return hours < 48 ? `${hours} h ago` : `${Math.round(hours / 24)} d ago`;
  }

  function pill(text, tone) { return h('span', { class: `pill${tone ? ` ${tone}` : ''}` }, text); }

  /** Labelled section with an optional count badge. */
  function section(label, children, options) {
    const opts = options || {};
    return h('section', { class: `block${opts.className ? ` ${opts.className}` : ''}`, 'aria-label': label },
      h('h2', { class: 'section-label' }, label, opts.count !== undefined ? h('span', { class: 'count' }, String(opts.count)) : null),
      children);
  }

  /** A <details> whose open state is kept in ui.open only while it differs from defaultOpen. */
  function disclosure(key, defaultOpen, ui, act, attrs, ...children) {
    const open = ui.open && key in ui.open ? ui.open[key] : defaultOpen;
    const details = h('details', Object.assign({}, attrs, { open, dataset: { key } }), ...children);
    details.addEventListener('toggle', () => {
      const value = Object.assign({}, ui.open);
      if (details.open === defaultOpen) delete value[key]; else value[key] = details.open;
      act('remember', { key: 'open', value });
    });
    return details;
  }

  root.mcUi = { h, append, icon, button, plural, ago, pill, section, disclosure };
})(typeof window === 'undefined' ? globalThis : window);
