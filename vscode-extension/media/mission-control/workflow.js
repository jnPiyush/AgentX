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

  /** Work that is not part of a stage: a pending answer and the open issues. */
  const issueKey = issue => issue.key || String(issue.number);
  const openIssue = (issue, act) => button(`Open issue ${issue.number}`, () => act('local', { state: { issue: issueKey(issue) }, focus: '#issue-detail' }), { kind: 'icon', icon: 'chevron' });

  function backlog(model, act, ui) {
    const pending = model.work.pending;
    const issues = model.work.issues.filter(issue => (issue.state || '').toLowerCase() !== 'closed');
    const selected = model.work.issues.find(issue => issueKey(issue) === ui.issue);
    const children = selected ? model.work.issues.filter(issue => issue.source === selected.source &&
      (issue.parent === selected.number || (selected.children || []).includes(issue.number))) : [];
    const parent = selected && model.work.issues.find(issue => issue.source === selected.source && issue.number === selected.parent);
    return section('Backlog', [pending ? h('div', { class: 'notice warn' }, icon('chat'), h('div', null,
      h('strong', null, `${pending.kind === 'plan' ? 'Plan approval' : 'Clarification'} pending${pending.agentName ? ` for ${pending.agentName}` : ''}`),
      button('Show it', () => act('command', { id: 'frontier.showPendingClarification' }), { kind: 'link' }))) : null,
    issues.length ? h('ul', { class: 'rows' }, issues.map(issue => h('li', null,
      h('span', { class: 'num' }, `#${issue.number}`), h('span', { class: 'grow' }, issue.title), issue.status ? pill(issue.status) : null,
      openIssue(issue, act)))) : h('p', { class: 'muted' }, 'No open issues.'),
    selected ? h('div', { class: 'issue-detail' }, h('h3', { id: 'issue-detail', tabindex: '-1' }, `#${selected.number} ${selected.title}`),
      h('p', { class: 'muted' }, `${selected.source || 'Issue'} record; ${selected.status || selected.state || 'open'}`),
      h('p', { class: 'issue-body' }, selected.body || 'No description recorded.'),
      parent ? button(`Parent: #${parent.number} ${parent.title}`, () => act('local', { state: { issue: issueKey(parent) }, focus: '#issue-detail' }), { kind: 'link' }) : null,
      children.length ? [h('h4', null, 'Child issues'), h('ul', { class: 'rows' }, children.map(issue => h('li', null,
        h('span', { class: 'grow' }, `#${issue.number} ${issue.title}`), openIssue(issue, act))))] : null,
      button('Close details', () => act('local', { state: { issue: undefined } }), { kind: 'link' })) : null,
    ], { count: issues.length });
  }

  function statusBoard(model, act) {
    const statuses = ['Backlog', 'Ready', 'In Progress', 'In Review', 'Validating', 'Done'];
    const groups = statuses.map(label => ({ label, issues: [] }));
    const other = { label: 'Other', issues: [] };
    for (const issue of model.work.issues) {
      const status = (issue.state || '').toLowerCase() === 'closed' ? 'Done' : issue.status || '';
      const group = groups.find(item => item.label.toLowerCase() === status.trim().toLowerCase());
      (group || other).issues.push(issue);
    }
    if (other.issues.length) groups.push(other);
    return section('Issue status', h('div', { class: 'status-board' }, groups.map(group =>
      h('section', { class: 'status-column', 'aria-label': group.label },
        h('h3', null, group.label, h('span', { class: 'count' }, String(group.issues.length))),
        group.issues.length ? h('ul', { class: 'rows' }, group.issues.map(issue => h('li', null,
          h('span', { class: 'grow' }, `#${issue.number} ${issue.title}`),
          group === other ? pill(issue.status || 'No status') : null,
          openIssue(issue, act))))
          : h('p', { class: 'muted' }, 'No issues.')))), { className: 'progress-board', count: model.work.issues.length });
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
    const persisted = [statusBoard(model, act), V.loopMeter(model, act, false), backlog(model, act, ui)];
    if (!task) return [V.unavailable(model, act), model.workflow ? localPlan(model.workflow, act, ui) : null, ...persisted];
    if (!task.ok) return [V.failure('Could not read tasks', task), model.workflow ? localPlan(model.workflow, act, ui) : null, ...persisted];
    if (!task.value) {
      const hasPlan = model.workflow && (model.workflow.planPath || model.workflow.planError || model.workflow.unplaced.length || model.workflow.stages.some(stage => stage.tasks.length));
      const hasLoop = model.loop && (!model.loop.ok || model.loop.value.status !== 'none');
      const empty = !hasPlan && !hasLoop && !model.work.issues.length && !model.work.pending;
      return [empty ? h('div', { class: 'empty' }, h('p', null, 'No persisted progress yet. Describe the work in chat.'),
        button('Open chat', () => act('command', { id: 'workbench.action.chat.open' }), { kind: 'primary', icon: 'chat' })) : null,
      localPlan(model.workflow, act, ui), ...persisted];
    }
    return [request(task.value, model.workflow, act), stages(task.value, model.workflow, act, ui), ...persisted];
  }

  root.mcWorkflow = { page };
})(typeof window === 'undefined' ? globalThis : window);
