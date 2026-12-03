'use strict';
// Mission Control Telemetry page: per-request activity of a Copilot chat, read from its local transcript. Token figures are estimates.
(function (root) {
  const { h, icon, button, plural, ago, pill, section } = root.mcUi;
  const GROUP_LABEL = {
    reads: 'File reads', skills: 'Skill reads', searches: 'Searches', edits: 'Edits', commands: 'Commands', subagents: 'Sub-agents',
    web: 'Web and browser', questions: 'Questions to you', images: 'Images', other: 'Other tools',
  };

  const short = n => (n >= 10000 ? `${Math.round(n / 1000)}k` : n >= 1000 ? `${(n / 1000).toFixed(1)}k` : String(n));
  const took = ms => (ms >= 3600000 ? `${(ms / 3600000).toFixed(1)} h` : ms >= 60000 ? `${Math.round(ms / 60000)} min` : `${Math.round(ms / 1000)} s`);
  const tokensOf = request => request.promptTokens + request.replyTokens + request.groups.reduce((sum, group) => sum + group.tokens, 0);
  /** Size a bar through the CSSOM (allowed by the CSP, unlike inline style attributes). */
  const sized = (node, property, percent) => { node.style[property] = `${percent}%`; return node; };

  function tiles(rows) {
    return h('div', { class: 'tiles' }, rows.map(([label, value, tone]) => h('div', { class: `tile${tone ? ` tone-${tone}` : ''}` },
      h('span', { class: 'tile-value' }, value), h('span', { class: 'tile-label' }, label))));
  }

  /** One bar per request (estimated tokens); each bar is a button, so the chart is also the keyboard way to pick a request. */
  function chart(requests, selected, act) {
    const max = Math.max(1, ...requests.map(tokensOf));
    return h('div', { class: 'bars', role: 'group', 'aria-label': 'Requests by estimated tokens' }, requests.map(request => h('button', {
      type: 'button', id: `req-${request.index}`, class: `bar${request.index === selected.index ? ' selected' : ''}${request.failures ? ' failed' : ''}`,
      'aria-pressed': request.index === selected.index ? 'true' : 'false',
      'aria-label': `Request ${request.index}: about ${short(tokensOf(request))} tokens, ${plural(request.toolCalls, 'tool call')}`,
      title: `#${request.index} ${request.prompt}`,
      on: { click: () => act('local', { state: { request: request.index }, focus: `#req-${request.index}` }) },
    }, sized(h('span', { class: 'bar-fill' }), 'height', Math.max(4, Math.round(tokensOf(request) / max * 100))))));
  }

  /** Horizontal bars of what this request put into the context, largest first. */
  function contextBars(request) {
    const rows = [['Your prompt', request.promptTokens, 1], ['Replies', request.replyTokens, 0], ...request.groups.map(group => [GROUP_LABEL[group.group] || group.group, group.tokens, group.calls])]
      .filter(([, tokens]) => tokens > 0).sort((a, b) => b[1] - a[1]);
    const max = Math.max(1, ...rows.map(([, tokens]) => tokens));
    return h('ul', { class: 'hbars' }, rows.map(([label, tokens, calls]) => h('li', null,
      h('span', { class: 'hbar-label' }, label), h('span', { class: 'meter' }, sized(h('span', { class: 'fill' }), 'width', Math.max(2, Math.round(tokens / max * 100)))),
      h('span', { class: 'hbar-value' }, `~${short(tokens)}`, calls > 1 ? h('span', { class: 'muted' }, ` (${calls})`) : null))));
  }

  function detail(request, act) {
    const files = request.filesRead.slice(0, 12);
    return [section(`Request ${request.index}`, [h('blockquote', { class: 'prompt' }, request.prompt || '(no text)'),
      tiles([['time', took(request.durationMs)], ['model turns', String(request.turns)], ['tool calls', String(request.toolCalls)],
        ['failed calls', String(request.failures), request.failures ? 'warn' : ''], ['tokens (est.)', `~${short(tokensOf(request))}`]])], { className: 'wide' }),
    h('div', { class: 'grid' }, section('Where the tokens went (est.)', [contextBars(request),
      h('p', { class: 'muted note' }, 'Counts your prompt, replies, tool inputs and the size of files read. Other tool outputs are not in the transcript.')]),
      section('Skills and files read', [request.skills.length ? h('div', { class: 'chips' }, request.skills.map(name => pill(name, 'good')))
        : h('p', { class: 'muted' }, 'No skills were read in this request.'),
      files.length ? h('ul', { class: 'rows' }, files.map(file => h('li', null, h('span', { class: 'grow clamp', title: file }, file.split(/[\\/]/).slice(-2).join('/')),
        button(`Open ${file}`, () => act('openFile', { path: file }), { kind: 'icon', icon: 'file' })))) : null],
      { count: request.skills.length + request.filesRead.length }))];
  }

  function sessionPicker(telemetry, act, now) {
    const select = h('select', { class: 'search', id: 'session', 'aria-label': 'Chat' }, telemetry.sessions.map(session => h('option',
      { value: session.id, selected: session.id === telemetry.sessionId }, `${session.title} (${ago(session.updatedAt, now)})`)));
    select.addEventListener('change', () => act('selectSession', { id: select.value }));
    return h('div', { class: 'toolbar' }, h('label', { for: 'session' }, 'Chat'), select, h('span', { class: 'spacer' }),
      button('Refresh', () => act('refresh'), { icon: 'refresh', id: 'telemetry-refresh' }));
  }

  /** Telemetry page: pick a chat, see every request as a bar, then what one request did. */
  function page(model, act, ui) {
    if (!model.workspace) return root.mcViews.unavailable(model, act);
    const telemetry = model.telemetry;
    if (!telemetry) return h('p', { class: 'muted loading', role: 'status' }, 'Reading chat transcripts...');
    const now = Date.parse(model.generatedAt) || Date.now();
    if (!telemetry.available) {
      return [telemetry.sessions.length ? sessionPicker(telemetry, act, now) : null,
        section('Telemetry', h('div', { class: 'notice info' }, icon('info'), h('div', null, telemetry.reason || 'No telemetry yet.')))];
    }
    const requests = telemetry.requests;
    const selected = requests.find(request => request.index === ui.request) || requests[requests.length - 1];
    const sum = key => requests.reduce((total, request) => total + request[key], 0);
    return [sessionPicker(telemetry, act, now),
      h('p', { class: 'muted note' }, 'From this chat\'s local transcript. Token figures are estimates (about four characters per token), not billed counts.',
        telemetry.skippedLines ? ` ${plural(telemetry.skippedLines, 'unreadable line')} skipped.` : ''),
      tiles([['requests', String(requests.length)], ['tool calls', String(sum('toolCalls'))], ['failed calls', String(sum('failures')), sum('failures') ? 'warn' : ''],
        ['tokens (est.)', `~${short(requests.reduce((total, request) => total + tokensOf(request), 0))}`], ['time', took(sum('durationMs'))]]),
      selected ? section('Requests', [chart(requests, selected, act),
        h('p', { class: 'muted note' }, 'Bar height: estimated tokens. Amber: the request had failed tool calls. Pick a bar to see that request.')],
      { count: requests.length, className: 'wide' }) : null,
      selected ? detail(selected, act) : h('p', { class: 'muted' }, 'This chat has no requests yet.')];
  }

  root.mcTelemetry = { page };
})(typeof window === 'undefined' ? globalThis : window);
