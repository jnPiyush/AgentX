'use strict';
// Mission Control Visuals page: the graphify code graph of the workspace, drawn as an SVG with a deterministic force layout.
(function (root) {
  const { h, icon, button, plural, ago, pill, section } = root.mcUi;
  const SVG_NS = 'http://www.w3.org/2000/svg';
  const WIDTH = 960;
  const HEIGHT = 540;
  const PALETTE = 8;
  const LABELS = 12;
  const MARGIN = 24;
  const CHAR_WIDTH = 6.2;
  let cached;

  function svg(tag, attrs) {
    const node = document.createElementNS(SVG_NS, tag);
    for (const [key, value] of Object.entries(attrs)) node.setAttribute(key, String(value));
    return node;
  }

  /** Fruchterman-Reingold from a golden-angle spiral: same graph, same picture, no randomness. */
  function layout(nodes, edges) {
    const n = nodes.length;
    const index = new Map(nodes.map((node, i) => [node.id, i]));
    const pos = nodes.map((_, i) => {
      const radius = Math.sqrt((i + 0.5) / Math.max(1, n)) * Math.min(WIDTH, HEIGHT) * 0.45;
      return { x: WIDTH / 2 + radius * Math.cos(i * 2.39996), y: HEIGHT / 2 + radius * Math.sin(i * 2.39996) };
    });
    const links = edges.map(edge => [index.get(edge.source), index.get(edge.target)]).filter(([a, b]) => a !== undefined && b !== undefined);
    const k = Math.sqrt((WIDTH * HEIGHT) / Math.max(1, n)) * 0.7;
    let heat = WIDTH / 10;
    for (let round = 0; round < 160; round++) {
      const move = pos.map(() => ({ x: 0, y: 0 }));
      for (let i = 0; i < n; i++) {
        for (let j = i + 1; j < n; j++) {
          const dx = pos[i].x - pos[j].x;
          const dy = pos[i].y - pos[j].y;
          const push = (k * k) / Math.max(0.01, dx * dx + dy * dy);
          move[i].x += dx * push; move[i].y += dy * push; move[j].x -= dx * push; move[j].y -= dy * push;
        }
      }
      for (const [a, b] of links) {
        const dx = pos[a].x - pos[b].x;
        const dy = pos[a].y - pos[b].y;
        const pull = Math.hypot(dx, dy) / k;
        move[a].x -= dx * pull; move[a].y -= dy * pull; move[b].x += dx * pull; move[b].y += dy * pull;
      }
      pos.forEach((point, i) => {
        move[i].x += (WIDTH / 2 - point.x) * 0.05;
        move[i].y += (HEIGHT / 2 - point.y) * 0.05;
        const length = Math.max(0.1, Math.hypot(move[i].x, move[i].y));
        const step = Math.min(length, heat);
        point.x += (move[i].x / length) * step;
        point.y += (move[i].y / length) * step;
      });
      heat *= 0.97;
    }
    return fit(pos);
  }

  /** Scale the layout into the frame by its 2nd-98th percentile box, so a few outliers cannot shrink the picture. */
  function fit(pos) {
    const pick = (values, share) => values.slice().sort((a, b) => a - b)[Math.min(values.length - 1, Math.floor(values.length * share))];
    const xs = pos.map(point => point.x);
    const ys = pos.map(point => point.y);
    const [minX, maxX, minY, maxY] = [pick(xs, 0.02), pick(xs, 0.98), pick(ys, 0.02), pick(ys, 0.98)];
    const spanX = maxX - minX;
    const spanY = maxY - minY;
    const scaleX = (WIDTH - 2 * MARGIN) / Math.max(1, spanX);
    const scaleY = (HEIGHT - 2 * MARGIN) / Math.max(1, spanY);
    const clamp = (value, size) => Math.min(size - MARGIN / 2, Math.max(MARGIN / 2, value));
    return pos.map(point => ({ x: clamp(spanX < 1 ? WIDTH / 2 : MARGIN + (point.x - minX) * scaleX, WIDTH),
      y: clamp(spanY < 1 ? HEIGHT / 2 : MARGIN + (point.y - minY) * scaleY, HEIGHT) }));
  }

  function positions(graph) {
    const key = JSON.stringify([graph.builtAt, graph.shown.map(node => node.id), graph.edges.length]);
    if (!cached || cached.key !== key) cached = { key, pos: layout(graph.shown, graph.edges) };
    return cached.pos;
  }

  function neighboursOf(graph, id) {
    const ids = new Set(graph.edges.flatMap(edge => (edge.source === id ? [edge.target] : edge.target === id ? [edge.source] : [])));
    return graph.shown.filter(node => ids.has(node.id));
  }

  /** The drawing is for the eye; the hub, search and neighbour lists are the keyboard and screen-reader way in. */
  function drawing(graph, selected, act, ui) {
    const pos = positions(graph);
    const groupIndex = new Map(graph.groups.map((group, i) => [group.name, i]));
    const at = new Map(graph.shown.map((node, i) => [node.id, pos[i]]));
    const near = new Set(selected ? neighboursOf(graph, selected.id).map(node => node.id) : []);
    const picture = svg('svg', { viewBox: `0 0 ${WIDTH} ${HEIGHT}`, class: 'graph', role: 'img',
      'aria-label': `Code graph: ${plural(graph.shown.length, 'node')} and ${plural(graph.edges.length, 'link')} shown` });
    for (const edge of graph.edges) {
      const a = at.get(edge.source);
      const b = at.get(edge.target);
      const lit = selected && (edge.source === selected.id || edge.target === selected.id);
      picture.appendChild(svg('line', { x1: a.x.toFixed(1), y1: a.y.toFixed(1), x2: b.x.toFixed(1), y2: b.y.toFixed(1), class: lit ? 'edge lit' : 'edge' }));
    }
    const labelled = new Set(graph.shown.slice(0, LABELS).map(node => node.id));
    const placed = [];
    const label = (node, point, force) => {
      const text = node.label.length > 28 ? `${node.label.slice(0, 27)}...` : node.label;
      const width = text.length * CHAR_WIDTH;
      const left = point.x + 8 + width > WIDTH - 4;
      const box = { x1: left ? point.x - 8 - width : point.x + 8, y1: point.y - 9, y2: point.y + 4 };
      box.x2 = box.x1 + width;
      if (!force && placed.some(other => box.x1 < other.x2 && other.x1 < box.x2 && box.y1 < other.y2 && other.y1 < box.y2)) return null;
      placed.push(box);
      const element = svg('text', { x: (left ? point.x - 8 : point.x + 8).toFixed(1), y: (point.y + 4).toFixed(1), class: 'node-label', 'text-anchor': left ? 'end' : 'start' });
      element.textContent = text;
      return element;
    };
    const labels = [];
    if (selected) labels.push(label(selected, at.get(selected.id), true));
    graph.shown.forEach((node, i) => {
      const group = groupIndex.get(node.group) ?? PALETTE;
      const state = selected && node.id === selected.id ? ' selected' : near.has(node.id) ? ' near' : '';
      const dot = svg('circle', { cx: pos[i].x.toFixed(1), cy: pos[i].y.toFixed(1), r: (3 + Math.min(9, Math.sqrt(node.degree) * 1.4)).toFixed(1),
        class: `node g${group < PALETTE ? group : 'x'}${state}` });
      dot.appendChild(svg('title', {})).textContent = `${node.label} (${plural(node.degree, 'link')})`;
      dot.addEventListener('click', () => act('exploreGraph', { id: node.id }));
      picture.appendChild(dot);
      if ((labelled.has(node.id) || state === ' near') && state !== ' selected') labels.push(label(node, pos[i], false));
    });
    labels.filter(Boolean).forEach(text => picture.appendChild(text));
    const zoom = h('input', { type: 'range', min: '100', max: '300', step: '25', value: ui.zoom || 100, 'aria-label': 'Graph zoom' });
    const value = h('output', null, `${zoom.value}%`);
    const resize = () => {
      picture.style.width = `${zoom.value}%`;
      value.textContent = `${zoom.value}%`;
    };
    const update = () => { resize(); act('remember', { key: 'zoom', value: zoom.value }); };
    zoom.addEventListener('input', update);
    resize();
    return [h('div', { class: 'toolbar graph-zoom' }, h('span', { class: 'muted' }, `${graph.shown.length} of ${graph.matches ?? graph.nodes} nodes / ${graph.edges.length} visible links`),
      h('span', { class: 'spacer' }), zoom, value, button('Fit graph', () => { zoom.value = '100'; update(); }, { kind: 'icon', icon: 'expand' })),
    h('div', { class: 'graph-wrap', tabindex: '0', role: 'region', 'aria-label': 'Code map' }, picture)];
  }

  function nodeButton(node, act) {
    return button(node.label, () => act('exploreGraph', { id: node.id }), { kind: 'link', title: node.file || node.group });
  }

  function nodePanel(graph, selected, act) {
    if (!selected) return section(graph.view?.query ? 'Matches' : 'Most connected',
      h('ul', { class: 'rows graph-list' }, graph.shown.map(node => h('li', null, nodeButton(node, act),
        h('span', { class: 'muted' }, node.file || node.group), pill(plural(node.degree, 'link'))))), { count: graph.shown.length });
    const nodes = new Map(graph.shown.map(node => [node.id, node]));
    const links = (label, from, to) => {
      const edges = graph.edges.filter(edge => edge[from] === selected.id);
      return [h('h3', { class: 'section-label' }, `${label} (${edges.length})`),
        edges.length ? h('ul', { class: 'rows graph-list' }, edges.map(edge => h('li', null,
          nodeButton(nodes.get(edge[to]), act), h('span', { class: 'muted' }, edge.relation || 'Linked')))) : null];
    };
    return section('Connections', [h('p', { id: 'node-detail', class: 'task-title', tabindex: '-1' }, selected.label),
      h('dl', { class: 'facts' }, h('dt', null, 'Group'), h('dd', null, selected.group), h('dt', null, 'Links'), h('dd', null, String(selected.degree)),
        h('dt', null, 'File'), h('dd', null, selected.file ? button(selected.file, () => act('openFile', { path: selected.file }), { kind: 'link', icon: 'file' }) : 'none')),
      links('Incoming shown', 'target', 'source'), links('Outgoing shown', 'source', 'target')]);
  }

  function finder(graph, act, ui) {
    const query = graph.view?.query || '';
    const search = h('input', { type: 'search', id: 'node-search', class: 'search', maxlength: '120', placeholder: 'Symbol, file or group', 'aria-label': 'Search code graph', value: ui.graphDraft ?? query });
    const submit = () => act('exploreGraph', { query: search.value });
    search.addEventListener('input', () => act('remember', { key: 'graphDraft', value: search.value }));
    search.addEventListener('keydown', event => { if (event.key === 'Enter' && !event.isComposing) submit(); });
    return h('div', { class: 'toolbar' }, search, button('Search', submit, { icon: 'search' }),
      graph.view?.focus && query ? button('Back to matches', () => act('exploreGraph', { query }), { kind: 'link' }) : null,
      graph.view?.focus || query ? button('All hubs', () => act('exploreGraph', { query: '' }), { icon: 'graph' }) : null);
  }

  function legend(graph) {
    return h('ul', { class: 'legend' }, graph.groups.slice(0, PALETTE).map((group, i) => h('li', null, h('span', { class: `swatch g${i}`, 'aria-hidden': 'true' }),
      `${group.name} (${group.count})`)), graph.groups.length > PALETTE ? h('li', null, h('span', { class: 'swatch gx', 'aria-hidden': 'true' }), 'other groups') : null);
  }

  function status(graph, act, now) {
    const actions = [graph.installed ? button(graph.built ? 'Rebuild graph' : 'Build graph', () => act('buildGraph'), { kind: graph.built ? 'secondary' : 'primary', icon: 'play', id: 'graph-build' })
      : button('Install graphify', () => act('installGraphify'), { kind: 'primary', icon: 'download', id: 'graph-install' }),
    graph.built ? button('Open graph.json', () => act('openFile', { path: graph.graphFile }), { icon: 'file' }) : null];
    const text = graph.built ? `${plural(graph.nodes, 'node')} / ${plural(graph.links, 'link')} / Built ${ago(graph.builtAt, now)}`
      : graph.installed ? 'No graph yet. Building reads the code only (no docs or media) and keeps graph.json in Frontier\'s state folder.'
        : 'graphify maps files, symbols and their links into a graph. Installation requires your confirmation and may also install uv.';
    return section('Code graph', [h('div', { class: 'review-line' }, 'graphify ', pill(graph.installed ? 'available' : 'not found', graph.installed ? 'good' : 'warn')),
      h('p', { class: 'muted' }, text), graph.error ? h('div', { class: 'notice error' }, icon('alert'), h('div', null, graph.error)) : null, h('div', { class: 'actions' }, actions)]);
  }

  /** Visuals page: graph status and actions, the drawing with its legend, then a node panel and hub finder. */
  function page(model, act, ui) {
    if (!model.workspace || model.availability === 'untrusted') return root.mcViews.unavailable(model, act);
    const graph = model.graph;
    if (!graph) return h('p', { class: 'muted loading', role: 'status' }, 'Looking for the code graph...');
    const now = Date.parse(model.generatedAt) || Date.now();
    if (!graph.built) return status(graph, act, now);
    const selected = graph.shown.find(node => node.id === graph.view?.focus);
    return [status(graph, act, now), finder(graph, act, ui), graph.shown.length
      ? h('div', { class: 'map-layout' }, h('div', { class: 'map-main' }, drawing(graph, selected, act, ui), legend(graph)), nodePanel(graph, selected, act))
      : h('p', { class: 'muted', role: 'status' }, graph.nodes ? 'No matching nodes.' : 'The graph has no nodes.')];
  }

  root.mcVisuals = { page, layout };
})(typeof window === 'undefined' ? globalThis : window);
