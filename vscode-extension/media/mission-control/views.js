'use strict';
// Mission Control parts shared by the sidebar and the dashboard, built from the host's model.
(function (root) {
  const { h, icon, button, plural, pill, section } = root.mcUi;
  const PAGES = [['overview', 'Overview', 'home'], ['workflow', 'Workflow', 'map'],
    ['telemetry', 'Telemetry', 'pulse'], ['visuals', 'Visuals', 'graph'], ['library', 'Skills & packs', 'box'], ['setup', 'Setup', 'gear']];
  /** Plan approval state: label, tone, explanation. */
  const PLAN_TEXT = {
    current: ['current', 'good', 'The plan matches the approved revision.'],
    changed: ['changed since approval', 'warn', 'Re-approve the plan, then reconcile so stage acceptance matches it.'],
    unavailable: ['unavailable', 'warn', 'The plan file cannot be read.'],
    unbound: ['not bound', '', 'This task has no plan yet.'],
  };
  const STEP_ICON = { done: 'check', current: 'dot', blocked: 'alert', todo: 'circle' };
  const STEP_WORD = { done: 'done', current: 'you are here', blocked: 'needs you', todo: 'not started' };

  function statusChip(model) {
    return h('span', { class: `chip status-${model.status.key}`, role: 'status' }, h('span', { class: 'dot', 'aria-hidden': 'true' }), model.status.label);
  }

  /** Header with the status chip, the workspace, Refresh and (in the sidebar) Open dashboard. */
  function header(model, act, mode) {
    const sidebar = mode === 'sidebar';
    const workspace = model.workspace ? h('span', { class: 'muted workspace', title: model.workspace.root }, model.workspace.name) : null;
    return h('header', { class: 'mc-header' },
      h('div', { class: 'title-row' },
        h('h1', { class: sidebar ? 'sr-only' : undefined }, 'Mission Control'),
        statusChip(model),
        sidebar ? workspace : null,
        h('span', { class: 'spacer' }),
        button('Refresh', () => act('refresh'), { kind: 'icon', icon: 'refresh', id: 'header-refresh' }),
        sidebar ? button('Open dashboard', () => act('openPage', { page: 'overview' }), { kind: 'icon', icon: 'expand' }) : null),
      sidebar ? null : workspace);
  }

  /** Things that need the user now, most urgent first; nothing when all is well. */
  function needsList(model, act, compact) {
    if (!model.needs.length) return null;
    return section('Needs you', h('ul', { class: 'needs' }, model.needs.map(need => h('li', { class: `need tone-${need.tone}` },
      icon(need.tone === 'info' ? 'info' : 'alert'),
      h('div', { class: 'need-text' }, h('strong', null, need.title), need.detail ? h('span', { class: compact ? 'clamp' : '' }, need.detail) : null),
      need.page && (compact || need.page !== 'overview') ? button(`Open ${need.page}`, () => act('openPage', { page: need.page }), { kind: 'icon', icon: 'chevron' }) : null))),
    { count: model.needs.length, className: 'needs-block' });
  }

  /** The journey: every step of the work with "you are here" (a checklist in the sidebar, a strip in the dashboard). */
  function journey(model, compact) {
    const steps = model.journey;
    const here = steps.find(step => step.state === 'current' || step.state === 'blocked');
    const mark = step => h('span', { class: 'step-mark' }, icon(STEP_ICON[step.state] || 'circle'));
    if (compact) {
      return h('ol', { class: 'checklist', 'aria-label': 'Where the work is' }, steps.map(step => h('li', {
        class: `step state-${step.state}`, 'aria-current': step === here ? 'step' : undefined,
      }, mark(step), h('span', { class: 'step-label' }, step.label), h('span', { class: 'sr-only' }, `: ${STEP_WORD[step.state] || step.state}. `),
      step === here || step.state === 'done' ? h('span', { class: 'step-hint' }, step.hint) : null)));
    }
    return h('div', { class: 'journey' },
      h('ol', { class: 'steps', 'aria-label': 'Where the work is' }, steps.map(step => h('li', {
        class: `step state-${step.state}`, 'aria-current': step === here ? 'step' : undefined, title: step.hint,
      }, mark(step), h('span', { class: 'step-label' }, step.label), h('span', { class: 'sr-only' }, `: ${STEP_WORD[step.state] || step.state}`)))),
      h('p', { class: 'here' }, here ? [h('strong', null, `${here.label}: `), here.hint] : 'Every step is done.'));
  }

  /** Exactly one next step: what to do, the exact command, and why. Nothing runs without a click. */
  function nextStep(model, act) {
    const next = model.next;
    return section('Next step', h('div', { class: 'next-card' },
      h('div', { class: 'next-title' }, icon(next.command ? 'play' : 'check'), h('strong', null, next.label)),
      next.command ? h('code', { class: 'command' }, next.command) : null,
      h('p', { class: 'muted why' }, next.why),
      next.command ? h('div', { class: 'actions' },
        button('Prepare in terminal', () => act('prepare'), { kind: 'primary', icon: 'terminal', title: 'Types the command into a Frontier terminal without running it' }),
        button('Copy', () => act('copy'), { icon: 'copy', title: 'Copy the command' })) : null));
  }

  /** Quality loop meter: iterations against the minimum and the last review. */
  function loopMeter(model, act, compact) {
    const loop = model.loop;
    if (!loop) return null;
    if (!loop.ok) return section('Quality loop', failure('Could not read loop status', loop));
    const state = loop.value;
    if (state.status === 'none') return section('Quality loop', h('p', { class: 'muted' }, 'No quality loop is running.'));
    const minimum = Math.max(1, state.minIterations);
    const percent = Math.min(100, Math.round((state.iteration / minimum) * 100));
    const fill = h('span', { class: `fill${percent >= 100 ? ' full' : ''}` });
    fill.style.width = `${percent}%`;
    const review = state.lastReview;
    const reviewText = !review ? 'no review yet' : review.verdict === 'approved' ? `approved (${review.high} high, ${review.medium} medium)` : 'changes requested';
    return section('Quality loop', [
      h('div', { class: 'meter-row' }, h('span', null, state.active ? 'Active' : state.status), h('span', { class: 'muted' }, `iteration ${state.iteration} of minimum ${state.minIterations}`)),
      h('div', { class: 'meter', role: 'progressbar', 'aria-valuemin': '0', 'aria-valuemax': String(minimum), 'aria-valuenow': String(Math.min(state.iteration, minimum)), 'aria-label': 'Iterations against the minimum' }, fill),
      h('div', { class: 'review-line' }, icon('eye'), 'Last review: ', pill(reviewText, !review ? '' : review.verdict === 'approved' && !review.high && !review.medium ? 'good' : 'warn'),
        review && !state.reviewIsLatest ? h('span', { class: 'muted' }, ' (on an earlier iteration)') : null),
      compact ? button('Loop history', () => act('openPage', { page: 'overview' }), { kind: 'link', icon: 'chevron' }) : null,
    ]);
  }

  function workSummary(model, act) {
    const pending = model.work.pending;
    return section('Work', h('div', { class: 'work-line' },
      h('span', null, icon('chat'), pending ? `${pending.kind === 'plan' ? 'Plan approval' : 'Clarification'} pending${pending.agentName ? ` (${pending.agentName})` : ''}` : 'No pending clarification'),
      h('span', null, icon('list'), plural(model.work.issues.length, 'open issue')),
      button('Open the workflow', () => act('openPage', { page: 'workflow' }), { kind: 'icon', icon: 'chevron' })));
  }

  function failure(label, read) {
    return h('div', { class: 'notice error', role: 'alert' }, icon('alert'), h('div', null, h('strong', null, label), h('span', { title: read.full }, read.short)));
  }

  /** Why task and loop data are missing, with the actions that fix it. */
  function unavailable(model, act) {
    const text = {
      'no-workspace': ['Open a folder to see Mission Control.', []],
      untrusted: ['Backlog, plan and loop data come from the Frontier CLI, which runs only in a trusted workspace.', [['Manage workspace trust', 'workbench.trust.manage']]],
      'no-runtime': ['Frontier is not initialized in this workspace yet. Initialize it to track the backlog, plan and quality loop here; add CLI support to use the agents from GitHub Copilot CLI.',
        [['Initialize workspace', 'frontier.initializeLocalRuntime', 'primary'], ['Initialize CLI', 'frontier.initializeCli']]],
    }[model.availability];
    if (!text) return null;
    return h('div', { class: 'notice info' }, icon('info'), h('div', null, h('span', null, text[0]),
      text[1].length ? h('div', { class: 'actions' }, text[1].map(([label, id, kind]) => button(label, () => act('command', { id }), { kind: kind || 'link' }))) : null));
  }

  function nowCard(model) {
    const task = model.task;
    if (!task) return null;
    if (!task.ok) return section('Now', failure('Could not read tasks', task));
    if (!task.value) return section('Now', [h('p', { class: 'task-title muted' }, 'No task yet'), journey(model, true)]);
    return section('Now', [h('p', { class: 'task-title' }, task.value.title, h('span', { class: 'muted' }, ` rev ${task.value.revision}`)), journey(model, true)]);
  }

  function pageLinks(act) {
    return h('nav', { class: 'page-links', 'aria-label': 'Dashboard pages' }, PAGES.map(([page, label, name]) =>
      button(label, () => act('openPage', { page }), { kind: 'link', icon: name })));
  }

  /** The compact sidebar: needs, now and journey, the next step, the loop meter and work. */
  function sidebar(model, act) {
    const ready = model.availability === 'ready';
    return h('main', { class: 'mc sidebar' }, header(model, act, 'sidebar'), unavailable(model, act), needsList(model, act, true),
      ready ? nowCard(model) : null, ready ? nextStep(model, act) : null, ready ? loopMeter(model, act, true) : null,
      model.availability !== 'no-workspace' ? workSummary(model, act) : null, model.availability !== 'no-workspace' ? pageLinks(act) : null);
  }

  root.mcViews = { PAGES, PLAN_TEXT, header, needsList, journey, nextStep, loopMeter, workSummary, failure, unavailable, nowCard, sidebar };
})(typeof window === 'undefined' ? globalThis : window);
