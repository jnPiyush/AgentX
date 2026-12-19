'use strict';
// Mission Control dashboard: six pages behind accessible tabs, built from the same model as the sidebar.
// Workflow, Telemetry, Visuals and Skills & packs live in workflow.js, telemetry.js, visuals.js and packs.js, which load first.
(function (root) {
  const { h, icon, button, plural, ago, pill, section, disclosure } = root.mcUi;
  const V = root.mcViews;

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

  function issueSignals(model, act) {
    if (model.work.issuesLoading) return h('p', { class: 'muted', role: 'status' }, 'Loading issues...');
    const open = model.work.issues.filter(issue => issue.state?.toLowerCase() !== 'closed');
    const signals = [['Open issues', '', 'list'], ['Blocked', 'error', 'alert'], ['In Progress', 'info', 'play'], ['In Review', 'warn', 'eye']];
    return h('div', { class: 'signals', role: 'group', 'aria-label': 'Open work by status' }, signals.map(([label, tone, glyph]) => {
      const status = label === 'Open issues' ? 'Any status' : label;
      const count = status === 'Any status' ? open.length : open.filter(issue => root.mcWorkflow.statusOf(issue) === status).length;
      return h('button', { type: 'button', class: `signal ${count ? tone : ''}`, on: { click: () => act('page', {
        page: 'workflow', target: '#issue-search', state: { issueScope: 'Open', issueStatus: status, issueView: 'List', issueQuery: '', issue: undefined },
      }) } }, icon(glyph), h('strong', null, String(count)), h('span', null, label));
    }));
  }

  function overview(model, act, ui) {
    const ready = model.availability === 'ready';
    if (ready && !model.task) return h('p', { class: 'muted loading', role: 'status' }, 'Reading tasks and quality loop...');
    const showSteps = ready && !(model.work.issuesLoading && model.task.ok && !model.task.value && model.loop?.value?.status === 'none');
    return [V.unavailable(model, act), V.needsList(model, act, false),
      model.workspace ? issueSignals(model, act) : null,
      showSteps ? section('Journey', V.journey(model, false), { className: 'wide' }) : null,
      h('div', { class: 'grid' }, showSteps ? V.nextStep(model, act) : null, ready ? V.loopMeter(model, act, false) : null,
        ready ? planSummary(model, act) : null),
      ready ? loopHistory(model, act, ui) : null];
  }

  function planSummary(model, act) {
    const task = model.task;
    if (!task || !task.ok) return task ? section('Plan', V.failure('Could not read tasks', task)) : null;
    if (!task.value) {
      const workflow = model.workflow;
      const items = workflow ? [...workflow.stages.flatMap(stage => stage.tasks), ...workflow.unplaced] : [];
      return section('Plan', [
        workflow && workflow.planPath ? button(workflow.planPath, () => act('openFile', { path: workflow.planPath }), { kind: 'link', icon: 'file' }) : null,
        workflow && workflow.planError ? h('p', { class: 'muted' }, workflow.planError) : null,
        items.length ? h('p', { class: 'muted' }, `${items.filter(item => item.done).length} of ${items.length}${workflow.truncated ? '+' : ''} checklist items done. Approval is not inferred.`)
          : h('p', { class: 'muted' }, workflow && workflow.plans && workflow.plans.length > 1 ? 'Select an execution plan on Progress.' : 'No local execution-plan checklist found.'),
        button('Open Progress', () => act('page', { page: 'workflow' }), { kind: 'link', icon: 'chevron' }),
      ]);
    }
    const [text, tone] = V.PLAN_TEXT[task.value.planStatus] || [task.value.planStatus, 'warn'];
    const done = task.value.stages.filter(stage => stage.status === 'done' || stage.status === 'skipped').length;
    return section('Plan', [h('p', { class: 'task-title' }, task.value.title), h('div', { class: 'review-line' }, 'Plan ', pill(text, tone)),
      h('p', { class: 'muted' }, `${done} of ${plural(task.value.stages.length, 'stage')} done`),
      button('Stages and tasks', () => act('page', { page: 'workflow' }), { kind: 'link', icon: 'chevron' })]);
  }

  /** The quality loop's iterations, newest first, folded under the Overview's loop meter. */
  function loopHistory(model, act, ui) {
    const read = model.loop;
    if (!read || !read.ok || read.value.status === 'none') return null;
    const state = read.value;
    const now = Date.parse(model.generatedAt) || Date.now();
    return disclosure('loop-history', false, ui, act, { class: 'block history' },
      h('summary', { class: 'section-label' }, 'Quality loop iterations', h('span', { class: 'count' }, String(state.history.length))),
      h('ol', { class: 'timeline' }, state.history.slice().reverse().map(entry => h('li', { class: `event${entry.review ? ' reviewed' : ''}` },
        h('span', { class: 'event-icon' }, icon(entry.review ? 'eye' : 'flag')),
        h('div', { class: 'event-body' }, h('div', { class: 'event-title' }, `Iteration ${entry.iteration}`,
          entry.outcome ? pill(entry.outcome, entry.outcome === 'pass' ? 'good' : entry.outcome === 'fail' ? 'error' : '') : null,
          entry.review ? pill(entry.review.verdict === 'approved' ? `approved, ${entry.review.high} high, ${entry.review.medium} medium` : 'changes requested', entry.review.verdict === 'approved' ? 'good' : 'warn') : null),
        h('div', { class: 'event-detail' }, entry.summary)),
        h('time', { title: entry.at || '' }, ago(entry.at, now))))));
  }

  function setup(model, act) {
    return [V.unavailable(model, act), section('Setup', facts(model.setup.map(fact => [fact.label, fact.value, fact.tone]))),
      h('div', { class: 'actions' }, button('Refresh', () => act('refresh'), { icon: 'refresh', id: 'setup-refresh' }),
        button('Show workflow steps', () => act('command', { id: 'frontier.runWorkflow' }), { icon: 'list' }))];
  }

  /** The full dashboard: header, tabs and the current page. */
  function dashboard(model, act, ui) {
    const requestedPage = ui && typeof ui.page === 'string' ? ui.page : '';
    const safePage = requestedPage === 'workflow' || requestedPage === 'telemetry' || requestedPage === 'visuals' || requestedPage === 'library' || requestedPage === 'setup' || requestedPage === 'overview' ? requestedPage : 'overview';
    const pageContent = safePage === 'workflow' ? root.mcWorkflow.page(model, act, ui)
      : safePage === 'telemetry' ? root.mcTelemetry.page(model, act, ui)
      : safePage === 'visuals' ? root.mcVisuals.page(model, act, ui)
      : safePage === 'library' ? root.mcPacks.page(model, act, ui)
      : safePage === 'setup' ? setup(model, act)
      : overview(model, act, ui);
    return h('main', { class: 'mc dashboard' }, V.header(model, act, 'dashboard'), tabs(safePage, act),
      h('div', { id: 'page', class: `page page-${safePage}`, role: 'tabpanel', 'aria-labelledby': `tab-${safePage}` }, pageContent));
  }

  root.mcPages = { dashboard };
})(typeof window === 'undefined' ? globalThis : window);
