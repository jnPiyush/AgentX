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
  function backlog(model, act) {
    const pending = model.work.pending;
    return section('Backlog', [pending ? h('div', { class: 'notice warn' }, icon('chat'), h('div', null,
      h('strong', null, `${pending.kind === 'plan' ? 'Plan approval' : 'Clarification'} pending${pending.agentName ? ` for ${pending.agentName}` : ''}`),
      button('Show it', () => act('command', { id: 'frontier.showPendingClarification' }), { kind: 'link' }))) : null,
    model.work.issues.length ? h('ul', { class: 'rows' }, model.work.issues.map(issue => h('li', null,
      h('span', { class: 'num' }, `#${issue.number}`), h('span', { class: 'grow' }, issue.title), issue.status ? pill(issue.status) : null,
      button(`Open issue ${issue.number}`, () => act('openIssue', { number: issue.number }), { kind: 'icon', icon: 'chevron' }))))
      : h('p', { class: 'muted' }, 'No open issues.')], { count: model.work.issues.length });
  }

  /** Workflow page: what the request needs (stages and their tasks), how far it is, and the work around it. */
  function page(model, act, ui) {
    const task = model.task;
    if (!task) return [V.unavailable(model, act), backlog(model, act)];
    if (!task.ok) return [V.failure('Could not read tasks', task), backlog(model, act)];
    if (!task.value) return [h('div', { class: 'empty' }, h('p', null, 'No task yet.'), V.nextStep(model, act)), backlog(model, act)];
    return [request(task.value, model.workflow, act), stages(task.value, model.workflow, act, ui), backlog(model, act)];
  }

  root.mcWorkflow = { page };
})(typeof window === 'undefined' ? globalThis : window);
