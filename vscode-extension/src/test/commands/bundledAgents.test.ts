import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { FrontierContext } from '../../frontierContext';
import { disableBundledAgentsForSeededWorkspace } from '../../commands/bundledAgents';
import { runInitializeCliCommand } from '../../commands/initializeCli';
import { runInitializeLocalRuntimeCommand } from '../../commands/initializeCommandInternals';
import * as internals from '../../commands/initializeInternals';
import * as adapters from '../../commands/adaptersCommandInternals';
import * as dependencies from '../../utils/dependencyChecker';
import * as discovery from '../../commands/repositoryContext';
import { __setWorkspaceFolders, workspace } from '../mocks/vscode';

describe('Frontier bundled agent deduplication', () => {
  let sandbox: sinon.SinonSandbox;
  let root: string;
  let originalFolders: typeof workspace.workspaceFolders;
  let originalTrust: boolean;
  let update: sinon.SinonStub;
  let values: Record<string, unknown>;
  let context: vscode.ExtensionContext;
  let agentx: FrontierContext;

  function seedAgents(): void {
    const agents = path.join(root, '.github', 'agents');
    fs.mkdirSync(agents, { recursive: true });
    fs.writeFileSync(path.join(agents, 'frontier.agent.md'),
      '---\nname: Frontier E2E SDLC\n---\nFrontier orchestrator.\n');
    fs.writeFileSync(path.join(agents, 'engineer.agent.md'),
      '---\nname: "Frontier Engineer"\n---\nFrontier engineer.\n');
  }

  beforeEach(() => {
    sandbox = sinon.createSandbox();
    root = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-bundled-agents-'));
    originalFolders = workspace.workspaceFolders;
    originalTrust = workspace.isTrusted;
    workspace.isTrusted = true;
    __setWorkspaceFolders([{ path: root }]);
    values = { useBundledAgents: true, initializationMode: 'standard',
      seedRepoLocalAssets: true, cliAssetMode: 'copy' };
    update = sandbox.stub().callsFake(async (key: string, value: unknown) => {
      values[key] = value;
    });
    sandbox.stub(vscode.workspace, 'getConfiguration').returns({
      get: (key: string, fallback: unknown) => values[key] ?? fallback,
      update,
    } as unknown as vscode.WorkspaceConfiguration);
    sandbox.stub(vscode.window, 'showInformationMessage').resolves(undefined);
    sandbox.stub(vscode.window, 'showErrorMessage').resolves(undefined);
    sandbox.stub(vscode.window, 'withProgress').callsFake(async (_options, task) =>
      task({ report: () => undefined }, {} as never));
    context = { extensionUri: vscode.Uri.file('/test/extension') } as vscode.ExtensionContext;
    agentx = {
      invalidateCache: sandbox.stub(), githubConnected: false, adoConnected: false,
      workspaceState: { assertAvailable: (value: string) => value, inspect: () => undefined },
    } as unknown as FrontierContext;
  });

  afterEach(() => {
    sandbox.restore();
    workspace.workspaceFolders = originalFolders;
    workspace.isTrusted = originalTrust;
    fs.rmSync(root, { recursive: true, force: true });
  });

  function assertWorkspaceOnlyUpdate(): void {
    sinon.assert.calledOnceWithExactly(update,
      'useBundledAgents', false, vscode.ConfigurationTarget.Workspace);
    const configuration = vscode.workspace.getConfiguration as sinon.SinonStub;
    assert.ok(configuration.calledWith('frontier', sinon.match.has('fsPath', root)));
    assert.ok(update.args.every(args => args[2] !== vscode.ConfigurationTarget.Global));
  }

  it('heals an already-seeded workspace once without changing global settings', async () => {
    seedAgents();
    await disableBundledAgentsForSeededWorkspace(root);
    await disableBundledAgentsForSeededWorkspace(root);
    assertWorkspaceOnlyUpdate();
  });

  it('awaits the workspace configuration write', async () => {
    seedAgents();
    let finishWrite: (() => void) | undefined;
    update.callsFake(() => new Promise<void>(resolve => { finishWrite = resolve; }));
    let finished = false;
    const healing = disableBundledAgentsForSeededWorkspace(root).then(() => { finished = true; });
    await Promise.resolve();
    assert.equal(finished, false);
    assert.ok(finishWrite);
    finishWrite();
    await healing;
    assert.equal(finished, true);
  });

  it('does not rewrite an already-disabled setting', async () => {
    seedAgents();
    values.useBundledAgents = false;
    await disableBundledAgentsForSeededWorkspace(root);
    sinon.assert.notCalled(update);
  });

  it('does not change settings in untrusted, missing or non-workspace folders', async () => {
    seedAgents();
    workspace.isTrusted = false;
    await disableBundledAgentsForSeededWorkspace(root);
    workspace.isTrusted = true;
    await disableBundledAgentsForSeededWorkspace(undefined);
    workspace.workspaceFolders = undefined;
    await disableBundledAgentsForSeededWorkspace(root);
    sinon.assert.notCalled(update);
  });

  it('ignores absent, empty, unrelated and misleading agent files', async () => {
    await disableBundledAgentsForSeededWorkspace(root);
    const agents = path.join(root, '.github', 'agents');
    fs.mkdirSync(agents, { recursive: true });
    await disableBundledAgentsForSeededWorkspace(root);
    fs.writeFileSync(path.join(agents, 'custom.agent.md'), '---\nname: Custom\n---\n');
    await disableBundledAgentsForSeededWorkspace(root);
    seedAgents();
    fs.writeFileSync(path.join(agents, 'engineer.agent.md'), '---\nname: Custom Engineer\n---\n');
    await disableBundledAgentsForSeededWorkspace(root);
    fs.writeFileSync(path.join(agents, 'engineer.agent.md'), 'name: Frontier Engineer\n');
    await disableBundledAgentsForSeededWorkspace(root);
    sinon.assert.notCalled(update);
  });

  it('catches and reports a rejected settings write', async () => {
    seedAgents();
    const error = new Error('Settings are read-only');
    update.rejects(error);
    const log = sandbox.stub(console, 'error');
    await disableBundledAgentsForSeededWorkspace(root);
    sinon.assert.calledOnceWithExactly(log, 'Frontier bundled agent configuration failed:', error);
  });

  for (const mode of ['copy', 'symlink'] as const) {
    it(`disables bundled agents after successful Initialize CLI (${mode})`, async () => {
      fs.mkdirSync(path.join(root, '.frontier'));
      fs.writeFileSync(path.join(root, '.frontier', 'config.json'), '{}');
      sandbox.stub(internals, 'promptWorkspaceRoot').resolves(root);
      sandbox.stub(vscode.window, 'showQuickPick').resolves({ value: mode } as never);
      sandbox.stub(internals, 'copyCopilotCliAssets').callsFake(seedAgents);
      sandbox.stub(internals, 'createCopilotCliSymlinks').callsFake(() => {
        seedAgents();
        return { linked: ['.github/agents'], refreshed: [], skipped: [] };
      });
      sandbox.stub(internals, 'appendCliSymlinksToGitignore');
      await runInitializeCliCommand(context, agentx);
      assertWorkspaceOnlyUpdate();
    });

    it(`does not disable bundled agents when Initialize CLI fails (${mode})`, async () => {
      fs.mkdirSync(path.join(root, '.frontier'));
      fs.writeFileSync(path.join(root, '.frontier', 'config.json'), '{}');
      sandbox.stub(internals, 'promptWorkspaceRoot').resolves(root);
      sandbox.stub(vscode.window, 'showQuickPick').resolves({ value: mode } as never);
      sandbox.stub(internals, 'copyCopilotCliAssets').callsFake(seedAgents);
      sandbox.stub(internals, 'createCopilotCliSymlinks').callsFake(() => {
        seedAgents();
        return { linked: ['.github/agents'], refreshed: [], skipped: [] };
      });
      sandbox.stub(internals, 'appendCliSymlinksToGitignore');
      sandbox.stub(internals, 'writeCliAssetState').throws(new Error('Initialization failed'));
      await runInitializeCliCommand(context, agentx);
      sinon.assert.notCalled(update);
      sinon.assert.calledOnce(vscode.window.showErrorMessage as sinon.SinonStub);
    });
  }

  for (const outcome of ['seeded', 'unseeded', 'failed', 'untrusted'] as const) {
    it(`only disables bundled agents after successful seeded workspace initialization: ${outcome}`,
      async () => {
        values.seedRepoLocalAssets = outcome !== 'unseeded';
        workspace.isTrusted = outcome !== 'untrusted';
        sandbox.stub(internals, 'promptWorkspaceFolder').resolves({
          uri: vscode.Uri.file(root), name: 'fixture', index: 0,
        });
        sandbox.stub(internals, 'copyBundledRuntimeAssets');
        sandbox.stub(internals, 'copyCopilotCliAssets').callsFake(seedAgents);
        const wrappers = sandbox.stub(internals, 'writeWorkspaceRuntimeWrappers');
        if (outcome === 'failed') { wrappers.throws(new Error('Initialization failed')); }
        sandbox.stub(internals, 'mergeGitignore');
        sandbox.stub(adapters, 'syncDetectedGitHubAdapter').resolves();
        sandbox.stub(adapters, 'syncDetectedAdoAdapter').resolves();
        sandbox.stub(discovery, 'startRepositoryDiscovery');
        sandbox.stub(dependencies, 'checkAllDependencies').resolves({ results: [] } as never);
        sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
        await runInitializeLocalRuntimeCommand(context, agentx);
        if (outcome === 'seeded') { assertWorkspaceOnlyUpdate(); }
        else { sinon.assert.notCalled(update); }
      });
  }

  it('wires healing into activation and keeps package agent contributions conditional', () => {
    const extension = path.resolve(__dirname, '../../../src/extension.ts');
    const source = fs.readFileSync(extension, 'utf8');
    assert.match(source, /const updateUiState = async[\s\S]*?await disableBundledAgentsForSeededWorkspace\(root\)/);
    assert.match(source, /void updateUiState\(\);\s*checkCliLinks\(\);\s*offerInitialize\(\);/);
    const pkg = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../../package.json'), 'utf8'));
    for (const agent of pkg.contributes.chatAgents) {
      assert.equal(agent.when, 'config.frontier.useBundledAgents');
    }
  });
});