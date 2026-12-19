'use strict';
// Mission Control Workflow page: the request's stages and progress, each stage opening into its plan tasks, then the backlog.
(function (root) {
  const { h, icon, button, plural, pill, section, disclosure } = root.mcUi;
  const V = root.mcViews;
  const STAGE_ICON = { done: 'check', active: 'dot', skipped: 'circle', planned: 'circle' };
  const STAGE_TONE = { done: 'good', active: 'info' };

  function meter(done, total, label) {
    const fill = h('span', { class: `fill${total && done === total ? ' full' : ''}` });
    fill.style.width = `${total ? Math.round((done / total) * 100) : 0}%`;
    return h('span', { class: 'meter', role: 'progressbar', 'aria-label': label, 'aria-valuemin': '0', 'aria-valuemax': String(total), 'aria-valuenow': String(done) }, fill);
  }

  function progressRow(done, total, noun) {
    return h('div', { class: 'progress-row' }, h('span', null, `${done} of ${plural(total, noun)} done`), meter(done, total, `${noun}s done`));
  }

  /** The request: title, plan with its approval state, and progress over stages and tasks. */
  function request(task, workflow, act) {
    const [text, tone, explain] = V.PLAN_TEXT[task.planStatus] || [task.planStatus, 'warn', ''];
    const settled = task.stages.filter(stage => stage.status === 'done' || stage.status === 'skipped').length;
    const tasks = workflow ? [...workflow.stages.flatMap(stage => stage.tasks), ...workflow.unplaced] : [];
    return section('Request', [h('p', { class: 'task-title' }, task.title, h('span', { class: 'muted' }, ` rev ${task.revision}`)),
      h('p', { class: 'muted' }, task.id),
      h('div', { class: 'review-line' }, 'Plan ', task.planPath ? button(task.planPath, () => act('openFile', { path: task.planPath }), { kind: 'link', icon: 'file' })
        : h('span', { class: 'muted' }, 'none'), task.planRevision !== undefined ? h('span', { class: 'muted' }, ` revision ${task.planRevision}`) : null, pill(text, tone)),
      task.planStatus !== 'current' && explain ? h('p', { class: 'muted' }, explain) : null,
      progressRow(settled, task.stages.length, 'stage'),
      tasks.length ? progressRow(tasks.filter(item => item.done).length, tasks.length, 'task') : null]);
  }

  function taskRow(item, planPath, act, next) {
    return h('li', { class: `task${item.done ? ' done' : ''}${next ? ' next' : ''}` },
      icon(item.done ? 'check' : 'circle'), h('span', { class: 'sr-only' }, item.done ? 'Done: ' : 'Open: '),
      h('span', { class: 'grow' }, item.text), next ? pill('next', 'info') : null,
      planPath ? button(`Open "${item.text}" in the plan`, () => act('openFile', { path: planPath, line: item.line }), { kind: 'icon', icon: 'file' }) : null);
  }

  /** One stage as a disclosure: status, sign-off and task progress in the row, its tasks underneath. */
  function stageBlock(stage, index, current, planPath, act, ui) {
    const done = stage.tasks.filter(item => item.done).length;
    const next = stage.status === 'active' ? stage.tasks.findIndex(item => !item.done) : -1;
    return disclosure(`stage-${stage.name}`, stage.name === current, ui, act, { class: `stage state-${stage.status}` },
      h('summary', null, h('span', { class: 'stage-mark' }, icon(STAGE_ICON[stage.status] || 'circle')),
        h('span', { class: 'stage-name' }, `${index + 1}. ${stage.name}`), pill(stage.status, STAGE_TONE[stage.status] || ''),
        stage.acceptance ? pill(stage.acceptance === 'accepted' ? 'signed off' : 'changes requested', stage.acceptance === 'accepted' ? 'good' : 'warn') : null,
        h('span', { class: 'spacer' }),
        stage.tasks.length ? [h('span', { class: 'muted' }, `${done}/${stage.tasks.length}`), meter(done, stage.tasks.length, `${stage.name}: tasks done`)]
          : h('span', { class: 'muted' }, 'no tasks')),
      stage.tasks.length ? h('ul', { class: 'tasks' }, stage.tasks.map((item, i) => taskRow(item, planPath, act, i === next)))
        : h('p', { class: 'muted' }, planPath ? 'The plan has no checklist items under this stage.' : 'No plan is bound, so this stage has no tasks yet.'));
  }

  function stages(task, workflow, act, ui) {
    if (!workflow) return section('Stages', h('p', { class: 'muted loading', role: 'status' }, 'Reading the plan\'s tasks...'));
    const current = (workflow.stages.find(stage => stage.status === 'active') || workflow.stages.find(stage => stage.status === 'planned') || {}).name;
    return section('Stages', [workflow.planError ? h('div', { class: 'notice warn' }, icon('alert'), h('div', null, workflow.planError)) : null,
      workflow.stages.length ? workflow.stages.map((stage, index) => stageBlock(stage, index, current, task.planPath, act, ui))
        : h('p', { class: 'muted' }, 'This task has no stages yet.'),
      workflow.unplaced.length ? disclosure('stage-other', false, ui, act, { class: 'stage other' },
        h('summary', null, h('span', { class: 'stage-name' }, 'Other plan items'), h('span', { class: 'spacer' }),
          h('span', { class: 'muted' }, `${workflow.unplaced.filter(item => item.done).length}/${workflow.unplaced.length}`)),
        h('ul', { class: 'tasks' }, workflow.unplaced.map(item => taskRow(item, task.planPath, act, false)))) : null,
      workflow.truncated ? h('p', { class: 'muted note' },
        `Only the first ${workflow.stages.reduce((sum, stage) => sum + stage.tasks.length, workflow.unplaced.length)} checklist items of the plan are listed.`) : null,
      h('p', { class: 'muted note' }, 'Tasks are the plan\'s checklist items under a heading or list item that names the stage.')],
    { count: workflow.stages.length });
  }

  const issueKey = issue => issue.key || String(issue.number);
  const closed = issue => issue.state?.toLowerCase() === 'closed';
  const statuses = ['Backlog', 'Ready', 'In Progress', 'In Review', 'Validating', 'Done', 'Blocked', 'Other'];
  const statusOf = issue => closed(issue) ? 'Done' : statuses.find(label => label.toLowerCase() === issue.status?.trim().toLowerCase()) || 'Other';
  const statusText = issue => statusOf(issue) === 'Other' ? issue.status || 'No status' : statusOf(issue);
  const tone = issue => ({ Done: 'good', Blocked: 'error', 'In Review': 'warn', 'In Progress': 'info' })[statusOf(issue)] || '';
  const openIssue = (issue, act) => button(`#${issue.number} ${issue.title}`, () => act('local', { state: { issue: issueKey(issue) }, focus: '#issue-detail' }),
    { kind: 'link', id: `issue-${issue.source || 'record'}-${issue.number}` });

  function issueDetails(issues, selected, act) {
    const related = issues.filter(issue => issue.source === selected.source && issue.number !== selected.number);
    const children = related.filter(issue => issue.parent === selected.number || selected.children?.includes(issue.number));
    const parent = related.find(issue => issue.number === selected.parent);
    const tasks = [...(selected.body || '').matchAll(/^[ \t]*[-*][ \t]+\[([ xX])\][ \t]+/gm)];
    return h('aside', { class: 'issue-detail', 'aria-label': 'Issue details' },
      h('div', { class: 'toolbar' }, pill(statusText(selected), tone(selected)), h('span', { class: 'muted' }, selected.state || 'Open', ' / ', selected.source || 'Issue'),
        h('span', { class: 'spacer' }), button('Close details', () => act('local', { state: { issue: undefined }, focus: '#issue-search' }), { kind: 'link' })),
      h('h3', { id: 'issue-detail', tabindex: '-1' }, `#${selected.number} ${selected.title}`),
      parent ? button(`Parent: #${parent.number} ${parent.title}`, () => act('local', { state: { issue: issueKey(parent) }, focus: '#issue-detail' }), { kind: 'link' }) : null,
      tasks.length ? progressRow(tasks.filter(task => task[1] !== ' ').length, tasks.length, 'checklist item') : null,
      h('div', { class: 'issue-body' }, selected.body || 'No description recorded.'),
      children.length ? [h('h4', null, 'Child issues'), progressRow(children.filter(closed).length, children.length, 'child issue'),
        h('ul', { class: 'rows' }, children.map(issue => h('li', null,
          button(`#${issue.number} ${issue.title}`, () => act('local', { state: { issue: issueKey(issue) }, focus: '#issue-detail' }), { kind: 'link' }),
          pill(statusText(issue), tone(issue)))))] : null);
  }

  function backlog(model, act, ui) {
    const { issues, pending } = model.work;
    const query = (ui.issueQuery || '').trim().toLowerCase();
    const scope = ui.issueScope || 'All';
    const status = ui.issueStatus || 'Any status';
    const list = ui.issueView === 'List';
    const selected = issues.find(issue => issueKey(issue) === ui.issue);
    const matches = issues.filter(issue => (scope === 'All' || closed(issue) === (scope === 'Closed')) &&
      (status === 'Any status' || status === statusOf(issue)) && (!query || `#${issue.number} ${issue.title} ${issue.body || ''}`.toLowerCase().includes(query)));
    const update = (state, focus) => act('local', { state: { issue: undefined, ...state }, focus });
    const search = h('input', { class: 'search', type: 'search', id: 'issue-search', value: ui.issueQuery || '', placeholder: 'Search number, title or description', 'aria-label': 'Search issues' });
    const filter = () => update({ issueQuery: search.value }, '#issue-search');
    search.addEventListener('input', event => { if (!event.isComposing) filter(); });
    search.addEventListener('compositionend', filter);
    const select = h('select', { class: 'search', id: 'issue-status', 'aria-label': 'Issue status' }, ['Any status', ...statuses].map(label =>
      h('option', { value: label, selected: label === status }, label)));
    select.addEventListener('change', () => update({ issueStatus: select.value }, '#issue-status'));
    const segments = (key, label, choices, current) => h('div', { class: 'segments', role: 'group', 'aria-label': label }, choices.map(choice =>
      h('button', { type: 'button', id: `${key}-${choice}`, 'aria-pressed': String(choice === current),
        on: { click: () => update({ [key]: choice }, `#${key}-${choice}`) } }, choice)));
    const rows = (items, showStatus) => h('ul', { class: 'rows issue-rows', dataset: { scroll: list ? 'issues' : statusOf(items[0]) } }, items.map(issue =>
      h('li', { class: issue === selected ? 'selected' : '' }, openIssue(issue, act),
        showStatus ? pill(statusText(issue), tone(issue)) : null)));
    const groups = statuses.map(label => ({ label, items: matches.filter(issue => statusOf(issue) === label) })).filter(group => group.items.length);
    const board = section(list ? 'Backlog' : 'Issue status', !matches.length
      ? h('p', { class: 'muted' }, issues.length ? 'No matching issues.' : 'No issues recorded.')
      : list ? rows(matches, true) : h('div', { class: 'status-board' }, groups.map(({ label, items }) =>
        h('section', { class: `status-column ${tone(items[0])}`, 'aria-label': label },
          h('h3', null, label, h('span', { class: 'count' }, String(items.length))), rows(items, label === 'Other')))),
    { className: 'progress-board', count: matches.length });
    return [pending ? h('div', { class: 'notice warn' }, icon('chat'), h('div', null,
      h('strong', null, `${pending.kind === 'plan' ? 'Plan approval' : 'Clarification'} pending${pending.agentName ? ` for ${pending.agentName}` : ''}`),
      button('Show it', () => act('command', { id: 'frontier.showPendingClarification' }), { kind: 'link' }))) : null,
    h('div', { class: 'toolbar issue-controls' }, segments('issueView', 'Issue view', ['Board', 'List'], list ? 'List' : 'Board'),
      segments('issueScope', 'Issue state', ['All', 'Open', 'Closed'], scope), search, select,
      query || scope !== 'All' || status !== 'Any status' ? button('Clear filters', () => update({ issueQuery: '', issueScope: 'All', issueStatus: 'Any status' }, '#issue-search'), { kind: 'link' }) : null),
    h('div', { class: 'issue-summary', role: 'status' }, `${matches.length} of ${plural(issues.length, 'issue')} / ${issues.filter(issue => !closed(issue)).length} open / ${issues.filter(closed).length} closed`),
    h('div', { class: selected ? 'issue-layout split' : 'issue-layout' }, board, selected ? issueDetails(issues, selected, act) : null)];
  }

  function localPlan(workflow, act, ui) {
    if (!workflow) return section('Local execution plan', h('p', { class: 'muted' }, 'No local execution-plan checklist found.'));
    const items = [...workflow.stages.flatMap(stage => stage.tasks), ...workflow.unplaced];
    const picker = workflow.plans && workflow.plans.length > 1 ? h('select', { class: 'search', 'aria-label': 'Execution plan' },
      !workflow.planPath ? h('option', { value: '', selected: true }, 'Select an execution plan') : null,
      workflow.plans.map(path => h('option', { value: path, selected: path === workflow.planPath }, path))) : null;
    if (picker) picker.addEventListener('change', () => act('selectPlan', { path: picker.value }));
    const current = (workflow.stages.find(stage => stage.status === 'active') || {}).name;
    return section('Local execution plan', [
      picker,
      workflow.planPath ? button(workflow.planPath, () => act('openFile', { path: workflow.planPath }), { kind: 'link', icon: 'file' }) : null,
      h('p', { class: 'muted' }, 'Progress from the persisted checklist; plan approval is not inferred.'),
      workflow.planError ? h('div', { class: 'notice warn' }, workflow.planError) : null,
      items.length ? [progressRow(items.filter(item => item.done).length, items.length, 'item'),
        workflow.stages.map((stage, index) => stageBlock(stage, index, current, workflow.planPath, act, ui)),
        workflow.unplaced.length ? h('ul', { class: 'tasks local-plan-tasks' }, workflow.unplaced.map(item => taskRow(item, workflow.planPath, act, false))) : null]
        : h('p', { class: 'muted' }, picker ? 'Select the plan for this request.' : 'No checklist items found.'),
      workflow.truncated ? h('p', { class: 'muted note' }, `Only the first ${items.length} checklist items of the plan are listed.`) : null,
    ]);
  }

  /** Workflow page: what the request needs (stages and their tasks), how far it is, and the work around it. */
  function page(model, act, ui) {
    const task = model.task;
    const persisted = model.work.issuesLoading
      ? [section('Issue status', h('p', { class: 'muted', role: 'status' }, 'Loading issues...')), V.loopMeter(model, act, false)]
      : [backlog(model, act, ui), V.loopMeter(model, act, false)];
    if (!task) return [V.unavailable(model, act), model.workflow ? localPlan(model.workflow, act, ui) : null, ...persisted];
    if (!task.ok) return [V.failure('Could not read tasks', task), model.workflow ? localPlan(model.workflow, act, ui) : null, ...persisted];
    if (!task.value) {
      const hasPlan = model.workflow && (model.workflow.planPath || model.workflow.planError || model.workflow.unplaced.length || model.workflow.stages.some(stage => stage.tasks.length));
      const hasLoop = model.loop && (!model.loop.ok || model.loop.value.status !== 'none');
      const empty = !hasPlan && !hasLoop && !model.work.issuesLoading && !model.work.issues.length && !model.work.pending;
      return [empty ? h('div', { class: 'empty' }, h('p', null, 'No persisted progress yet. Describe the work in chat.'),
        button('Open chat', () => act('command', { id: 'workbench.action.chat.open' }), { kind: 'primary', icon: 'chat' })) : null,
      localPlan(model.workflow, act, ui), ...persisted];
    }
    return [request(task.value, model.workflow, act), stages(task.value, model.workflow, act, ui), ...persisted];
  }

  root.mcWorkflow = { page, statusOf };
})(typeof window === 'undefined' ? globalThis : window);
