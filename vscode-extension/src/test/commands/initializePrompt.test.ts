/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as path from 'path';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { workspace } from '../mocks/vscode';
import {
  INITIALIZE_ACTION, maybePromptToInitialize, NEVER_ACTION, resetInitializePromptForTests,
} from '../../commands/initializePrompt';
import { MISSION_CONTROL_COMMANDS } from '../../views/missionControlProvider';

function createAgentx(root: string | undefined, initialized: boolean, dismissed = false) {
  const store = new Map<string, unknown>(dismissed ? [['frontier.initializePrompt.dismissed', true]] : []);
  return {
    workspaceRoot: root,
    hasCliRuntime: () => initialized,
    extensionContext: { workspaceState: { get: (key: string, fallback: unknown) => store.get(key) ?? fallback, update: async (key: string, value: unknown) => { store.set(key, value); } } },
    store,
  } as any;
}

describe('Initialize Workspace entry point', () => {
  let sandbox: sinon.SinonSandbox;
  beforeEach(() => { sandbox = sinon.createSandbox(); resetInitializePromptForTests(); });
  afterEach(() => { sandbox.restore(); workspace.isTrusted = true; });

  it('names the workspace initialization command "Initialize Workspace"', () => {
    const pkg = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../../package.json'), 'utf-8'));
    const command = pkg.contributes.commands.find((entry: any) => entry.command === 'frontier.initializeLocalRuntime');
    assert.equal(command.title, 'Initialize Workspace');
    assert.ok(!JSON.stringify(pkg.contributes).includes('Initialize Repository Support'));
  });

  it('offers Initialize Workspace once in an uninitialized trusted folder and runs it on accept', async () => {
    const prompt = sandbox.stub(vscode.window, 'showInformationMessage').resolves(INITIALIZE_ACTION as any);
    const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
    const agentx = createAgentx('/work/new-app', false);
    await maybePromptToInitialize(agentx);
    await maybePromptToInitialize(agentx);
    assert.equal(prompt.callCount, 1);
    assert.match(String(prompt.firstCall.args[0]), /not initialized in new-app/);
    assert.ok(execute.calledOnceWithExactly('frontier.initializeLocalRuntime'));
  });

  it('stays quiet for initialized, untrusted, folderless or dismissed workspaces', async () => {
    const prompt = sandbox.stub(vscode.window, 'showInformationMessage').resolves(undefined);
    await maybePromptToInitialize(createAgentx('/work/ready', true));
    await maybePromptToInitialize(createAgentx(undefined, false));
    await maybePromptToInitialize(createAgentx('/work/dismissed', false, true));
    workspace.isTrusted = false;
    await maybePromptToInitialize(createAgentx('/work/untrusted', false));
    assert.equal(prompt.callCount, 0);
  });

  it('remembers "Don\'t ask again" for the workspace', async () => {
    sandbox.stub(vscode.window, 'showInformationMessage').resolves(NEVER_ACTION as any);
    const agentx = createAgentx('/work/never', false);
    await maybePromptToInitialize(agentx);
    assert.equal(agentx.store.get('frontier.initializePrompt.dismissed'), true);
  });

  it('lets Mission Control run both Initialize Workspace and Initialize CLI', () => {
    assert.ok(MISSION_CONTROL_COMMANDS.has('frontier.initializeLocalRuntime'));
    assert.ok(MISSION_CONTROL_COMMANDS.has('frontier.initializeCli'));
    const views = fs.readFileSync(path.resolve(__dirname, '../../../media/mission-control/views.js'), 'utf-8');
    assert.match(views, /\['Initialize workspace', 'frontier\.initializeLocalRuntime'/);
    assert.match(views, /\['Initialize CLI', 'frontier\.initializeCli'\]/);
  });
});
