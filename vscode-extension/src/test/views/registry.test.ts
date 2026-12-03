/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { MissionControlLauncher } from '../../views/missionControlLauncher';
import { createSidebarProviders, refreshSidebarProviders, registerSidebarProviders } from '../../views/registry';

describe('sidebar registry', () => {
  let sandbox: sinon.SinonSandbox;

  beforeEach(() => {
    sandbox = sinon.createSandbox();
  });

  afterEach(() => {
    sandbox.restore();
  });

  it('creates the Mission Control provider backed by the shared Frontier context', () => {
    const agentx = { workspaceRoot: 'c:/repo' } as any;

    const providers = createSidebarProviders(agentx);

    assert.equal(providers.missionControlProvider.constructor.name, 'MissionControlProvider');
    assert.deepEqual(Object.keys(providers), ['missionControlProvider']);
  });

  it('registers only a sidebar launcher and keeps the editor command and refresh independent', () => {
    const viewSpy = sandbox.spy(vscode.window, 'registerWebviewViewProvider' as any);
    const treeSpy = sandbox.spy(vscode.window, 'registerTreeDataProvider');
    const commandSpy = sandbox.spy(vscode.commands, 'registerCommand');
    const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
    const providers = { missionControlProvider: { refresh: sandbox.stub(), openDashboard: sandbox.stub() } } as any;

    const disposables = registerSidebarProviders(providers);
    refreshSidebarProviders(providers);

    assert.equal(viewSpy.callCount, 1);
    assert.equal(viewSpy.firstCall.args[0], 'frontier-work');
    assert.ok(viewSpy.firstCall.args[1] instanceof MissionControlLauncher);
    assert.equal(providers.missionControlProvider.openDashboard.callCount, 0);
    assert.equal(execute.callCount, 0);
    assert.equal(treeSpy.callCount, 0);
    assert.ok(commandSpy.calledWith('frontier.openMissionControl'));
    assert.equal(disposables.length, 3);
    assert.equal(disposables[2], viewSpy.firstCall.args[1]);
    assert.ok(providers.missionControlProvider.refresh.calledOnce);
    commandSpy.firstCall.args[1]();
    assert.ok(providers.missionControlProvider.openDashboard.calledOnce);
    assert.equal(execute.callCount, 0);
    disposables.forEach(disposable => disposable.dispose());
  });
});