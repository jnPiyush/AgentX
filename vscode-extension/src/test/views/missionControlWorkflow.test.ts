/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { TaskSnapshot } from '../../views/missionControlData';
import { MissionControlProvider } from '../../views/missionControlProvider';
import { parsePlanTasks, readLocalWorkflow, readWorkflow } from '../../views/missionControlWorkflow';

const tempRoot = () => fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-mc-workflow-'));
const PLAN = [
  '# Plan', '- [x] Agree the goal', '## Stage: design', '- [x] Sketch the flows', '- [ ] Pick a layout',
  '### Notes on building', '- [ ] Still a design task', '```', '- [ ] not a task (code)', '```',
  '## Milestones', '1. sprint-build - one engineer per feature', '   - [X] Split the CLI', '   - [ ] Webview', '2. build - final polish',
  '   - [ ] Tidy', '- [ ] After the list stages', '## Test', '* [ ] Run the checks', '- plain bullet, not a task',
].join('\n');
const task = (planPath?: string): TaskSnapshot => ({ id: 't-1', title: 'T', revision: 1, planPath, planStatus: 'current',
  stages: [{ name: 'design', status: 'done' }, { name: 'build', status: 'active' }, { name: 'sprint-build', status: 'planned' }, { name: 'test', status: 'planned' }] });

describe('Mission Control workflow', () => {
  let sandbox: sinon.SinonSandbox;
  beforeEach(() => { sandbox = sinon.createSandbox(); });
  afterEach(() => { sandbox.restore(); });

  it('groups local checklist tasks by stage without requiring CLI stage records', () => {
    const root = tempRoot();
    const folder = path.join(root, 'docs', 'execution', 'plans');
    fs.mkdirSync(folder, { recursive: true });
    fs.writeFileSync(path.join(folder, 'EXEC-PLAN-local.md'), '## Stage: Design\n- [x] Sketch\n## Build\n- [ ] Implement\n```\n## Fake\n- [ ] Ignore\n```');
    const workflow = readLocalWorkflow(root)!;
    assert.deepEqual(workflow.stages.map(stage => [stage.name, stage.status, stage.tasks[0].text]),
      [['Design', 'done', 'Sketch'], ['Build', 'active', 'Implement']]);
    assert.equal(workflow.unplaced.length, 0);
  });

  it('requires explicit selection for ambiguous plans regardless of modification time', () => {
    const root = tempRoot();
    const folder = path.join(root, 'docs', 'execution', 'plans');
    fs.mkdirSync(folder, { recursive: true });
    for (const name of ['a', 'b']) {fs.writeFileSync(path.join(folder, `EXEC-PLAN-${name}.md`), `## Build\n- [ ] ${name}`);}
    const first = readLocalWorkflow(root)!;
    assert.equal(first.planPath, undefined);
    assert.equal(first.plans?.length, 2);
    const chosen = first.plans![0];
    fs.utimesSync(path.join(folder, 'EXEC-PLAN-b.md'), new Date(), new Date(Date.now() + 100000));
    assert.equal(readLocalWorkflow(root, chosen)?.planPath, chosen);
    assert.equal(readLocalWorkflow(root, '../outside.md')?.planError?.includes('cannot be read'), true);
  });

  it('places checklist items under the stage a heading or list item names, skipping code', () => {
    const { byStage, unplaced } = parsePlanTasks(PLAN, ['design', 'build', 'sprint-build', 'test']);
    const texts = (name: string) => (byStage.get(name) ?? []).map((item) => `${item.done ? 'x' : ' '} ${item.text}@${item.line}`);
    assert.deepEqual(texts('design'), ['x Sketch the flows@4', '  Pick a layout@5', '  Still a design task@7']);
    assert.deepEqual(texts('sprint-build'), ['x Split the CLI@13', '  Webview@14']);
    assert.deepEqual(texts('build'), ['  Tidy@16']);
    assert.deepEqual(texts('test'), ['  Run the checks@19']);
    assert.deepEqual(unplaced.map((item) => item.text), ['Agree the goal', 'After the list stages']);
  });

  it('keeps checklist items that start with a stage word, skips fenced code at any indent and keeps identifiers', () => {
    const plan = ['## Build', '- [ ] Build the parser', '- [x] Test fixtures ready', '- item', '    ```', '    - [ ] inside code', '    ```',
      '```js``` is inline code, not a fence', '- [ ] after inline code', '## Test the design', '- [ ] keep my_var, __init__ and 2*3\r', '## Design ##\r\r',
      '1) [ ] numbered task'].join('\n');
    const { byStage, unplaced, truncated } = parsePlanTasks(plan, ['design', 'build', 'test']);
    assert.deepEqual((byStage.get('build') ?? []).map((item) => item.text), ['Build the parser', 'Test fixtures ready', 'after inline code']);
    assert.deepEqual((byStage.get('test') ?? []).map((item) => item.text), ['keep my_var, __init__ and 2*3']);
    assert.deepEqual((byStage.get('design') ?? []).map((item) => [item.text, item.line]), [['numbered task', 14]]);
    assert.deepEqual([unplaced.length, truncated], [0, false]);
  });

  it('bounds the work: at most 400 tasks, long lines skipped, no backtracking blow-up', () => {
    const many = ['## Build', ...Array.from({ length: 401 }, (_, i) => `- [ ] task ${i}`)].join('\n');
    const capped = parsePlanTasks(many, ['build']);
    assert.deepEqual([capped.byStage.get('build')?.length, capped.truncated], [400, true]);
    const hostile = [`# a${' '.repeat(1990)}b`, `- ${'['.repeat(1990)}`, `# x${' '.repeat(50000)}y`, '## build', '- [ ] real'].join('\n');
    const started = Date.now();
    assert.deepEqual((parsePlanTasks(hostile, ['build']).byStage.get('build') ?? []).map((item) => item.text), ['real']);
    assert.ok(Date.now() - started < 1000);
  });

  it('keeps the stages when the plan is missing, unbound or outside the workspace', () => {
    const root = tempRoot();
    assert.deepEqual(readWorkflow(root, task()).stages.map((stage) => stage.tasks.length), [0, 0, 0, 0]);
    assert.equal(readWorkflow(root, task()).planError, undefined);
    assert.match(String(readWorkflow(root, task('docs/missing.md')).planError), /cannot be read/);
    const outside = tempRoot();
    fs.writeFileSync(path.join(outside, 'plan.md'), '## build\n- [ ] x\n', 'utf8');
    const escaped = readWorkflow(root, task(path.relative(root, path.join(outside, 'plan.md'))));
    assert.match(String(escaped.planError), /outside the workspace/);
    assert.equal(escaped.stages.length, 4);
    fs.mkdirSync(path.join(root, 'docs'));
    fs.writeFileSync(path.join(root, 'docs', 'plan.md'), PLAN, 'utf8');
    const workflow = readWorkflow(root, task('docs/plan.md'));
    assert.deepEqual(workflow.stages.map((stage) => [stage.name, stage.tasks.length]), [['design', 3], ['build', 1], ['sprint-build', 2], ['test', 1]]);
    assert.equal(workflow.unplaced.length, 2);
    assert.equal(readWorkflow(root, task('docs/plan.md')), workflow);
    fs.writeFileSync(path.join(root, 'docs', 'plan.md'), `${PLAN}\n- [ ] One more test task`, 'utf8');
    fs.utimesSync(path.join(root, 'docs', 'plan.md'), new Date(), new Date(Date.now() + 5000));
    assert.equal(readWorkflow(root, task('docs/plan.md')).stages[3].tasks.length, 2);
  });

  it('opens the bound plan at a task line and nothing else', async () => {
    const root = tempRoot();
    fs.mkdirSync(path.join(root, 'docs'));
    fs.writeFileSync(path.join(root, 'docs', 'plan.md'), PLAN, 'utf8');
    const show = JSON.stringify({ ok: true, planStatus: 'current', task: { id: 't-1', title: 'T', revision: 1, plan: { path: 'docs/plan.md', revision: 1 }, stages: [] } });
    const calls: string[] = [];
    const context = { workspaceRoot: root, githubConnected: false, adoConnected: false, extensionContext: { extensionPath: root, extensionUri: vscode.Uri.file(os.tmpdir()) },
      getPendingClarification: async () => undefined, hasCliRuntime: () => true, getCliCommand: () => '/ext/frontier.ps1',
      runCli: async (command: string, args: string[]) => {
        calls.push(`${command} ${args[0]}`);
        return command === 'task' ? (args[0] === 'list' ? '{"ok":true,"tasks":[{"id":"t-1","open":true}]}' : show) : command === 'loop' ? '{"active":false}' : '[]';
      } } as any;
    let handler: (message: unknown) => void = () => undefined;
    const webview = { cspSource: 'x', asWebviewUri: (uri: vscode.Uri) => uri, postMessage: async () => true, options: {}, html: '',
      onDidReceiveMessage: (listener: (message: unknown) => void) => { handler = listener; return { dispose: () => undefined }; } };
    sandbox.stub(vscode.window, 'createWebviewPanel').returns({ webview, onDidDispose: () => ({ dispose: () => undefined }) } as any);
    new MissionControlProvider(context).openDashboard();
    const open = sandbox.stub(vscode.window, 'showTextDocument').resolves(undefined as any);
    handler({ type: 'ready' });
    for (let wait = 0; wait < 200 && !calls.includes('loop status'); wait++) {await new Promise((resolve) => setTimeout(resolve, 5));}
    await new Promise((resolve) => setTimeout(resolve, 10));
    handler({ type: 'openFile', path: 'docs/plan.md', line: 13 });
    handler({ type: 'openFile', path: 'docs/plan.md', line: -4 });
    handler({ type: 'openFile', path: 'docs/other.md', line: 1 });
    await new Promise((resolve) => setTimeout(resolve, 5));
    assert.equal(open.callCount, 2);
    assert.equal((open.firstCall.args[1] as any).selection.start.line, 12);
    assert.equal((open.secondCall.args[1] as any).selection, undefined);
  });
});
