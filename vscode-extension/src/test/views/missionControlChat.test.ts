import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { FrontierContext } from '../../frontierContext';
import { computeNextAction, describeCliError, parseLoopStatus } from '../../views/missionControlData';
import { buildMissionControlModel, MissionControlInput } from '../../views/missionControlModel';
import { readMissionControlModel } from '../../views/missionControlSources';
import { readLocalWorkflow, readWorkflow } from '../../views/missionControlWorkflow';
import { workspace } from '../mocks/vscode';
import { MissionControlProvider } from '../../views/missionControlProvider';
import * as sources from '../../views/missionControlSources';
import { registerFrontierStateDirectory } from '../../utils/frontierPaths';

const NO_TASK = { ok: true as const, value: undefined };
const NO_LOOP = { ok: true as const, value: parseLoopStatus('{"active":false}') };

function loop(iteration: number, review?: object, status = 'active') {
 return { ok: true as const, value: parseLoopStatus(JSON.stringify({
  active: status === 'active', status, iteration, minIterations: 2, maxIterations: 20,
  history: [{ iteration, summary: 'Work checked', ...(review ? { review } : {}) }],
 })) };
}

function model(overrides: Partial<MissionControlInput> = {}) {
 return buildMissionControlModel({ availability: 'ready', task: NO_TASK, loop: NO_LOOP,
  issues: [], setup: [], now: new Date('2026-12-02T12:00:00Z'), ...overrides });
}

function current(input: ReturnType<typeof model>): string | undefined {
 return input.journey.find((step) => step.state === 'current' || step.state === 'blocked')?.id;
}

describe('Mission Control artifact refresh', () => {
 let sandbox: sinon.SinonSandbox;
 let clock: sinon.SinonFakeTimers;
 let root: string;
 let privateRoot: string;
 let provider: MissionControlProvider;
 let closePanel: () => void;
 let reads: sinon.SinonStub;
 const watchers: Array<{
  pattern: vscode.RelativePattern;
  listeners: Map<string, () => void>;
  dispose: sinon.SinonSpy;
 }> = [];

 beforeEach(() => {
  sandbox = sinon.createSandbox();
  clock = sandbox.useFakeTimers();
  root = path.resolve('watch-workspace');
  privateRoot = path.resolve('private-watch-state');
  watchers.length = 0;
  const context = {
   get workspaceRoot() {return root;},
   workspaceState: { inspect: () => ({ mode: 'private', stateRoot: privateRoot }) },
   extensionContext: { extensionUri: vscode.Uri.file('/extension') },
  } as unknown as FrontierContext;
  sandbox.stub(vscode.workspace, 'createFileSystemWatcher').callsFake((pattern) => {
   const listeners = new Map<string, () => void>();
  const subscribe = (event: string) => (listener: (uri: vscode.Uri) => unknown) => {
   listeners.set(event, () => {listener(vscode.Uri.file(path.join(root, 'artifact')));});
    return { dispose: () => {listeners.delete(event);} };
   };
   const dispose = sandbox.spy();
   watchers.push({ pattern: pattern as vscode.RelativePattern, listeners, dispose });
  return { onDidCreate: subscribe('create'), onDidChange: subscribe('change'),
   onDidDelete: subscribe('delete'), dispose,
   ignoreCreateEvents: false, ignoreChangeEvents: false, ignoreDeleteEvents: false };
  });
  sandbox.stub(vscode.window, 'createWebviewPanel').callsFake(() => ({
   webview: { cspSource: 'x', asWebviewUri: (uri: vscode.Uri) => uri,
    postMessage: sandbox.stub().resolves(true), html: '', options: {},
    onDidReceiveMessage: () => ({ dispose: () => undefined }) },
   onDidDispose: (listener: () => void) => {
    closePanel = listener;
    return { dispose: () => undefined };
   },
  } as unknown as vscode.WebviewPanel));
  reads = sandbox.stub(sources, 'readMissionControlModel').resolves(model());
  provider = new MissionControlProvider(context);
 });

 afterEach(() => {
  closePanel?.();
  registerFrontierStateDirectory(root);
  sandbox.restore();
 });

 it('watches bounded workspace artifacts and resolved private task, loop and pending state', async () => {
  assert.equal(watchers.length, 0);
  provider.openDashboard();
  assert.deepEqual(watchers.map((watcher) => watcher.pattern.pattern), [
   '.frontier/issues/*.json', 'docs/execution/plans/*.md', 'issues/*.json',
   'state/{tasks/*.json,loop-state.json,pending-clarification.json,pending-setup.json}',
  ]);
  for (const watcher of watchers) {
   for (const event of ['create', 'change', 'delete']) {
    const previous = reads.callCount;
    watcher.listeners.get(event)?.();
    await clock.tickAsync(250);
    assert.equal(reads.callCount, previous + 1);
   }
  }
  assert.ok(watchers.slice(2).every((watcher) => watcher.pattern.baseUri.fsPath === privateRoot));
  assert.ok(reads.alwaysCalledWithMatch(sinon.match.any, {
   library: false, workflow: false, telemetry: undefined, graph: false, packs: false,
  }));
 });

 it('debounces bursts and cancels pending reads and subscriptions when closed', async () => {
  provider.refresh();
  assert.equal(reads.callCount, 0);
  provider.openDashboard();
  watchers[0].listeners.get('change')?.();
  await clock.tickAsync(200);
  watchers[1].listeners.get('create')?.();
  await clock.tickAsync(249);
  assert.equal(reads.callCount, 0);
  await clock.tickAsync(1);
  assert.equal(reads.callCount, 1);
  const staleCallback = watchers[0].listeners.get('change');
  staleCallback?.();
  closePanel();
  assert.ok(watchers.every((watcher) => watcher.dispose.calledOnce && watcher.listeners.size === 0));
  staleCallback?.();
  provider.refresh();
  await clock.tickAsync(1000);
  assert.equal(reads.callCount, 1);
  provider.openDashboard();
  assert.equal(watchers.length, 8);
 });

 it('rebinds on workspace and private-state root changes detected by refresh', async () => {
  provider.openDashboard();
  const first = watchers.slice();
  root = path.resolve('other-watch-workspace');
  provider.refresh();
  await clock.tickAsync(0);
  assert.ok(first.every((watcher) => watcher.dispose.calledOnce));
  assert.equal(watchers.length, 8);
  assert.equal(watchers[4].pattern.baseUri.fsPath, root);
  const second = watchers.slice(4);
  privateRoot = path.resolve('other-private-watch-state');
  provider.refresh();
  await clock.tickAsync(0);
  assert.ok(second.every((watcher) => watcher.dispose.calledOnce));
  assert.equal(watchers.length, 12);
  assert.equal(watchers[10].pattern.baseUri.fsPath, privateRoot);
  provider.refresh();
  await clock.tickAsync(0);
  assert.equal(watchers.length, 12);
 });

 it('falls back to the registered state resolver without a workspace-state binding', () => {
  registerFrontierStateDirectory(root, privateRoot);
  const context = {
   workspaceRoot: root,
   extensionContext: { extensionUri: vscode.Uri.file('/extension') },
  } as unknown as FrontierContext;
  provider = new MissionControlProvider(context);
  provider.openDashboard();
  assert.equal(watchers[2].pattern.baseUri.fsPath, privateRoot);
 });
});

describe('Mission Control chat-driven next step', () => {
 const approved = { verdict: 'approved', high: 0, medium: 0 };
 const completedPlan = { stages: [], unplaced: [{ text: 'Implement', done: true, line: 1 }] };

 it('opens chat without manufacturing a task or a terminal command', () => {
  const empty = model();
  assert.equal(empty.next.label, 'Open chat');
  assert.equal(empty.next.action, 'workbench.action.chat.open');
  assert.equal(empty.next.command, undefined);
  assert.equal(current(empty), 'task');
  assert.equal(empty.journey[0].label, 'Request');
  assert.match(empty.next.why, /Describe the work in chat/);
 });

 it('uses the active loop without requiring a task record', () => {
  const active = model({ loop: loop(0) });
  assert.equal(current(active), 'build');
  assert.equal(active.status.label, 'Working');
  assert.deepEqual(active.journey.slice(0, 2).map((step) => step.state), ['done', 'done']);
  assert.match(active.next.why, /iteration 0.*minimum of 2/);
  assert.equal(active.next.command, undefined);
 });

 it('advances through review, completion and sign-off from task and loop evidence', () => {
  const review = model({ loop: loop(2), workflow: completedPlan });
  assert.equal(current(review), 'review');
  assert.match(review.next.why, /independent review/i);
  const rejected = model({ loop: loop(2, { verdict: 'changes-requested', high: 1, medium: 0 }) });
  assert.equal(rejected.journey.find((step) => step.id === 'review')?.state, 'blocked');
  const complete = model({ loop: loop(2, approved), workflow: completedPlan });
  assert.equal(current(complete), 'complete');
  assert.match(complete.next.why, /complete the quality loop/);
  const finished = model({ loop: loop(2, approved, 'complete') });
  assert.equal(current(finished), 'signoff');
  assert.match(finished.next.why, /sign-off/);
 });

 it('does not treat a stale or nonzero-finding review as approval', () => {
  const stale = loop(3, approved);
  assert.equal(current(model({ loop: { ok: true, value: { ...stale.value, reviewIsLatest: false } }, workflow: completedPlan })), 'review');
  assert.equal(current(model({ loop: loop(2, { ...approved, medium: 1 }) })), 'review');
  assert.equal(current(model({ loop: loop(0, approved) })), 'build');
 });

 it('uses issues and plan checklists without claiming plan approval', () => {
  const issue = model({ issues: [{ number: 9, title: 'Existing work' }] });
  assert.equal(current(issue), 'plan');
  assert.match(issue.next.why, /1 open issue/);
  const workflow = { stages: [], unplaced: [{ text: 'Implement', done: false, line: 1 }] };
  const planned = model({ workflow });
  assert.equal(current(planned), 'build');
  assert.match(planned.next.why, /0 of 1/);
  assert.match(planned.journey[1].hint, /approval is not inferred/);
  const built = model({ workflow: { ...workflow, unplaced: [{ ...workflow.unplaced[0], done: true }] } });
  assert.equal(current(built), 'review');
  assert.match(built.next.why, /independent review/);
  assert.equal(current(model({ loop: loop(0), workflow: built.workflow })), 'review');
  assert.equal(current(model({ workflow: { ...workflow, truncated: true,
   unplaced: [{ ...workflow.unplaced[0], done: true }] } })), 'build');
 });

 it('preserves task and loop CLI failures and explicit task commands', () => {
  const failure = describeCliError('loop status', 'unreadable');
  assert.equal(computeNextAction(NO_TASK, failure).label, 'Diagnose the CLI');
  assert.equal(computeNextAction(describeCliError('task list', 'failed'), NO_LOOP).label, 'Diagnose the CLI');
  const task = { ok: true as const, value: { id: 'existing-task', title: 'Existing',
   revision: 3, planStatus: 'current', stages: [] } };
  assert.equal(computeNextAction(task, loop(0)).label, 'Record a loop iteration');
  assert.equal(computeNextAction(task, loop(0)).action, undefined);
  assert.match(computeNextAction({ ...task, value: { ...task.value, planStatus: 'changed' } }, NO_LOOP).command ?? '', /task reconcile -Id existing-task/);
 });
});

describe('Mission Control local chat work sources', () => {
 let root: string;
 beforeEach(() => {
  root = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-chat-work-'));
  fs.mkdirSync(path.join(root, 'docs', 'execution', 'plans'), { recursive: true });
  fs.mkdirSync(path.join(root, '.frontier', 'issues'), { recursive: true });
  workspace.isTrusted = true;
 });
 afterEach(() => {
  workspace.isTrusted = true;
  fs.rmSync(root, { recursive: true, force: true });
 });

 function plan(name: string, text: string, modified: number): string {
  const file = path.join(root, 'docs', 'execution', 'plans', name);
  fs.writeFileSync(file, text);
  fs.utimesSync(file, modified, modified);
  return file;
 }

 function createChatContext() {
  const calls: string[] = [];
  const agentx = {
   workspaceRoot: root, githubConnected: false, adoConnected: false,
   extensionContext: { extensionPath: root },
   getPendingClarification: async () => undefined,
   hasCliRuntime: () => true,
   runCli: async (command: string, args: string[]) => {
    calls.push(`${command} ${args.join(' ')}`);
    if (command === 'task') {return '{"ok":true,"tasks":[]}';}
    if (command === 'loop') {return '{"active":false}';}
    throw new Error('Provider unavailable');
   },
  } as unknown as FrontierContext;
  return { agentx, calls };
 }

 it('offers suitable plans without selecting by modification time', () => {
  plan('EXEC-PLAN-old.md', '- [ ] Old work', 100);
  const newest = plan('EXEC-PLAN-new.md', '- [x] Design\n- [ ] Build', 200);
  plan('EXEC-PLAN-malformed.md', '- [] Invalid checkbox', 300);
  plan('EXEC-PLAN-fenced.md', '```md\n- [ ] Example only\n```', 400);
  plan('EXEC-PLAN-large.md', '- [ ] ' + 'x'.repeat(512 * 1024), 500);
  plan('other.md', '- [ ] Not an execution plan', 600);
  const workflow = readLocalWorkflow(root);
  assert.equal(workflow?.planPath, undefined);
  assert.equal(workflow?.plans?.length, 2);
  const selected = readLocalWorkflow(root, path.relative(root, newest));
  assert.deepEqual(selected?.unplaced.map((task) => task.done), [true, false]);
 });

 it('returns no invented work for missing plans or malformed checklists', () => {
  assert.equal(readLocalWorkflow(root), undefined);
  plan('EXEC-PLAN-invalid.md', 'No checklist\n- [y] Invalid', 100);
  assert.equal(readLocalWorkflow(root), undefined);
  assert.equal(readLocalWorkflow(path.join(root, 'missing')), undefined);
 });

 it('uses local issue and plan fallbacks even when the workflow page was not requested', async () => {
  fs.writeFileSync(path.join(root, '.frontier', 'issues', '9.json'), JSON.stringify({ number: 9, title: 'Local work', state: 'open' }));
  const { agentx, calls } = createChatContext();
  const issueOnly = await readMissionControlModel(agentx, { library: false });
  assert.equal(current(issueOnly), 'plan');
  plan('EXEC-PLAN-local.md', '- [ ] Build local work', 100);
  const planned = await readMissionControlModel(agentx, { library: false });
  assert.equal(current(planned), 'build');
  assert.equal(planned.work.issues[0]?.number, 9);
  assert.equal(planned.next.action, 'workbench.action.chat.open');
  assert.ok(calls.every((call) => /^(task list|loop status|issue list)\b/.test(call)));
 });

 it('does not load fallback plan content or run CLI commands in an untrusted workspace', async () => {
  plan('EXEC-PLAN-local.md', '- [ ] Private work', 100);
  workspace.isTrusted = false;
  const { agentx, calls } = createChatContext();
  const restricted = await readMissionControlModel(agentx, { library: false });
  assert.equal(restricted.availability, 'untrusted');
  assert.equal(restricted.workflow, undefined);
  assert.equal(restricted.next.action, undefined);
  assert.deepEqual(calls, []);
 });

 it('rejects escaping plan links and preserves a safe older plan', function () {
  const safe = plan('EXEC-PLAN-safe.md', '- [ ] Safe work', 100);
  const outside = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-outside-plan-'));
  try {
   const external = path.join(outside, 'outside.md');
   fs.writeFileSync(external, '- [ ] Outside work');
   const link = path.join(root, 'docs', 'execution', 'plans', 'EXEC-PLAN-escape.md');
   try {fs.symlinkSync(external, link, 'file');} catch (error) {
    if (['EPERM', 'EACCES', 'ENOSYS'].includes((error as NodeJS.ErrnoException).code ?? '')) {this.skip();}
    throw error;
   }
   assert.equal(readLocalWorkflow(root)?.planPath, path.relative(root, safe));
   assert.match(readWorkflow(root, { stages: [], planPath: link }).planError ?? '', /outside the workspace/);
  } finally {
   fs.rmSync(outside, { recursive: true, force: true });
  }
 });

 it('rejects an execution-plan directory that resolves outside the workspace', function () {
  const outside = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-outside-plans-'));
  try {
   fs.writeFileSync(path.join(outside, 'EXEC-PLAN-outside.md'), '- [ ] Outside work');
   const directory = path.join(root, 'docs', 'execution', 'plans');
   fs.rmdirSync(directory);
   try {fs.symlinkSync(outside, directory, 'junction');} catch (error) {
    if (['EPERM', 'EACCES', 'ENOSYS'].includes((error as NodeJS.ErrnoException).code ?? '')) {this.skip();}
    throw error;
   }
   assert.equal(readLocalWorkflow(root), undefined);
  } finally {
   fs.rmSync(outside, { recursive: true, force: true });
  }
 });
});