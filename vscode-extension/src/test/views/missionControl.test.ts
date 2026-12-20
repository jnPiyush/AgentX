/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { workspace } from '../mocks/vscode';
import { computeNextAction, describeCliError, parseLoopStatus, pickOpenTaskId } from '../../views/missionControlData';
import { buildJourney, buildMissionControlModel, buildNeeds, MissionControlModel } from '../../views/missionControlModel';
import { readMissionControlModel, readOpenIssues } from '../../views/missionControlSources';
import { collectOpenableFiles, MISSION_CONTROL_COMMANDS, MissionControlProvider } from '../../views/missionControlProvider';
import { renderMissionControlHtml } from '../../views/missionControlHtml';
import { normalizeIssues } from '../../views/workTreeProviderInternals';

const TASK_ID = '20261128-0100-adopt-task-records';
const TASK_LIST = JSON.stringify({ ok: true, tasks: [
  { id: '20261127-0900-older-task', open: true, updatedAt: '2026-11-27T09:00:00.000Z' },
  { id: TASK_ID, open: true, updatedAt: '2026-11-28T01:05:00.000Z' },
  { id: '20261128-0200-closed-task', open: false, updatedAt: '2026-11-28T02:00:00.000Z' },
] });
const EMPTY_LIST = JSON.stringify({ ok: true, tasks: [] });
const NO_LOOP = '{"active":false}';

function taskShow(planStatus: string, build = 'active'): string {
  return JSON.stringify({ ok: true, planStatus, task: { id: TASK_ID, title: 'Adopt task records', revision: 4, plan: { path: 'docs/plan.md', revision: 2 },
    stages: [{ name: 'design', status: 'done', acceptance: { state: 'accepted' } }, { name: 'build', status: build, acceptance: null }] } });
}

function loopStatus(iteration: number, minIterations: number, review?: object, status = 'active'): string {
  const history: any[] = [{ iteration: 0, summary: 'Loop started', timestamp: '2026-11-28T09:00:00Z' }];
  if (iteration > 0) {history.push({ iteration, summary: 'Checked', outcome: 'pass', timestamp: '2026-11-28T10:00:00Z', ...(review ? { review } : {}) });}
  return JSON.stringify({ active: status === 'active', status, iteration, minIterations, maxIterations: 20, history });
}

const task = (planStatus: string, build = 'active') => ({ ok: true as const, value: { id: TASK_ID, title: 't', revision: 4, planStatus, planPath: 'docs/plan.md', planRevision: 2,
  stages: [{ name: 'design', status: 'done', acceptance: 'accepted' }, { name: 'build', status: build }] } });
const loop = (output: string) => ({ ok: true as const, value: parseLoopStatus(output) });

describe('Mission Control repair contracts', () => {
  it('does not mark Build done merely because an active loop reached its minimum', () => {
    const journey = buildJourney({ ok: true, value: undefined }, loop(loopStatus(1, 1)),
      { issueCount: 0, plan: { total: 3, done: 0 } });
    assert.equal(journey.find(step => step.id === 'build')?.state, 'current');
  });

  it('preserves closed board records and source identity without changing open-list defaults', async () => {
    const root = createRoot();
    const { context } = createContext(root, { 'issue list': JSON.stringify([
      { number: 1, title: 'Closed', state: 'closed', status: 'Done', body: 'Completed body' },
      { number: 2, title: 'Open', state: 'open', parent: 1 },
    ]) });
    assert.deepEqual((await readOpenIssues(context, root, true)).map(issue => issue.number), [2]);
    const board = await readOpenIssues(context, root, true, true);
    assert.equal(board[0].key, 'provider:1');
    assert.equal(board[0].body, 'Completed body');
    assert.equal(board[1].parent, 1);
  });

  it('reads trusted local stage tasks without a CLI and retains persisted body hierarchy', async () => {
    const root = createRoot();
    const directory = path.join(root, 'docs', 'execution', 'plans');
    fs.mkdirSync(directory, { recursive: true });
    fs.writeFileSync(path.join(directory, 'EXEC-PLAN-local.md'), '## Design\n- [x] Sketch\n## Build\n- [ ] Implement\n');
    fs.writeFileSync(path.join(root, '.frontier', 'issues', '2.json'), JSON.stringify({ number: 2, title: 'Child', body: '## Task context\n- Parent Issue: #1\n' }));
    const { context, calls } = createContext(root, {}, false);
    const model = await readMissionControlModel(context, { library: false, workflow: true });
    assert.equal(model.availability, 'no-runtime');
    assert.equal(model.task, undefined);
    assert.equal(model.loop, undefined);
    assert.deepEqual(model.workflow?.stages.map(stage => stage.name), ['Design', 'Build']);
    assert.equal(model.work.issues[0].parent, 1);
    assert.equal(model.work.issues[0].key, 'local:2');
    assert.deepEqual(calls, []);
  });

  it('does not infer parents from arbitrary issue mentions and prefers explicit relationships', () => {
    const records = normalizeIssues([
      { number: 1, body: 'Discuss #8 and Parent Issue: #9 in prose.' },
      { number: 2, parent: 4, body: '- Parent Issue: #3\n' },
    ]);
    assert.equal(records[0].parent, undefined);
    assert.equal(records[1].parent, 4);
  });
});

function createRoot(): string {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-mission-control-'));
  fs.mkdirSync(path.join(root, '.frontier', 'issues'), { recursive: true });
  return root;
}

function createContext(root: string | undefined, outputs: Record<string, string | Error>, cliRuntime = true) {
  const calls: string[] = [];
  const context = {
    workspaceRoot: root, githubConnected: true, adoConnected: false, extensionContext: { extensionPath: root ?? os.tmpdir(), extensionUri: vscode.Uri.file(os.tmpdir()) },
    getPendingClarification: async () => undefined,
    hasCliRuntime: () => cliRuntime,
    getCliCommand: () => '/ext/frontier.ps1',
    runCli: async (command: string, args: string[]) => {
      calls.push([command, ...args].join(' '));
      const output = outputs[`${command} ${args[0]}`] ?? '[]';
      if (output instanceof Error) {throw output;}
      return output;
    },
  } as any;
  return { context, calls };
}

describe('Mission Control data', () => {
  it('picks the most recently updated open task with a valid id', () => {
    assert.equal(pickOpenTaskId(TASK_LIST), TASK_ID);
    assert.equal(pickOpenTaskId(EMPTY_LIST), undefined);
    assert.equal(pickOpenTaskId(JSON.stringify({ ok: true, tasks: [{ id: '../escape', open: true }, { id: '-Id', open: true }] })), undefined);
    assert.throws(() => pickOpenTaskId('not json'), /unreadable JSON/);
  });

  it('reads loop history and whether the latest iteration carries the review', () => {
    const reviewed = parseLoopStatus(loopStatus(2, 1, { verdict: 'approved', high: 0, medium: 0 }));
    assert.equal(reviewed.history.length, 2);
    assert.equal(reviewed.history[1].at, '2026-11-28T10:00:00Z');
    assert.equal(reviewed.reviewIsLatest, true);
    assert.equal(parseLoopStatus(NO_LOOP).status, 'none');
  });

  it('keeps error reasons short and the full text available', () => {
    assert.equal(describeCliError('loop status', new Error('Command timed out after 30000ms')).short, 'loop status timed out');
    assert.equal(describeCliError('task list', new Error('Command failed with exit code 2')).short, 'task list exited with code 2');
    const long = describeCliError('task show', new Error('x'.repeat(200)));
    assert.ok(long.short.length <= 60 && long.full.includes('x'.repeat(200)));
  });

  it('computes exactly one next step for every state', () => {
    assert.equal(computeNextAction({ ok: true, value: undefined }, loop(NO_LOOP)).label, 'Open chat');
    assert.match(String(computeNextAction(task('changed'), loop(NO_LOOP)).command), new RegExp(`-Id ${TASK_ID} -ExpectedRevision 4`));
    assert.equal(computeNextAction(describeCliError('task list', 'x'), loop(NO_LOOP)).label, 'Diagnose the CLI');
    assert.equal(computeNextAction(task('current'), loop(loopStatus(0, 1))).label, 'Record a loop iteration');
    assert.equal(computeNextAction(task('current'), loop(loopStatus(1, 1, { verdict: 'approved', high: 0, medium: 1 }))).label, 'Record a review iteration');
    assert.equal(computeNextAction(task('current'), loop(loopStatus(2, 1, { verdict: 'approved', high: 0, medium: 0 }))).label, 'Complete the loop');
    assert.equal(computeNextAction(task('current'), loop(NO_LOOP)).command, undefined);
  });
});

describe('Mission Control model', () => {
  const states = (journey: { state: string }[]) => journey.map((step) => step.state).join(',');

  it('shows where the work is: one current step, nothing after a blocked step', () => {
    assert.equal(states(buildJourney({ ok: true, value: undefined }, loop(NO_LOOP))), 'current,todo,todo,todo,todo,todo');
    assert.equal(states(buildJourney(task('current'), loop(loopStatus(1, 3)))), 'done,done,current,todo,todo,todo');
    assert.equal(states(buildJourney(task('changed'), loop(loopStatus(1, 3)))), 'done,blocked,todo,todo,todo,todo');
    assert.equal(states(buildJourney(task('current', 'done'), loop(loopStatus(3, 3, { verdict: 'changes-requested', high: 1, medium: 0 })))), 'done,done,done,blocked,todo,todo');
    assert.equal(states(buildJourney(describeCliError('task list', 'x'), loop(NO_LOOP))), 'blocked,todo,todo,todo,todo,todo');
  });

  it('lists what needs the user, errors first', () => {
    const base = { availability: 'ready' as const, issues: [], setup: [], now: new Date() };
    const needs = buildNeeds({ ...base, task: task('changed'), loop: describeCliError('loop status', 'down'), pending: { agentName: 'Engineer' } });
    assert.deepEqual(needs.map((need) => need.tone), ['error', 'warn', 'warn']);
    assert.equal(needs[1].page, 'workflow');
    const due = buildNeeds({ ...base, task: task('current'), loop: loop(loopStatus(3, 3)) });
    assert.deepEqual(due.map((need) => need.title), ['An independent review is due']);
  });

  it('derives the status chip and hides task data when the CLI is unavailable', () => {
    const base = { issues: [], setup: [], now: new Date('2026-11-28T12:00:00Z') };
    assert.equal(buildMissionControlModel({ ...base, availability: 'ready', task: task('changed'), loop: loop(NO_LOOP) }).status.label, 'Needs you');
    assert.equal(buildMissionControlModel({ ...base, availability: 'ready', task: task('current'), loop: loop(loopStatus(1, 3)) }).status.label, 'Working');
    const restricted = buildMissionControlModel({ ...base, availability: 'untrusted' });
    assert.equal(restricted.status.label, 'Restricted');
    assert.equal(restricted.task, undefined);
    assert.equal(restricted.journey.length, 0);
    assert.equal(restricted.generatedAt, '2026-11-28T12:00:00.000Z');
  });
});

describe('Mission Control sources and provider', () => {
  let sandbox: sinon.SinonSandbox;
  beforeEach(() => { sandbox = sinon.createSandbox(); });
  afterEach(() => { sandbox.restore(); workspace.isTrusted = true; });

  function dashboard() {
    const { context } = createContext(createRoot(), { 'task list': EMPTY_LIST, 'loop status': NO_LOOP });
    const models: MissionControlModel[] = [];
    const messages: string[] = [];
    let send!: (message: unknown) => void;
    let close!: () => void;
    const webview = {
      cspSource: 'x', asWebviewUri: (uri: vscode.Uri) => uri,
      postMessage: async ({ type, model }: { type: string; model?: MissionControlModel }) => {
        messages.push(type);
        if (model) {models.push(model);}
        return true;
      },
      onDidReceiveMessage: (listener: typeof send) => { send = listener; return new vscode.Disposable(() => undefined); },
    };
    sandbox.stub(vscode.window, 'createWebviewPanel').returns({
      webview, onDidDispose: (listener: () => void) => { close = listener; },
    } as unknown as vscode.WebviewPanel);
    const provider = new MissionControlProvider(context);
    provider.openDashboard();
    return { context, provider, models, messages, send, close };
  }

  it('renders the workspace and Visuals while the issue provider is still pending', async () => {
    const { context, models, send } = dashboard();
    let releaseIssues!: (output: string) => void;
    const issues = new Promise<string>(resolve => { releaseIssues = resolve; });
    const runCli = sandbox.stub(context, 'runCli').callThrough();
    runCli.withArgs('issue').returns(issues);
    send({ type: 'ready', page: 'overview' });
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(models.at(-1)?.availability, 'ready');
    assert.equal(models.at(-1)?.loop?.ok, true);
    assert.equal(models.at(-1)?.work.issuesLoading, true);
    send({ type: 'page', page: 'visuals' });
    await new Promise(resolve => setImmediate(resolve));
    assert.ok(models.at(-1)?.graph);
    releaseIssues('[{"number":9,"title":"Late issue","state":"open"}]');
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(models.at(-1)?.work.issues[0]?.title, 'Late issue');
    assert.ok(!models.at(-1)?.work.issuesLoading);
    assert.ok(models.at(-1)?.graph);
    sinon.assert.calledOnce(runCli.withArgs('issue'));
  });

  it('ignores a closed panel read even when the same workspace is reopened', async () => {
    const { context, models, provider, close, send } = dashboard();
    let release!: (output: string) => void;
    const slow = new Promise<string>(resolve => { release = resolve; });
    sandbox.stub(context, 'runCli').callThrough().withArgs('issue').onFirstCall().returns(slow);
    send({ type: 'ready', page: 'overview' });
    close();
    provider.openDashboard();
    send({ type: 'ready', page: 'overview' });
    await new Promise(resolve => setImmediate(resolve));
    const latest = models.at(-1);
    assert.equal(latest?.work.issues.length, 0);
    assert.ok(!latest?.work.issuesLoading);
    release('[{"number":1,"title":"Obsolete"}]');
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(models.at(-1), latest);
  });

  it('notifies the webview of an initial failure and recovers on refresh', async () => {
    const { context, messages, models, send } = dashboard();
    sandbox.stub(context, 'getPendingClarification').onFirstCall().rejects(new Error('Unavailable'));
    sandbox.stub(vscode.window, 'showWarningMessage').resolves(undefined);
    send({ type: 'ready', page: 'overview' });
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(messages.at(-1), 'readError');
    send({ type: 'refresh' });
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(messages.at(-1), 'model');
    assert.equal(models.at(-1)?.loop?.ok, true);
    assert.ok(!models.at(-1)?.work.issuesLoading);
  });

  it('reads the chosen task, its plan status and the loop with read-only commands only', async () => {
    const { context, calls } = createContext(createRoot(), { 'task list': TASK_LIST, 'task show': taskShow('current'), 'loop status': loopStatus(1, 3) });
    const model = await readMissionControlModel(context, { library: false });
    assert.equal(model.availability, 'ready');
    assert.ok(calls.includes(`task show -Id ${TASK_ID} -Json`));
    assert.deepEqual(calls.filter((call) => !/^(task (list|show)|loop status|issue list)\b/.test(call)), []);
    assert.equal(model.next.label, 'Record a loop iteration');
    assert.ok(model.setup.some((fact) => fact.label === 'GitHub MCP' && fact.value === 'connected'));
    assert.equal(model.library, undefined);
  });

  it('turns a CLI failure into one reason and keeps the rest of the model', async () => {
    const { context } = createContext(createRoot(), { 'task list': new Error('Command failed with exit code 1'), 'loop status': loopStatus(1, 3) });
    const model = await readMissionControlModel(context, { library: false });
    assert.equal(model.task?.ok, false);
    assert.equal(model.status.label, 'Blocked');
    assert.equal(model.next.label, 'Diagnose the CLI');
  });

  it('makes no CLI call when the workspace is untrusted or the runtime is missing, and falls back to local issues', async () => {
    workspace.isTrusted = false;
    const root = createRoot();
    fs.writeFileSync(path.join(root, '.frontier', 'issues', '9.json'), JSON.stringify({ number: 9, title: 'Local issue', state: 'open', status: 'Backlog' }), 'utf-8');
    const untrusted = createContext(root, {});
    const model = await readMissionControlModel(untrusted.context, { library: false });
    assert.equal(model.availability, 'untrusted');
    assert.equal(untrusted.calls.length, 0);
    assert.deepEqual(model.work.issues.map((issue) => issue.number), [9]);
    workspace.isTrusted = true;
    const missing = createContext(root, {}, false);
    assert.equal((await readMissionControlModel(missing.context, { library: false })).availability, 'no-runtime');
    assert.equal(missing.calls.length, 0);
  });

  it('opens only the plan inside the workspace and listed library files', () => {
    const base = buildMissionControlModel({ availability: 'ready', workspace: { name: 'w', root: '/w' }, task: task('current'), loop: loop(NO_LOOP), issues: [], setup: [], now: new Date(),
      library: { skills: [{ name: 's', group: 'g', path: '/ext/s.md' }], templates: [] } });
    const files = collectOpenableFiles(base);
    assert.equal(files.get('docs/plan.md'), path.resolve('/w', 'docs/plan.md'));
    assert.equal(files.get('/ext/s.md'), '/ext/s.md');
    const escaping = { ...base, task: { ok: true as const, value: { ...task('current').value, planPath: '../outside.md' } } };
    assert.equal(collectOpenableFiles(escaping).has('../outside.md'), false);
  });

  it('serves a strict-CSP shell with a nonce on every script', () => {
    const webview = { cspSource: 'vscode-resource:', asWebviewUri: (uri: vscode.Uri) => uri } as any;
    const html = renderMissionControlHtml(webview, vscode.Uri.file('/media'), 'overview', 'abc123');
    assert.match(html, /script-src 'nonce-abc123'/);
    assert.ok(!html.includes('unsafe-inline') && !html.includes('unsafe-eval'));
    assert.equal((html.match(/<script /g) || []).length, (html.match(/nonce="abc123"/g) || []).length);
    assert.match(html, /data-mode="dashboard"/);
  });

  it('runs only allow-listed commands requested by the webview', async () => {
    const { context } = createContext(createRoot(), { 'task list': EMPTY_LIST, 'loop status': NO_LOOP });
    const provider = new MissionControlProvider(context);
    let handler: (message: unknown) => void = () => undefined;
    const webview = { cspSource: 'x', asWebviewUri: (uri: vscode.Uri) => uri, postMessage: async () => true, options: {}, html: '',
      onDidReceiveMessage: (listener: (message: unknown) => void) => { handler = listener; return { dispose: () => undefined }; } };
    sandbox.stub(vscode.window, 'createWebviewPanel').returns({ webview, onDidDispose: () => ({ dispose: () => undefined }) } as any);
    provider.openDashboard();
    const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
    handler({ type: 'command', id: 'workbench.action.terminal.sendSequence' });
    handler({ type: 'command', id: 'frontier.addSkill' });
    handler({ type: 'command', id: 'workbench.action.chat.open', arguments: ['untrusted text'] });
    await new Promise((resolve) => setTimeout(resolve, 0));
    assert.deepEqual(execute.getCalls().map((call) => call.args), [['frontier.addSkill'], ['workbench.action.chat.open']]);
    assert.ok(MISSION_CONTROL_COMMANDS.has('frontier.showPendingClarification'));
  });
});
