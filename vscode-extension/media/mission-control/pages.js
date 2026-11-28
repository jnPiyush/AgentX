'use strict';
// Mission Control dashboard: eight pages behind accessible tabs, built from the same model as the sidebar.
// Telemetry, Visuals and Skills & packs live in telemetry.js, visuals.js and packs.js, which load first.
(function (root) {
  const { h, icon, button, plural, ago, pill, section } = root.mcUi;
  const V = root.mcViews;
  const PLAN_TEXT = {
    current: ['current', 'good', 'The plan matches the approved revision.'],
    changed: ['changed since approval', 'warn', 'Re-approve the plan, then reconcile so stage acceptance matches it.'],
    unavailable: ['unavailable', 'warn', 'The plan file cannot be read.'],
    unbound: ['not bound', '', 'This task has no plan yet.'],
  };

  function tabs(current, act) {
    const list = h('div', { class: 'tabs', role: 'tablist', 'aria-label': 'Mission Control pages' });
    V.PAGES.forEach(([page, label, name], index) => list.appendChild(h('button', {
      type: 'button', role: 'tab', id: `tab-${page}`, class: 'tab', 'aria-selected': page === current ? 'true' : 'false',
      'aria-controls': 'page', tabindex: page === current ? '0' : '-1', dataset: { index: String(index) },
      on: { click: () => act('page', { page }) },
    }, icon(name), h('span', null, label))));
    list.addEventListener('keydown', event => {
      const keys = { ArrowRight: 1, ArrowLeft: -1, Home: -Infinity, End: Infinity };
      if (!(event.key in keys)) return;
      event.preventDefault();
      const index = V.PAGES.findIndex(([page]) => page === current);
      const step = keys[event.key];
      const nextIndex = Number.isFinite(step) ? (index + step + V.PAGES.length) % V.PAGES.length : step < 0 ? 0 : V.PAGES.length - 1;
      act('page', { page: V.PAGES[nextIndex][0], focus: true });
    });
    return list;
  }

  function facts(rows) {
    return h('dl', { class: 'facts' }, rows.filter(Boolean).map(([label, value, tone]) => [h('dt', null, label), h('dd', { class: tone ? `tone-${tone}` : '' }, value)]));
  }

  function overview(model, act) {
    const ready = model.availability === 'ready';
    return [V.unavailable(model, act), V.needsList(model, act, false),
      ready ? section('Journey', V.journey(model, false), { className: 'wide' }) : null,
      h('div', { class: 'grid' }, ready ? V.nextStep(model, act) : null, ready ? V.loopMeter(model, act, false) : null,
        ready ? planSummary(model, act) : null, V.workSummary(model, act))];
  }

  function planSummary(model, act) {
    const task = model.task;
    if (!task || !task.ok) return task ? section('Plan', V.failure('Could not read tasks', task)) : null;
    if (!task.value) return section('Plan', h('p', { class: 'muted' }, 'No task yet, so there is no plan to follow.'));
    const [text, tone] = PLAN_TEXT[task.value.planStatus] || [task.value.planStatus, 'warn'];
    const done = task.value.stages.filter(stage => stage.status === 'done' || stage.status === 'skipped').length;
    return section('Plan', [h('p', { class: 'task-title' }, task.value.title), h('div', { class: 'review-line' }, 'Plan ', pill(text, tone)),
      h('p', { class: 'muted' }, `${done} of ${plural(task.value.stages.length, 'stage')} done`),
      button('Plan details', () => act('page', { page: 'plan' }), { kind: 'link', icon: 'chevron' })]);
  }

  function plan(model, act) {
    const task = model.task;
    if (!task) return V.unavailable(model, act);
    if (!task.ok) return V.failure('Could not read tasks', task);
    if (!task.value) return h('div', { class: 'empty' }, h('p', null, 'No task yet.'), V.nextStep(model, act));
    const value = task.value;
    const [text, tone, explain] = PLAN_TEXT[value.planStatus] || [value.planStatus, 'warn', ''];
    return [section('Task', facts([['Title', value.title], ['Id', value.id], ['Revision', String(value.revision)],
      ['Plan', value.planPath ? h('span', null, button(value.planPath, () => act('openFile', { path: value.planPath }), { kind: 'link', icon: 'file' }),
        value.planRevision !== undefined ? ` (revision ${value.planRevision})` : '') : 'none'],
      ['Plan status', h('span', null, pill(text, tone), ' ', explain)]])),
    section('Stages', value.stages.length ? h('table', { class: 'table' },
      h('thead', null, h('tr', null, h('th', { scope: 'col' }, 'Stage'), h('th', { scope: 'col' }, 'Status'), h('th', { scope: 'col' }, 'Sign-off'))),
      h('tbody', null, value.stages.map(stage => h('tr', { class: `state-${stage.status}` }, h('td', null, stage.name), h('td', null, pill(stage.status, stage.status === 'done' ? 'good' : '')),
        h('td', null, stage.acceptance ? pill(stage.acceptance === 'changes' ? 'changes requested' : stage.acceptance, stage.acceptance === 'accepted' ? 'good' : 'warn') : h('span', { class: 'muted' }, 'none'))))))
      : h('p', { class: 'muted' }, 'No stages recorded.'), { count: value.stages.length })];
  }

  function loop(model, act) {
    const read = model.loop;
    if (!read) return V.unavailable(model, act);
    if (!read.ok) return V.failure('Could not read loop status', read);
    const state = read.value;
    const now = Date.parse(model.generatedAt) || Date.now();
    return [V.loopMeter(model, act, false), state.status === 'none' ? null : section('Iterations', h('ol', { class: 'timeline' },
      state.history.slice().reverse().map(entry => h('li', { class: `event${entry.review ? ' reviewed' : ''}` },
        h('span', { class: 'event-icon' }, icon(entry.review ? 'eye' : 'flag')),
        h('div', { class: 'event-body' }, h('div', { class: 'event-title' }, `Iteration ${entry.iteration}`,
          entry.outcome ? pill(entry.outcome, entry.outcome === 'pass' ? 'good' : entry.outcome === 'fail' ? 'error' : '') : null,
          entry.review ? pill(entry.review.verdict === 'approved' ? `approved, ${entry.review.high} high, ${entry.review.medium} medium` : 'changes requested', entry.review.verdict === 'approved' ? 'good' : 'warn') : null),
        h('div', { class: 'event-detail' }, entry.summary)),
        h('time', { title: entry.at || '' }, ago(entry.at, now))))), { count: state.history.length })];
  }

  function work(model, act) {
    const pending = model.work.pending;
    return [section('Clarification', pending ? h('div', { class: 'notice warn' }, icon('chat'), h('div', null,
      h('strong', null, `${pending.kind === 'plan' ? 'Plan approval' : 'Clarification'} pending${pending.agentName ? ` for ${pending.agentName}` : ''}`),
      button('Show it', () => act('command', { id: 'frontier.showPendingClarification' }), { kind: 'link' })))
      : h('p', { class: 'muted' }, 'Nothing is waiting for your answer.')),
    section('Open issues', model.work.issues.length ? h('ul', { class: 'rows' }, model.work.issues.map(issue => h('li', null,
      h('span', { class: 'num' }, `#${issue.number}`), h('span', { class: 'grow' }, issue.title), issue.status ? pill(issue.status) : null,
      button(`Open issue ${issue.number}`, () => act('openIssue', { number: issue.number }), { kind: 'icon', icon: 'chevron' }))))
      : h('p', { class: 'muted' }, 'No open issues.'), { count: model.work.issues.length })];
  }

  function setup(model, act) {
    return [V.unavailable(model, act), section('Setup', facts(model.setup.map(fact => [fact.label, fact.value, fact.tone]))),
      h('div', { class: 'actions' }, button('Refresh', () => act('refresh'), { icon: 'refresh', id: 'setup-refresh' }),
        button('Show workflow steps', () => act('command', { id: 'frontier.runWorkflow' }), { icon: 'list' }))];
  }

  const RENDER = { overview, plan, loop, work, telemetry: root.mcTelemetry.page, visuals: root.mcVisuals.page, library: root.mcPacks.page, setup };

  /** The full dashboard: header, tabs and the current page. */
  function dashboard(model, act, ui) {
    const page = RENDER[ui.page] ? ui.page : 'overview';
    return h('main', { class: 'mc dashboard' }, V.header(model, act, 'dashboard'), tabs(page, act),
      h('div', { id: 'page', class: `page page-${page}`, role: 'tabpanel', 'aria-labelledby': `tab-${page}` }, RENDER[page](model, act, ui)));
  }

  root.mcPages = { dashboard };
})(typeof window === 'undefined' ? globalThis : window);
