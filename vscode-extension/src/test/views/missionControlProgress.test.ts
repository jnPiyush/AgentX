import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as path from 'path';
import * as vm from 'vm';
import { describeCliError, parseLoopStatus } from '../../views/missionControlData';
import { buildMissionControlModel, MissionControlInput, MissionControlModel } from '../../views/missionControlModel';
import { collectOpenableFiles, MISSION_CONTROL_COMMANDS } from '../../views/missionControlProvider';
import { normalizeIssues } from '../../views/workTreeProviderInternals';

type Action = (type: string, data?: Record<string, unknown>) => void;
type Child = RenderNode | string | number | boolean | null | undefined | Child[];
interface RenderNode {
 tag: string;
 attrs: Record<string, unknown>;
 children: Child[];
 style: Record<string, string>;
 appendChild: (child: Child) => void;
 addEventListener: (event: string, handler: unknown) => void;
}
interface Renderer {
 mcViews: { PAGES: string[][]; workSummary: (model: MissionControlModel, act: Action) => RenderNode };
 mcWorkflow: { page: (model: MissionControlModel, act: Action, ui: object) => Child[] };
 mcPages: { dashboard: (model: MissionControlModel, act: Action, ui: object) => RenderNode };
 mcTelemetry: { page: (model: MissionControlModel, act: Action, ui: object) => Child };
 mcVisuals: { page: (model: MissionControlModel, act: Action, ui: object) => Child };
 mcPacks: { page: (model: MissionControlModel, act: Action, ui: object) => Child };
}

function renderers(): Renderer {
 const element = (tag: string, attrs: Record<string, unknown> | null, ...children: Child[]): RenderNode =>
  ({ tag, attrs: attrs ?? {}, children, style: {},
   appendChild: (child: Child) => {children.push(child);},
   addEventListener: () => undefined });
 const sandbox = { mcUi: {
  h: element,
  icon: (name: string) => element('svg', { name }),
  button: (label: string, click: () => void) => element('button', { click }, label),
  plural: (count: number, noun: string) => `${count} ${noun}${count === 1 ? '' : 's'}`,
  ago: () => '',
  pill: (label: string) => element('span', null, label),
  section: (label: string, children: Child, options?: { className?: string; count?: number }) =>
   element('section', { 'aria-label': label, class: options?.className }, children),
  disclosure: (_key: string, _open: boolean, _ui: unknown, _act: Action,
   attrs: Record<string, unknown>, ...children: Child[]) => element('details', attrs, ...children),
 } };
 const context = vm.createContext(sandbox);
 const media = path.resolve(__dirname, '../../../media/mission-control');
 for (const file of ['views.js', 'workflow.js', 'telemetry.js', 'visuals.js', 'packs.js', 'pages.js']) {
  vm.runInContext(fs.readFileSync(path.join(media, file), 'utf8'), context, { filename: file });
 }
 return sandbox as unknown as Renderer;
}

function nodes(child: Child): RenderNode[] {
 if (Array.isArray(child)) { return child.flatMap(nodes); }
 return child && typeof child === 'object' ? [child, ...child.children.flatMap(nodes)] : [];
}

function text(child: Child): string {
 if (Array.isArray(child)) { return child.map(text).join(' '); }
 if (child && typeof child === 'object') { return text(child.children); }
 return child === undefined || child === null || child === false ? '' : String(child);
}

function model(overrides: Partial<MissionControlInput> = {}): MissionControlModel {
 return buildMissionControlModel({ availability: 'ready', task: { ok: true, value: undefined },
  loop: { ok: true, value: parseLoopStatus('{"active":false}') },
  issues: [], setup: [], now: new Date('2026-12-02T12:00:00Z'), ...overrides });
}

describe('Mission Control Progress', () => {
 const render = renderers();
 const ignore: Action = () => undefined;
 const page = (value: MissionControlModel, act = ignore, ui = {}) => render.mcWorkflow.page(value, act, ui);
 const section = (tree: Child, label: string, tag = 'section') =>
  nodes(tree).find(node => node.tag === tag && node.attrs['aria-label'] === label);

 it('filters issue state, status and description without losing linked detail context', () => {
  const value = model({ issues: [
   { number: 1, title: 'Feature', state: 'closed', source: 'local' },
   { number: 2, title: 'Release', state: 'open', status: ' In REVIEW ', parent: 1,
    source: 'local', body: `Deployment${'\n'.repeat(65536)}- [x] Package\n\t- [ ] Verify` },
   { number: 3, title: 'Other release', state: 'open', status: 'Blocked', body: 'Deployment' },
  ] });
  const tree = page(value, ignore, { issueScope: 'Open', issueView: 'List', issueStatus: 'In Review',
   issueQuery: 'deployment', issue: '2' });
  const results = text(section(tree, 'Backlog'));
  assert.match(results, /#2 Release/);
  assert.doesNotMatch(results, /Feature|Other release/);
  assert.match(text(section(tree, 'Issue details', 'aside')), /Parent: #1 Feature.*1 of 2 checklist items done/);
  assert.match(text(page(value, ignore, { issueScope: 'Closed', issueStatus: 'In Review' })), /No matching issues/);
 });

 it('shows the requested reply and only failed calls in a filtered execution timeline', () => {
  const request = { index: 1, at: '', durationMs: 100, turns: 1, prompt: 'Check', reply: 'Review recorded',
   toolCalls: 2, failures: 1, promptTokens: 10, replyTokens: 4, groups: [], filesRead: [],
   skills: ['testing'], agents: ['Reviewer'], activity: [
    { group: 'subagents' as const, name: 'runSubagent', label: 'Reviewer', success: true, at: '' },
    { group: 'commands' as const, name: 'run_in_terminal', success: false, at: '' },
   ] };
  const value = model({ workspace: { name: 'Sample', root: '/sample' }, telemetry: { available: true,
   sessionId: 'current', sessions: [], skippedLines: 0, requests: [request, { ...request, index: 2, reply: 'Last reply' }] } });
  const tree = render.mcTelemetry.page(value, ignore, { request: 1, requestSession: 'current', traceFilter: 'failed' });
  assert.match(text(section(tree, 'Request 1')), /Reviewer.*testing.*Review recorded/);
  const timeline = text(section(tree, 'Calls in execution order', 'ol'));
  assert.match(timeline, /run_in_terminal.*Failed/);
  assert.doesNotMatch(timeline, /Reviewer|Succeeded/);
  const switched = render.mcTelemetry.page(value, ignore, { request: 1, requestSession: 'different' });
  assert.match(text(section(switched, 'Request 2')), /Last reply/);
 });

 it('labels the tab and sidebar link Progress while retaining the workflow page id', () => {
  const tab = render.mcViews.PAGES.find(([id]) => id === 'workflow');
  assert.equal(tab?.[1], 'Progress');
  const calls: unknown[] = [];
  const summary = render.mcViews.workSummary(model(), (type, data) => calls.push({ type, ...data }));
  const link = nodes(summary).find(node => node.tag === 'button' && text(node) === 'Open Progress');
  assert.ok(link);
  (link.attrs.click as () => void)();
  assert.equal(JSON.stringify(calls), JSON.stringify([{ type: 'openPage', page: 'workflow' }]));
 });

 it('shows every persisted status from Backlog through Done and keeps unknown statuses visible', () => {
  const statuses = ['Backlog', 'Ready', 'In Progress', 'In Review', 'Validating', 'Done'];
  const issues = statuses.map((status, index) => ({ number: index + 1, title: `Issue ${index + 1}`, status }));
  const tree = page(model({ issues: [...issues, { number: 7, title: 'Unknown', status: 'Paused' },
   { number: 8, title: 'Unspecified', status: '' }, { number: 9, title: 'Normalized', status: ' in progress ' }] }));
  const board = section(tree, 'Issue status');
  assert.ok(board);
  for (const issue of issues) { assert.match(text(section(board, issue.status)), new RegExp(issue.title)); }
  assert.match(text(section(board, 'In Progress')), /Normalized/);
  assert.match(text(section(board, 'Other')), /Paused.*Unspecified.*No status/);
  assert.doesNotMatch(text(tree), /No persisted progress|No task yet/);
 });

 it('opens board issue details locally without retrying a failed provider', () => {
  const calls: unknown[] = [];
  const tree = page(model({ issues: [{ number: 42, title: 'Persisted issue', status: 'Ready' }] }),
   (type, data) => calls.push({ type, ...data }));
  const button = nodes(section(tree, 'Issue status')).find(node => node.tag === 'button');
  assert.ok(button);
  (button.attrs.click as () => void)();
  assert.equal(JSON.stringify(calls), JSON.stringify([{ type: 'local', state: { issue: '42' }, focus: '#issue-detail' }]));
 });

 it('keeps closed work on Done and shows source-qualified descriptions and children', () => {
  const local = normalizeIssues([
   { number: 1, title: 'Local parent', body: 'Offline description' },
   { number: 2, title: 'Closed child', state: 'closed', body: '## Task context\n- Parent Issue: #1\n' },
  ]).map(issue => ({ ...issue, number: issue.number!, title: issue.title ?? '', source: 'local' as const, key: `local:${issue.number}` }));
  const value = model({ issues: [
   ...local,
   { number: 1, key: 'provider:1', source: 'provider', title: 'Different provider record' },
  ] });
  const tree = page(value, ignore, { issue: 'local:1' });
  assert.match(text(section(section(tree, 'Issue status'), 'Done')), /Closed child/);
  assert.match(text(tree), /Offline description.*Child issues.*Closed child/);
  const selected = nodes(tree).find(node => node.attrs.id === 'issue-detail');
  assert.equal(text(selected), '#1 Local parent');
 });

 it('renders local stages as disclosures instead of flattening them', () => {
  const tree = page(model({ workflow: { planPath: 'docs/plan.md', unplaced: [], stages: [
   { name: 'Design', status: 'done', tasks: [{ text: 'Sketch', done: true, line: 2 }] },
   { name: 'Build', status: 'active', tasks: [{ text: 'Implement', done: false, line: 4 }] },
  ] } }));
  assert.equal(nodes(tree).filter(node => node.tag === 'details').length, 2);
  assert.match(text(tree), /1\. Design.*Sketch.*2\. Build.*Implement/);
 });

 it('renders trusted local stage tasks while CLI task and loop data remain unavailable', () => {
  const tree = page(model({ availability: 'no-runtime', task: undefined, loop: undefined,
   workspace: { root: '/workspace', name: 'workspace' }, workflow: { planPath: 'docs/plan.md', unplaced: [], stages: [
    { name: 'Build', status: 'active', tasks: [{ text: 'Implement offline', done: false, line: 2 }] },
   ] } }));
  assert.match(text(section(tree, 'Local execution plan')), /Build.*Implement offline/);
 });

 it('shows workspace requirements instead of permanent optional-tab loading', () => {
  const value = model({ availability: 'no-workspace' });
  for (const renderer of [render.mcTelemetry, render.mcVisuals, render.mcPacks]) {
   const tree = renderer.page(value, ignore, {});
   assert.match(text(tree), /Open a folder/);
   assert.doesNotMatch(text(tree), /Reading|Looking for/);
  }
 });

 it('shows local checklist progress without task records or inferred approval and opens the source line', () => {
  const planPath = 'docs/execution/plans/EXEC-PLAN-local.md';
  const calls: unknown[] = [];
  const tree = page(model({ workflow: { planPath, stages: [], unplaced: [
   { text: 'Design', done: true, line: 2 }, { text: 'Build', done: false, line: 3 },
  ] } }), (type, data) => calls.push({ type, ...data }));
  const plan = section(tree, 'Local execution plan');
  assert.match(text(plan), /1 of 2 items done/);
  assert.match(text(plan), /approval is not inferred/);
  const meter = nodes(plan).find(node => node.attrs.role === 'progressbar');
  assert.equal(meter?.attrs['aria-valuenow'], '1');
  assert.equal(meter?.attrs['aria-valuemax'], '2');
  const open = nodes(plan).find(node => node.tag === 'button' && text(node) === 'Open "Build" in the plan');
  assert.ok(open);
  (open.attrs.click as () => void)();
  assert.equal(JSON.stringify(calls), JSON.stringify([{ type: 'openFile', path: planPath, line: 3 }]));
  assert.doesNotMatch(text(tree), /No persisted progress|No task yet/);
 });

 it('reports truncated local checklists and read errors without fabricating items', () => {
  const truncated = page(model({ workflow: { stages: [], truncated: true,
   unplaced: [{ text: 'Listed', done: true, line: 1 }] } }));
  assert.match(text(truncated), /Only the first 1 checklist items/);
  const failed = page(model({ workflow: { stages: [], unplaced: [], planError: 'The plan cannot be read' } }));
  assert.match(text(failed), /The plan cannot be read/);
  assert.doesNotMatch(text(failed), /0 of 0 items done|No persisted progress/);
 });

 it('shows the local plan on Overview without requiring a task record', () => {
  const planPath = 'docs/execution/plans/EXEC-PLAN-local.md';
  const calls: unknown[] = [];
  const tree = render.mcPages.dashboard(model({ workflow: { planPath, stages: [],
   unplaced: [{ text: 'Design', done: true, line: 2 }, { text: 'Build', done: false, line: 3 }],
  } }), (type, data) => calls.push({ type, ...data }), { page: 'overview' });
  const plan = section(tree, 'Plan');
  assert.match(text(plan), /1 of 2 checklist items done.*Approval is not inferred/);
  assert.doesNotMatch(text(tree), /No task yet|No local execution-plan checklist found/);
  const link = nodes(plan).find(node => node.tag === 'button' && text(node) === planPath);
  assert.ok(link);
  (link.attrs.click as () => void)();
  assert.equal(JSON.stringify(calls), JSON.stringify([{ type: 'openFile', path: planPath }]));
 });

 it('keeps Overview empty and truncated-plan summaries honest', () => {
  const empty = render.mcPages.dashboard(model(), ignore, { page: 'overview' });
  assert.match(text(section(empty, 'Plan')), /No local execution-plan checklist found/);
  const truncated = render.mcPages.dashboard(model({ workflow: { stages: [], truncated: true,
   unplaced: [{ text: 'Listed', done: true, line: 1 }] } }), ignore, { page: 'overview' });
  assert.match(text(section(truncated, 'Plan')), /1 of 1\+ checklist items done/);
 });

 it('shows active, completed and failed loop status without requiring a task', () => {
  const active = page(model({ loop: { ok: true, value: parseLoopStatus(
   '{"active":true,"status":"active","iteration":1,"minIterations":2}') } }));
  assert.match(text(section(active, 'Quality loop')), /Active.*iteration 1 of minimum 2.*no review yet/);
  assert.doesNotMatch(text(active), /No persisted progress/);
  const complete = page(model({ loop: { ok: true, value: parseLoopStatus(
   '{"active":false,"status":"complete","iteration":2,"minIterations":2}') } }));
  assert.match(text(section(complete, 'Quality loop')), /complete/);
  const failed = page(model({ loop: describeCliError('loop status', 'unreadable') }));
  assert.match(text(failed), /Could not read loop status/);
  assert.doesNotMatch(text(failed), /No persisted progress/);
 });

 it('uses only the allowed chat command for the honest empty state', () => {
  const calls: unknown[] = [];
  const tree = page(model(), (type, data) => calls.push({ type, ...data }));
  assert.match(text(tree), /No persisted progress yet.*Describe the work in chat/);
  assert.match(text(tree), /No local execution-plan checklist found/);
  const chat = nodes(tree).find(node => node.tag === 'button' && text(node) === 'Open chat');
  assert.ok(chat);
  (chat.attrs.click as () => void)();
  assert.equal(JSON.stringify(calls), JSON.stringify([{ type: 'command', id: 'workbench.action.chat.open' }]));
  assert.ok(MISSION_CONTROL_COMMANDS.has('workbench.action.chat.open'));
  assert.doesNotMatch(text(tree), /task create|parsing.*prompt/i);
 });

 it('retains explicit task stage and acceptance views alongside the status board and loop', () => {
  const stages = [{ name: 'design', status: 'done', acceptance: 'accepted' },
   { name: 'build', status: 'active', acceptance: 'changes-requested' }];
  const tree = page(model({ task: { ok: true, value: { id: 'explicit', title: 'Explicit request',
   revision: 2, planStatus: 'current', planPath: 'docs/plan.md', stages } },
  workflow: { stages: stages.map(stage => ({ ...stage, tasks: [] })), unplaced: [] } }));
  assert.match(text(section(tree, 'Request')), /Explicit request/);
  assert.match(text(section(tree, 'Stages')), /signed off.*changes requested/);
  assert.ok(section(tree, 'Issue status'));
  assert.ok(section(tree, 'Quality loop'));
  assert.equal(section(tree, 'Local execution plan'), undefined);
 });

 it('preserves task failures, pending approvals and unavailable states', () => {
  const failed = page(model({ task: describeCliError('task list', 'failed'),
   pending: { kind: 'plan', agentName: 'Engineer' } }));
  assert.match(text(failed), /Could not read tasks/);
  assert.match(text(failed), /Plan approval pending for Engineer/);
  const untrusted = page(model({ availability: 'untrusted' }));
  assert.match(text(untrusted), /trusted workspace/);
  assert.ok(section(untrusted, 'Issue status'));
  assert.doesNotMatch(text(untrusted), /No persisted progress/);
 });

 it('allows opening the local plan inside the workspace but rejects paths outside it', () => {
  const root = path.resolve('progress-workspace');
  const planPath = 'docs/execution/plans/EXEC-PLAN-local.md';
  const local = model({ workspace: { name: 'Progress', root },
   workflow: { planPath, stages: [], unplaced: [] } });
  assert.equal(collectOpenableFiles(local).get(planPath), path.resolve(root, planPath));
  const escaping = { ...local, workflow: { ...local.workflow!, planPath: '../outside.md' } };
  assert.equal(collectOpenableFiles(escaping).has('../outside.md'), false);
 });
});