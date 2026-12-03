/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import childProcess from 'child_process';
import { registerFrontierStateDirectory } from '../../utils/frontierPaths';
import { installCodeGraph, installPlugin, setPlugin } from '../../views/missionControlActions';
import * as graph from '../../views/missionControlGraph';
import { graphFolder, readGraph } from '../../views/missionControlGraph';
import { MissionControlProvider } from '../../views/missionControlProvider';
import { parseTranscript } from '../../views/missionControlTelemetry';

const tempRoot = () => fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-mc-actions-'));
const event = (type: string, data: object, timestamp: string) => JSON.stringify({ type, data, timestamp });
const settle = async (until: () => boolean) => {
  for (let wait = 0; wait < 200 && !until(); wait++) {await new Promise((resolve) => setTimeout(resolve, 5));}
  await new Promise((resolve) => setTimeout(resolve, 5));
};

function fakeContext(root: string, outputs: (command: string, args: string[]) => string, environment: () => NodeJS.ProcessEnv = () => ({ FRONTIER_WORKSPACE_ROOT: root })) {
  const calls: string[] = [];
  const context = {
    workspaceRoot: root, githubConnected: false, adoConnected: false,
    extensionContext: { extensionPath: root, extensionUri: vscode.Uri.file(os.tmpdir()), storageUri: undefined },
    workspaceState: { environment, inspect: () => undefined },
    getPendingClarification: async () => undefined, hasCliRuntime: () => true, getCliCommand: () => "C:/it's/frontier.ps1",
    runCli: async (command: string, args: string[]) => { calls.push([command, ...args].join(' ')); return outputs(command, args); },
  } as any;
  return { context, calls };
}

function fakeWebview() {
  const box: { handler: (message: unknown) => void } = { handler: () => undefined };
  const posted: any[] = [];
  const webview = { cspSource: 'x', asWebviewUri: (uri: vscode.Uri) => uri, postMessage: async (message: unknown) => { posted.push(message); return true; }, options: {}, html: '',
    onDidReceiveMessage: (listener: (message: unknown) => void) => { box.handler = listener; return { dispose: () => undefined }; } };
  return { webview, posted, send: (message: unknown) => box.handler(message) };
}

const cliOutputs = (command: string, args: string[]) => (command === 'task' ? '{"ok":true,"tasks":[]}' : command === 'loop' ? '{"active":false}'
  : command === 'plugin' && args[0] === 'list' ? JSON.stringify([{ id: 'contoso.oracle', name: 'oracle', version: '1.0.0', enabled: true }]) : '[]');

describe('Mission Control actions', () => {
  let sandbox: sinon.SinonSandbox;
  beforeEach(() => { sandbox = sinon.createSandbox(); });
  afterEach(() => { sandbox.restore(); });

  function stubGraphProgress(token: vscode.CancellationToken = { isCancellationRequested: false, onCancellationRequested: () => ({ dispose: () => undefined }) }): void {
    sandbox.stub(vscode.window, 'withProgress').callsFake(async (_options, task: any) => task(undefined, token));
  }

  it('requires graph installation consent and never runs a process when declined', async () => {
    sandbox.stub(graph, 'findGraphify').returns(undefined);
    sandbox.stub(graph, 'findGraphTool').returns('/tools/uv');
    sandbox.stub(vscode.window, 'showWarningMessage').resolves(undefined as any);
    const execute = sandbox.stub(childProcess, 'execFile');
    assert.equal(await installCodeGraph(tempRoot()), false);
    assert.equal(execute.callCount, 0);
  });

  it('installs the pinned tool and rechecks discovery without a terminal or restart', async () => {
    sandbox.stub(graph, 'findGraphify').onFirstCall().returns(undefined).onSecondCall().returns('/tools/graphify');
    sandbox.stub(graph, 'findGraphTool').returns('/tools/uv');
    sandbox.stub(vscode.window, 'showWarningMessage').resolves('Install' as any);
    stubGraphProgress();
    const execute = sandbox.stub(childProcess, 'execFile').callsFake((...args: any[]) => {
      args[3](null, '', ''); return {} as any;
    });
    const terminal = sandbox.spy(vscode.window, 'createTerminal');
    assert.equal(await installCodeGraph(tempRoot()), true);
    assert.equal(execute.firstCall.args[0], '/tools/uv');
    assert.deepEqual(execute.firstCall.args[1], ['tool', 'install', 'graphifyy[mcp]==0.9.71']);
    assert.equal(terminal.callCount, 0);
  });

  it('surfaces installer failures and missing prerequisites instead of claiming success', async () => {
    sandbox.stub(graph, 'findGraphify').returns(undefined);
    const tool = sandbox.stub(graph, 'findGraphTool').returns(undefined);
    await assert.rejects(installCodeGraph(tempRoot()), /Install Python or uv/);
    tool.returns('/tools/uv');
    sandbox.stub(vscode.window, 'showWarningMessage').resolves('Install' as any);
    stubGraphProgress();
    sandbox.stub(childProcess, 'execFile').callsFake((...args: any[]) => {
      args[3](new Error('failed'), '', 'Download unavailable'); return {} as any;
    });
    await assert.rejects(installCodeGraph(tempRoot()), /Download unavailable/);
  });

  it('bootstraps uv through Python when uv is absent from the startup PATH', async () => {
    sandbox.stub(graph, 'findGraphify').onFirstCall().returns(undefined).onSecondCall().returns('/tools/graphify');
    sandbox.stub(graph, 'findGraphTool').callsFake(tool => tool === 'python' ? '/tools/python' : undefined);
    sandbox.stub(vscode.window, 'showWarningMessage').resolves('Install' as any);
    stubGraphProgress();
    const execute = sandbox.stub(childProcess, 'execFile').callsFake((...args: any[]) => {
      args[3](null, '', ''); return {} as any;
    });
    assert.equal(await installCodeGraph(tempRoot()), true);
    assert.deepEqual(execute.firstCall.args.slice(0, 2), ['/tools/python', ['-m', 'pip', 'install', '--user', 'uv']]);
    assert.deepEqual(execute.secondCall.args.slice(0, 2), ['/tools/python', ['-m', 'uv', 'tool', 'install', 'graphifyy[mcp]==0.9.71']]);
  });

  it('does not launch a process when progress was already cancelled', async () => {
    sandbox.stub(graph, 'findGraphify').returns(undefined);
    sandbox.stub(graph, 'findGraphTool').returns('/tools/uv');
    sandbox.stub(vscode.window, 'showWarningMessage').resolves('Install' as any);
    stubGraphProgress({ isCancellationRequested: true, onCancellationRequested: () => ({ dispose: () => undefined }) });
    const execute = sandbox.stub(childProcess, 'execFile');
    assert.equal(await installCodeGraph(tempRoot()), false);
    assert.equal(execute.callCount, 0);
  });

  it('aborts cancellation between bootstrap phases and clears the installation guard', async () => {
    sandbox.stub(graph, 'findGraphify').onFirstCall().returns(undefined).onSecondCall().returns(undefined).onThirdCall().returns('/tools/graphify');
    sandbox.stub(graph, 'findGraphTool').callsFake(tool => tool === 'python' ? '/tools/python' : undefined);
    sandbox.stub(vscode.window, 'showWarningMessage').resolves('Install' as any);
    let cancelled = false;
    let cancel: () => void = () => undefined;
    stubGraphProgress({ get isCancellationRequested() { return cancelled; }, onCancellationRequested: listener => {
      cancel = () => listener(undefined); return { dispose: () => undefined };
    } });
    const execute = sandbox.stub(childProcess, 'execFile').callsFake((...args: any[]) => {
      args[3](null, '', ''); return {} as any;
    });
    execute.onFirstCall().callsFake((...args: any[]) => {
      args[3](null, '', ''); cancelled = true; cancel();
      assert.equal(args[2].signal.aborted, true); return {} as any;
    });
    assert.equal(await installCodeGraph(tempRoot()), false);
    assert.equal(execute.callCount, 1);
    cancelled = false;
    assert.equal(await installCodeGraph(tempRoot()), true);
    assert.equal(execute.callCount, 3);
  });

  it('blocks graph installation in an untrusted workspace', async () => {
    sandbox.stub(vscode.workspace, 'isTrusted').value(false);
    const execute = sandbox.stub(childProcess, 'execFile');
    await assert.rejects(installCodeGraph(tempRoot()), /Trust this workspace/);
    assert.equal(execute.callCount, 0);
  });

  it('aborts an in-flight child without reporting installation success', async () => {
    sandbox.stub(graph, 'findGraphify').returns(undefined);
    sandbox.stub(graph, 'findGraphTool').returns('/tools/uv');
    sandbox.stub(vscode.window, 'showWarningMessage').resolves('Install' as any);
    let cancelled = false;
    let cancel: () => void = () => undefined;
    stubGraphProgress({ get isCancellationRequested() { return cancelled; }, onCancellationRequested: listener => {
      cancel = () => listener(undefined); return { dispose: () => undefined };
    } });
    sandbox.stub(childProcess, 'execFile').callsFake((...args: any[]) => {
      cancelled = true; cancel();
      assert.equal(args[2].signal.aborted, true);
      args[3](new Error('Aborted'), '', ''); return {} as any;
    });
    const success = sandbox.spy(vscode.window, 'showInformationMessage');
    assert.equal(await installCodeGraph(tempRoot()), false);
    assert.equal(success.callCount, 0);
  });

  it('installs a plugin only after the modal, passing the inspected hash', async () => {
    const sha256 = 'b'.repeat(64);
    const { context, calls } = fakeContext('/w', (_command, args) => (args[0] === 'inspect' ? JSON.stringify({ id: 'c.p', version: '1.0.0', sha256, tools: [] }) : '{"installed":true}'));
    const warn = sandbox.stub(vscode.window, 'showWarningMessage').resolves(undefined as any);
    assert.equal(await installPlugin(context, '/w', '/src/p'), false);
    assert.deepEqual(calls, ['plugin inspect /src/p -Json']);
    warn.resolves('Install' as any);
    assert.equal(await installPlugin(context, '/w', '/src/p'), true);
    assert.equal(calls[2], `plugin install /src/p -ConfirmHash ${sha256} -Json`);
  });

  it('acts only on installed plugins and known actions once the packs page has loaded them', async () => {
    const { context, calls } = fakeContext(tempRoot(), cliOutputs);
    const panel = fakeWebview();
    sandbox.stub(vscode.window, 'createWebviewPanel').returns({ webview: panel.webview, reveal: () => undefined, onDidDispose: () => ({ dispose: () => undefined }) } as any);
    sandbox.stub(vscode.window, 'showWarningMessage').callsFake(async (...args: unknown[]) => args[2] as any);
    new MissionControlProvider(context).openDashboard('library');
    panel.send({ type: 'ready', page: 'library' });
    await settle(() => panel.posted.some((message) => message.type === 'model' && message.model.packs));
    panel.send({ type: 'pluginAction', name: 'other', action: 'uninstall' });
    panel.send({ type: 'pluginAction', name: 'oracle', action: 'delete' });
    panel.send({ type: 'pluginAction', name: 'oracle', action: 'uninstall' });
    await settle(() => calls.some((call) => call.startsWith('plugin uninstall')));
    assert.deepEqual(calls.filter((call) => /^plugin (?!list)/.test(call)), ['plugin uninstall oracle -Json']);
  });

  it('prepares commands in a terminal with the Frontier state environment, quoted, without Enter', async () => {
    const root = tempRoot();
    let environment: NodeJS.ProcessEnv = { FRONTIER_WORKSPACE_ROOT: root, FRONTIER_STATE_ROOT: '/private/a' };
    const { context, calls } = fakeContext(root, (command, args) => {
      if (command !== 'task') {return cliOutputs(command, args);}
      return args[0] === 'list'
        ? JSON.stringify({ ok: true, tasks: [{ id: 'terminal-task', open: true }] })
        : JSON.stringify({ ok: true, planStatus: 'changed', task: {
          id: 'terminal-task', title: 'Terminal task', revision: 2, stages: [],
        } });
    }, () => environment);
    const sent: [string, boolean | undefined][] = [];
    const disposed = sinon.spy();
    const create = sandbox.stub(vscode.window, 'createTerminal').callsFake(() => ({ show: () => undefined, sendText: (text: string, enter?: boolean) => { sent.push([text, enter]); },
      exitStatus: undefined, dispose: disposed }) as any);
    const view = fakeWebview();
    sandbox.stub(vscode.window, 'createWebviewPanel').returns({ webview: view.webview, onDidDispose: () => ({ dispose: () => undefined }) } as any);
    new MissionControlProvider(context).openDashboard();
    view.send({ type: 'ready' });
    await settle(() => calls.includes('loop status --json'));
    view.send({ type: 'prepare' });
    view.send({ type: 'prepare' });
    assert.equal(create.callCount, 1);
    assert.equal((create.firstCall.args[0] as any).env.FRONTIER_STATE_ROOT, '/private/a');
    environment = { FRONTIER_WORKSPACE_ROOT: root, FRONTIER_STATE_ROOT: '/private/b' };
    view.send({ type: 'prepare' });
    assert.equal(create.callCount, 2);
    assert.equal(disposed.callCount, 0);
    assert.match(sent[sent.length - 1][0], /^& 'C:\/it''s\/frontier\.ps1' task /);
    assert.equal(sent[sent.length - 1][1], false);
  });

  it('never touches network or relative paths when sizing file reads', async () => {
    const root = tempRoot();
    const file = path.join(root, 'chat.jsonl');
    fs.writeFileSync(file, [event('user.message', { content: 'x' }, '2026-11-28T10:00:00Z'),
      event('tool.execution_start', { toolName: 'read_file', arguments: { filePath: '\\\\server\\share\\x.ts', startLine: 1, endLine: 10 } }, '2026-11-28T10:00:01Z'),
      event('tool.execution_start', { toolName: 'read_file', arguments: { filePath: 'relative/x.ts', startLine: 1, endLine: 2 } }, '2026-11-28T10:00:02Z')].join('\n'), 'utf8');
    const stat = sandbox.spy(fs, 'statSync');
    const { requests } = await parseTranscript(file);
    assert.equal(requests[0].groups.find((group) => group.group === 'reads')?.tokens, (10 + 2) * 80 / 4);
    assert.equal(stat.getCalls().filter((call) => /server|relative/.test(String(call.args[0]))).length, 0);
  });

  it('asks before disabling or uninstalling and runs nothing when declined', async () => {
    const { context, calls } = fakeContext('/w', () => '{}');
    sandbox.stub(vscode.window, 'showWarningMessage').resolves(undefined as any);
    assert.equal(await setPlugin(context, '/w', 'oracle', 'uninstall'), false);
    assert.equal(await setPlugin(context, '/w', 'oracle', 'disable'), false);
    assert.equal(await setPlugin(context, '/w', 'oracle', 'delete'), false);
    assert.deepEqual(calls, []);
    assert.equal(await setPlugin(context, '/w', 'oracle', 'enable'), true);
    assert.deepEqual(calls, ['plugin enable oracle -Json']);
  });

  it('keeps the graph in the private state folder and reports an unavailable one', () => {
    const root = tempRoot();
    const privateRoot = tempRoot();
    registerFrontierStateDirectory(root, privateRoot);
    try {
      assert.equal(graphFolder(root), path.join(privateRoot, 'state', 'graph'));
      registerFrontierStateDirectory(root, new Error('state root is locked'));
      assert.match(String(readGraph(root, true).error), /state folder unavailable: state root is locked/);
    } finally {
      registerFrontierStateDirectory(root);
    }
  });
});
