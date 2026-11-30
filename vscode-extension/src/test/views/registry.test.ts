/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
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

  it('registers Mission Control as the only sidebar view, adds its dashboard command and refreshes it', () => {
    const viewSpy = sandbox.spy(vscode.window, 'registerWebviewViewProvider' as any);
    const treeSpy = sandbox.spy(vscode.window, 'registerTreeDataProvider');
    const commandSpy = sandbox.spy(vscode.commands, 'registerCommand');
    const providers = { missionControlProvider: { refresh: sandbox.stub(), openDashboard: sandbox.stub() } } as any;

    const disposables = registerSidebarProviders(providers);
    refreshSidebarProviders(providers);

    assert.equal(viewSpy.callCount, 1);
    assert.ok(viewSpy.calledWith('frontier-work', providers.missionControlProvider));
    assert.equal(treeSpy.callCount, 0);
    assert.ok(commandSpy.calledWith('frontier.openMissionControl'));
    assert.equal(disposables.length, 2);
    assert.ok(providers.missionControlProvider.refresh.calledOnce);
  });
});