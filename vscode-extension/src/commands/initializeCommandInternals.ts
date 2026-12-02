import * as fs from 'fs';
import * as path from 'path';
import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';
import { disableBundledAgentsForSeededWorkspace } from './bundledAgents';
import {
  copyBundledRuntimeAssets,
  copyCopilotCliAssets,
  mergeGitignore,
  promptWorkspaceFolder,
  readJsonWithComments,
  RUNTIME_DIRS,
  writeWorkspaceRuntimeWrappers,
} from './initializeInternals';
import { syncDetectedAdoAdapter, syncDetectedGitHubAdapter } from './adaptersCommandInternals';
import { checkAllDependencies } from '../utils/dependencyChecker';
import { startRepositoryDiscovery } from './repositoryContext';
import {
  hasRepositoryState,
  resolveRepositoryStatePath,
} from '../utils/frontierPaths';

interface ExistingVersionStamp {
  readonly installedAt?: string;
}

interface ExistingConfig {
  readonly created?: string;
  readonly nextIssueNumber?: number;
  readonly [key: string]: unknown;
}

export async function runInitializeLocalRuntimeCommand(
  context: vscode.ExtensionContext,
  agentx: FrontierContext,
): Promise<void> {
 if (!vscode.workspace.isTrusted) {
  void vscode.window.showErrorMessage('Trust this workspace before initializing Frontier.');
  return;
 }
 const folder = await promptWorkspaceFolder('Frontier - Initialize Workspace');
 if (!folder) {
  return;
 }
 const root = agentx.workspaceState.assertAvailable(folder.uri.fsPath);
 const privateMode = agentx.workspaceState.inspect(root, true)?.mode === 'private';
 if (privateMode) {
  const choice = await vscode.window.showWarningMessage(
   'Create repository-managed Frontier state and terminal launchers? Private history will be preserved, but approvals and credentials will not be exported. Repository configuration starts with local defaults.',
   { modal: true }, 'Create repository setup');
  if (choice !== 'Create repository setup') { return; }
  if (await agentx.getPendingClarification(root) || await agentx.getPendingSetup(root)) {
   void vscode.window.showErrorMessage('Resolve pending Frontier chat input before switching storage mode.');
   return;
  }
  try { await agentx.runCli('workspace-state', ['check-transition'], root); }
  catch (error) {
   void vscode.window.showErrorMessage(`Frontier storage transition blocked: ${error instanceof Error ? error.message : String(error)}`);
   return;
  }
 }

 const initialized = hasRepositoryState(root);
 let isUpgrade = false;
 if (initialized) {
  const overwrite = await vscode.window.showWarningMessage(
   'Frontier local runtime is already initialized in this workspace. Reinstall?',
   'Reinstall',
   'Cancel',
  );
  if (overwrite !== 'Reinstall') {
   return;
  }
  isUpgrade = true;
 }

 await vscode.window.withProgress(
  {
   location: vscode.ProgressLocation.Notification,
    title: 'Frontier: Initializing local runtime...',
   cancellable: false,
  },
  async (progress) => {
   try {
    agentx.workspaceState.assertAvailable(root);
    const priorConfigPath = resolveRepositoryStatePath(root, 'config.json');
    if (fs.existsSync(priorConfigPath)) {
      const priorConfig = readJsonWithComments<ExistingConfig>(priorConfigPath);
      if (!priorConfig || typeof priorConfig !== 'object' || Array.isArray(priorConfig)) {
        throw new Error('Existing repository configuration is invalid. Repair it before reinstalling; no defaults were written.');
      }
    }
    const settings = vscode.workspace.getConfiguration('frontier', folder.uri);
    const mode = settings.get<string>('initializationMode', 'standard');
    const seedRepoLocalAssets = settings.get<boolean>('seedRepoLocalAssets', false);
    if (mode !== 'standard' && mode !== 'minimal') {
      throw new Error('frontier.initializationMode must be "standard" or "minimal".');
    }
    if (mode === 'minimal' && seedRepoLocalAssets) {
      throw new Error(
        'Minimal initialization requires frontier.seedRepoLocalAssets to be false. '
        + 'Disable seeding or select standard initialization.',
      );
    }

    progress.report({ message: 'Creating workspace state...', increment: 40 });
    const directories = mode === 'minimal' ? ['.frontier/state'] : RUNTIME_DIRS;
    for (const dir of directories) {
     fs.mkdirSync(path.join(root, dir), { recursive: true });
    }
    if (mode === 'standard') {
      copyBundledRuntimeAssets(context.extensionUri.fsPath, root);
    }
    if (seedRepoLocalAssets) {
      copyCopilotCliAssets(context.extensionUri.fsPath, root, false);
    }
    if (fs.existsSync(path.join(root, '.frontier', 'cursor-assets.json'))) {
      writeWorkspaceRuntimeWrappers(context.extensionUri.fsPath, root, true);
    } else {
      writeWorkspaceRuntimeWrappers(context.extensionUri.fsPath, root);
    }

    const versionFile = resolveRepositoryStatePath(root, 'version.json');
    const previousVersion = isUpgrade ? readJsonWithComments<ExistingVersionStamp>(versionFile) : undefined;
    const currentExtVersion = context.extension?.packageJSON?.version ?? '8.0.0';
    fs.writeFileSync(versionFile, JSON.stringify({
     version: currentExtVersion,
     installedAt: previousVersion?.installedAt || new Date().toISOString(),
     updatedAt: new Date().toISOString(),
    }, null, 2));

    const statusFile = resolveRepositoryStatePath(root, 'state', 'agent-status.json');
    const agentStatus: Record<string, unknown> = {};
    for (const agent of [
     'product-manager',
     'ux-designer',
     'architect',
     'engineer',
     'reviewer',
     'devops-engineer',
     'auto-fix-reviewer',
     'data-scientist',
     'tester',
     'fabric-engineer',
     'power-platform-builder',
     'consulting-research',
     'powerbi-analyst',
    ]) {
     agentStatus[agent] = { status: 'idle', issue: null, lastActivity: null };
    }
    try {
     // Create only when absent; 'wx' makes the existence check and the write one operation.
     fs.writeFileSync(statusFile, JSON.stringify(agentStatus, null, 2), { flag: 'wx' });
    } catch (error) {
     if ((error as NodeJS.ErrnoException).code !== 'EEXIST') { throw error; }
    }

    const configFile = resolveRepositoryStatePath(root, 'config.json');
    const existingConfig = readJsonWithComments<ExistingConfig>(configFile);
    const provider = existingConfig?.provider ?? existingConfig?.integration ?? existingConfig?.mode ?? 'local';
    fs.writeFileSync(configFile, JSON.stringify({
     provider,
     integration: provider,
     mode: provider,
     enforceIssues: false,
     nextIssueNumber: 1,
     created: new Date().toISOString(),
     ...existingConfig,
     updatedAt: new Date().toISOString(),
    }, null, 2));

    progress.report({ message: 'Finalizing runtime...', increment: 30 });
    mergeGitignore(root);

    if (privateMode) {
      await agentx.runCli('workspace-state', ['use-repository'], root);
      agentx.workspaceState.inspect(root);
    }
    if (!existingConfig) {
      await syncDetectedGitHubAdapter(agentx, { root });
      await syncDetectedAdoAdapter(agentx, { root });
    }

    progress.report({ message: 'Finalizing...', increment: 10 });
    agentx.invalidateCache();
    if (seedRepoLocalAssets) {
      await disableBundledAgentsForSeededWorkspace(root);
    }

    vscode.commands.executeCommand('setContext', 'frontier.initialized', true);
    vscode.commands.executeCommand('setContext', 'frontier.githubConnected', agentx.githubConnected);
    vscode.commands.executeCommand('setContext', 'frontier.adoConnected', agentx.adoConnected);

    vscode.window.showInformationMessage('Frontier: Workspace initialized. Private history, if any, was preserved.');

    // Discover the repository once in the background so Frontier sessions start from the graph.
    startRepositoryDiscovery(agentx, root);

    // Non-blocking advisory: notify if recommended tools are missing (never blocks init).
    checkAllDependencies(agentx).then((report) => {
      const missing = report.results
        .filter((r) => (r.severity === 'required' || r.severity === 'recommended') && !r.found)
        .map((r) => r.name);
      if (missing.length > 0) {
        void vscode.window.showWarningMessage(
          `Frontier: Optional tools not detected: ${missing.join(', ')}. Run "Frontier: Check Environment" to install.`,
          'Check Environment',
        ).then((action) => {
          if (action === 'Check Environment') {
            void vscode.commands.executeCommand('frontier.checkEnvironment');
          }
        });
      }
    }).catch(() => { /* non-blocking - ignore errors */ });

    vscode.commands.executeCommand('frontier.refresh');
   } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    vscode.window.showErrorMessage(`Frontier local runtime initialization failed: ${message}`);
   }
  },
 );
}