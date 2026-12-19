'use strict';
// Mission Control Telemetry page: per-request activity of a Copilot chat, read from its local transcript. Token figures are estimates.
(function (root) {
  const { h, icon, button, plural, ago, pill, section } = root.mcUi;
  const GROUP_LABEL = {
    reads: 'File reads', skills: 'Skill reads', searches: 'Searches', edits: 'Edits', commands: 'Commands', subagents: 'Sub-agents',
    web: 'Web and browser', questions: 'Questions to you', images: 'Images', other: 'Other tools',
  };

  const short = n => (n >= 10000 ? `${Math.round(n / 1000)}k` : n >= 1000 ? `${(n / 1000).toFixed(1)}k` : String(n));
  const took = ms => (ms >= 3600000 ? `${(ms / 3600000).toFixed(1)} h` : ms >= 60000 ? `${Math.round(ms / 60000)} min` : ms < 1000 ? `${ms} ms` : `${Math.round(ms / 1000)} s`);
  const tokensOf = request => request.promptTokens + request.replyTokens + request.groups.reduce((sum, group) => sum + group.tokens, 0);
  /** Size a bar through the CSSOM (allowed by the CSP, unlike inline style attributes). */
  const sized = (node, property, percent) => { node.style[property] = `${percent}%`; return node; };

  function tiles(rows) {
    return h('div', { class: 'tiles' }, rows.map(([label, value, tone]) => h('div', { class: `tile${tone ? ` tone-${tone}` : ''}` },
      h('span', { class: 'tile-value' }, value), h('span', { class: 'tile-label' }, label))));
  }

  /** One bar per request (estimated tokens); each bar is a button, so the chart is also the keyboard way to pick a request. */
  function chart(requests, selected, pick) {
    const max = Math.max(1, ...requests.map(tokensOf));
    return h('div', { class: 'bars', role: 'group', 'aria-label': 'Requests by estimated tokens' }, requests.map(request => h('button', {
      type: 'button', id: `req-${request.index}`, class: `bar${request.index === selected.index ? ' selected' : ''}${request.failures ? ' failed' : ''}`,
      'aria-pressed': request.index === selected.index ? 'true' : 'false',
      'aria-label': `Request ${request.index}: about ${short(tokensOf(request))} tokens, ${plural(request.toolCalls, 'tool call')}`,
      title: `#${request.index} ${request.prompt}`,
      on: { click: () => pick(request, `#req-${request.index}`) },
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

  function activity(request, ui, act) {
    const calls = request.activity || [];
    const filters = [['all', 'All calls'], ['failed', 'Failed'], ['subagents', 'Subagents'], ['skills', 'Skills'], ['other', 'Other tools']];
    const current = ui.traceFilter || 'all';
    const rows = calls.filter(call => current === 'all' || (current === 'failed' ? call.success === false
      : current === 'other' ? !['skills', 'subagents'].includes(call.group) : call.group === current));
    return section('Execution timeline', [
      h('div', { class: 'segments', role: 'group', 'aria-label': 'Filter calls' }, filters.map(([key, label]) =>
        h('button', { type: 'button', id: `calls-${key}`, 'aria-pressed': String(current === key),
          on: { click: () => act('local', { state: { traceFilter: key }, focus: `#calls-${key}` }) } }, label))),
      request.toolCalls > calls.length ? h('p', { class: 'muted note' }, `Latest ${calls.length} of ${request.toolCalls} calls`) : null,
      rows.length ? h('ol', { class: 'timeline trace', tabindex: '0', 'aria-label': 'Calls in execution order' }, rows.map(call => {
        const elapsed = Date.parse(call.at) - Date.parse(request.at);
        const tone = call.success === false ? 'error' : call.success ? 'good' : '';
        const glyph = call.group === 'subagents' ? 'chat' : call.group === 'skills' ? 'box' : call.group === 'reads' ? 'file' : 'terminal';
        return h('li', { class: `event ${tone}` }, h('time', { title: call.at }, elapsed >= 0 ? `+${took(elapsed)}` : '-'),
          h('span', { class: 'event-icon' }, icon(glyph)),
          h('div', { class: 'event-body' }, h('strong', null, call.label || call.name || 'Tool'),
            h('div', { class: 'event-detail' }, call.label ? call.name : GROUP_LABEL[call.group],
              call.durationMs !== undefined ? ` / ${took(call.durationMs)}` : '')),
          pill(call.success === false ? 'Failed' : call.success ? 'Succeeded' : 'No result', tone));
      })) : h('p', { class: 'muted', role: 'status' }, calls.length ? 'No matching calls.' : 'No calls recorded.')], { count: rows.length });
  }

  function detail(request, act, ui) {
    const agents = request.agents || [];
    const reply = request.reply;
    return [section(`Request ${request.index}`, [h('blockquote', { class: 'prompt' }, request.prompt || '(no text)'),
      h('div', { class: 'review-line' }, icon('clock'), took(request.durationMs), pill(plural(request.turns, 'turn')),
        pill(plural(request.toolCalls, 'tool call')), request.failures ? pill(`${request.failures} failed`, 'error') : null),
      h('dl', { class: 'facts trace-facts' }, [['Subagents', agents], ['Skills read', request.skills]].map(([label, names]) => [
        h('dt', null, label), h('dd', { class: 'chips' }, names.length ? names.map(name => pill(name, 'info')) : 'None recorded')])),
      h('h3', { class: 'section-label' }, request.updateOnly ? 'Latest update' : 'Latest reply'),
      reply ? h('div', { class: 'reply', tabindex: '0', role: 'region', 'aria-label': 'Assistant reply' }, reply)
        : h('p', { class: 'muted' }, 'No reply recorded.'),
      request.replyTruncated ? h('p', { class: 'muted note' }, 'Reply preview truncated.') : null]),
    activity(request, ui, act),
    h('details', { class: 'history block' }, h('summary', { class: 'section-label' }, `Estimated tokens: ~${short(tokensOf(request))} / Files read: ${request.filesRead.length}`),
      contextBars(request), h('p', { class: 'muted note' }, 'Estimated from messages, tool inputs and file sizes. Not billed usage.'),
      h('ul', { class: 'rows' }, request.filesRead.map(file => h('li', null, h('span', { class: 'grow clamp', title: file }, file.split(/[\\/]/).slice(-2).join('/')),
        button(`Open ${file}`, () => act('openFile', { path: file }), { kind: 'icon', icon: 'file' })))))];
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
        section('Requests', h('div', { class: 'notice info' }, icon('info'), h('div', null, telemetry.reason || 'No requests yet.')))];
    }
    const requests = telemetry.requests;
    const total = telemetry.totalRequests ?? requests.length;
    const selected = requests.find(request => ui.requestSession === telemetry.sessionId && request.index === ui.request) || requests[requests.length - 1];
    const pick = (request, focus) => act('local', { state: { request: request.index, requestSession: telemetry.sessionId, traceFilter: 'all' }, focus });
    const sum = key => requests.reduce((total, request) => total + request[key], 0);
    return [sessionPicker(telemetry, act, now),
      telemetry.skippedLines ? h('p', { class: 'muted note' }, `${plural(telemetry.skippedLines, 'unreadable line')} skipped.`) : null,
      tiles([['requests', String(requests.length)], ['tool calls', String(sum('toolCalls'))], ['failed calls', String(sum('failures')), sum('failures') ? 'warn' : ''],
        ['subagents', String(new Set(requests.flatMap(request => request.agents || [])).size)], ['time', took(sum('durationMs'))]]),
      selected ? h('div', { class: 'request-layout' },
        h('nav', { class: 'request-index', 'aria-label': 'Chat requests' },
          h('h2', { class: 'section-label' }, total > requests.length ? `Requests ${requests[0].index}-${requests.at(-1).index} of ${total}` : 'Requests'),
          total > requests.length ? h('div', { class: 'toolbar' },
            button('Older', () => act('requestPage', { action: 'older' }), { disabled: requests[0].index === 1 }),
            button('Newer', () => act('requestPage', { action: 'newer' }), { disabled: requests.at(-1).index === total })) : null,
          h('div', { class: 'request-list', dataset: { scroll: `requests-${telemetry.sessionId}-${requests[0].index}` } }, requests.slice().reverse().map(request => h('button', {
            type: 'button', id: `pick-${request.index}`, class: 'request-item', 'aria-pressed': String(selected === request),
            on: { click: () => pick(request, `#pick-${request.index}`) },
          }, h('span', { class: 'review-line' }, h('strong', null, `#${request.index}`), ago(request.at, now),
            request.failures ? pill(`${request.failures} failed`, 'error') : null),
          h('span', { class: 'clamp' }, request.prompt || '(no text)'),
          h('span', { class: 'muted note' }, plural(request.toolCalls, 'call'), ' / ', took(request.durationMs))))),
          h('details', { class: 'history' }, h('summary', { class: 'section-label' }, 'Estimated tokens'), chart(requests, selected, pick))),
        h('div', { class: 'request-detail' }, detail(selected, act, ui))) : h('p', { class: 'muted' }, 'This chat has no requests yet.')];
  }

  root.mcTelemetry = { page };
})(typeof window === 'undefined' ? globalThis : window);
