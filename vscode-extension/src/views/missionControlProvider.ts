import * as path from 'path';
import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';
import { safeQuoteArg } from '../frontierContextInternals';
import { MissionControlModel, Page, PAGES } from './missionControlModel';
import { renderMissionControlHtml } from './missionControlHtml';
import { readMissionControlModel, readPageData, ReadOptions } from './missionControlSources';
import { readWorkflow } from './missionControlWorkflow';
import { GraphView, readGraph } from './missionControlGraph';
import { buildCodeGraph, installCodeGraph, installPlugin, installPluginFromFolder, setPlugin } from './missionControlActions';
import { requestPageEnd, transcriptFolder } from './missionControlTelemetry';
import { resolveFrontierStatePath } from '../utils/frontierPaths';

/** VS Code commands the webview may request; every other id is ignored. */
export const MISSION_CONTROL_COMMANDS: ReadonlySet<string> = new Set([
 'frontier.addAgent', 'frontier.addSkill', 'frontier.initializeCli', 'frontier.initializeLocalRuntime', 'frontier.runWorkflow',
 'frontier.showPendingClarification', 'workbench.trust.manage', 'workbench.action.chat.open',
]);

type Message = {
 readonly query?: unknown;
 readonly type?: unknown; readonly page?: unknown; readonly id?: unknown; readonly path?: unknown; readonly number?: unknown;
 readonly name?: unknown; readonly action?: unknown; readonly from?: unknown; readonly line?: unknown;
};

function isPage(value: unknown): value is Page {
 return typeof value === 'string' && (PAGES as readonly string[]).includes(value);
}

/** The absolute path of `file` when it resolves inside `root`; undefined for the root itself and for paths that escape it. */
function insideRoot(root: string, file: string): string | undefined {
 const absolute = path.resolve(root, file);
 const relative = path.relative(root, absolute);
 return relative && !relative.startsWith('..') && !path.isAbsolute(relative) ? absolute : undefined;
}

/** A local absolute path; relative and UNC paths (\\server\share, //server/share) are refused so a click never reaches a remote share. */
function isLocalAbsolute(file: string): boolean {
 return path.isAbsolute(file) && !/^[\\/]{2}/.test(file);
}

/**
 * Files the webview may open, keyed as the webview names them: the task plan and graph nodes inside the workspace,
 * local absolute paths read in the chat, the listed library files and the built graph file.
 */
export function collectOpenableFiles(model: MissionControlModel): Map<string, string> {
 const files = new Map<string, string>();
 const root = model.workspace?.root;
 const planPath = (model.task?.ok ? model.task.value?.planPath : undefined) ?? model.workflow?.planPath;
 const plan = root && planPath ? insideRoot(root, planPath) : undefined;
 if (planPath && plan) {files.set(planPath, plan);}
 for (const item of [...(model.library?.skills ?? []), ...(model.library?.templates ?? [])]) {files.set(item.path, item.path);}
 for (const request of model.telemetry?.requests ?? []) {
  for (const file of request.filesRead) {
   if (isLocalAbsolute(file)) {files.set(file, file);}
  }
 }
 for (const node of model.graph?.shown ?? []) {
  const file = root && node.file ? insideRoot(root, node.file) : undefined;
  if (node.file && file) {files.set(node.file, file);}
 }
 if (model.graph?.built) {files.set(model.graph.graphFile, model.graph.graphFile);}
 return files;
}

/** Mission Control dashboard panel, fed by one read-only model. */
export class MissionControlProvider {
 private panel?: vscode.WebviewPanel;
 private model?: MissionControlModel;
 private openable = new Map<string, string>();
 private terminal?: vscode.Terminal;
 private terminalEnv?: string;
 private reading?: Promise<void>;
 private revision = 0;
 private readAgain = false;
 private readonly visited = new Set<Page>();
 private sessionId?: string;
 private requestEnd?: number;
 private selectedPlan?: string;
 private graphView: GraphView = {};
 private artifactWatchers: vscode.Disposable[] = [];
 private watchedRoots?: string;
 private refreshTimer?: ReturnType<typeof setTimeout>;

 constructor(private readonly agentx: FrontierContext) {}

 private get mediaRoot(): vscode.Uri {
  return vscode.Uri.joinPath(this.agentx.extensionContext.extensionUri, 'media', 'mission-control');
 }

 openDashboard(page: Page = 'overview'): void {
  if (this.panel) {
   this.panel.reveal();
   void this.panel.webview.postMessage({ type: 'page', page });
   this.visit(page);
   return;
  }
  const panel = vscode.window.createWebviewPanel('frontierMissionControl', 'Mission Control', vscode.ViewColumn.One,
   { enableScripts: true, retainContextWhenHidden: true, localResourceRoots: [this.mediaRoot] });
  this.panel = panel;
  this.bindArtifactWatchers();
  const messages = this.attach(panel.webview, page);
  panel.onDidDispose(() => {
   messages.dispose();
   if (this.panel === panel) {
    this.panel = undefined;
    this.disposeArtifactWatchers();
    this.visited.clear();
   }
  });
 }

 /** Re-read the workspace and update every open Mission Control surface; a request during a read runs once after it. */
 refresh(): void {
  if (!this.panel) {return;}
  this.bindArtifactWatchers();
  if (this.reading) {
   this.readAgain = true;
   return;
  }
  const revision = ++this.revision;
  this.reading = this.read(revision).finally(() => {
   if (revision !== this.revision) {return;}
   this.reading = undefined;
   if (this.readAgain) {
    this.readAgain = false;
    this.refresh();
   }
  });
 }

 private bindArtifactWatchers(): void {
  const root = this.agentx.workspaceRoot;
  const binding = root ? this.agentx.workspaceState?.inspect(root) : undefined;
  const stateRoot = root ? binding?.stateRoot ?? resolveFrontierStatePath(root) : undefined;
  const roots = JSON.stringify([root, stateRoot]);
  if (roots === this.watchedRoots) {return;}
  this.selectedPlan = undefined;
  this.disposeArtifactWatchers();
  this.watchedRoots = roots;
  if (!root || !stateRoot) {return;}
  const changed = () => {
   if (!this.panel) {return;}
   if (this.refreshTimer) {clearTimeout(this.refreshTimer);}
   this.refreshTimer = setTimeout(() => {
    this.refreshTimer = undefined;
    this.refresh();
   }, 250);
  };
  const patterns: [string, string][] = [
   [root, '.frontier/issues/*.json'],
   [root, 'docs/execution/plans/*.md'],
   [stateRoot, 'issues/*.json'],
   [stateRoot, 'state/{tasks/*.json,loop-state.json,pending-clarification.json,pending-setup.json}'],
  ];
  for (const [directory, pattern] of patterns) {
   const watcher = vscode.workspace.createFileSystemWatcher(
    new vscode.RelativePattern(vscode.Uri.file(directory), pattern));
   this.artifactWatchers.push(watcher, watcher.onDidCreate(changed),
    watcher.onDidChange(changed), watcher.onDidDelete(changed));
  }
 }

 private disposeArtifactWatchers(): void {
  this.revision++;
  this.reading = undefined;
  this.readAgain = false;
  this.model = undefined;
  this.graphView = {};
  this.sessionId = undefined;
  this.requestEnd = undefined;
  this.openable.clear();
  if (this.refreshTimer) {clearTimeout(this.refreshTimer);}
  this.refreshTimer = undefined;
  for (const disposable of this.artifactWatchers) {disposable.dispose();}
  this.artifactWatchers = [];
  this.watchedRoots = undefined;
 }

 private options(page?: Page): ReadOptions {
  const include = (name: Page) => page ? page === name : this.visited.has(name);
  const library = include('library');
  return {
   library, workflow: include('workflow'), planPath: this.selectedPlan,
   telemetry: include('telemetry') || library
    ? { folder: transcriptFolder(this.agentx.extensionContext.storageUri?.fsPath), sessionId: this.sessionId, endAt: this.requestEnd } : undefined,
   graph: include('visuals'), packs: library,
  };
 }

 private publish(model: MissionControlModel): void {
  const task = model.task?.ok ? model.task.value : undefined;
  const graph = model.graph ?? this.model?.graph;
  const changedView = graph?.view?.focus !== this.graphView.focus || graph?.view?.query !== this.graphView.query;
  this.model = {
   ...model,
   workflow: !model.workflow && task && model.workspace && this.visited.has('workflow')
    ? readWorkflow(model.workspace.root, task) : model.workflow,
  graph: changedView && graph?.built && model.workspace && vscode.workspace.isTrusted
   ? readGraph(model.workspace.root, graph.installed, this.graphView) : graph,
   telemetry: model.telemetry ?? this.model?.telemetry,
   library: model.library ?? this.model?.library,
   packs: model.availability === 'ready' ? model.packs ?? this.model?.packs : undefined,
  };
  this.openable = collectOpenableFiles(this.model);
  void this.panel?.webview.postMessage({ type: 'model', model: this.model });
 }

 private async read(revision: number): Promise<void> {
  try {
   const model = await readMissionControlModel(this.agentx, this.options(), partial => {
    if (revision === this.revision && (!this.model || this.model.work.issuesLoading)) {this.publish(partial);}
   });
   if (revision === this.revision) {this.publish(model);}
  } catch (error) {
   if (revision !== this.revision) {return;}
    if (this.model?.work.issuesLoading) {
     this.model = undefined;
     this.openable.clear();
    }
   void this.panel?.webview.postMessage({ type: 'readError' });
   void vscode.window.showWarningMessage(`Mission Control could not read the workspace: ${error instanceof Error ? error.message : String(error)}`);
  }
 }

 private attach(webview: vscode.Webview, page: Page): vscode.Disposable {
  webview.options = { enableScripts: true, localResourceRoots: [this.mediaRoot] };
  webview.html = renderMissionControlHtml(webview, this.mediaRoot, page);
  return webview.onDidReceiveMessage((message: Message) => {
   this.handle(message, webview).catch((error: unknown) => {
    void vscode.window.showErrorMessage(`Mission Control action failed: ${error instanceof Error ? error.message : String(error)}`);
   });
  });
 }

 /** Handle one webview request. Inputs are checked against the last model; nothing runs without a user click. */
 private async handle(message: Message, webview: vscode.Webview): Promise<void> {
  const command = this.model?.next.command;
  const root = this.agentx.workspaceRoot;
  switch (message?.type) {
   case 'ready':
    if (webview === this.panel?.webview && isPage(message.page)) {this.visited.add(message.page);}
    if (this.model) {void webview.postMessage({ type: 'model', model: this.model });}
    this.refresh();
    return;
   case 'refresh':
    this.refresh();
    return;
   case 'page':
    if (isPage(message.page)) {this.visit(message.page);}
    return;
   case 'openPage':
    if (isPage(message.page)) {this.openDashboard(message.page);}
    return;
   case 'copy':
    if (command) {
     await vscode.env.clipboard.writeText(command);
     void vscode.window.setStatusBarMessage('Mission Control: command copied', 3000);
    }
    return;
   case 'prepare':
    if (command) {this.prepareInTerminal(command);}
    return;
   case 'command':
    if (typeof message.id === 'string' && MISSION_CONTROL_COMMANDS.has(message.id)) {await vscode.commands.executeCommand(message.id);}
    return;
   case 'openFile': {
    const file = typeof message.path === 'string' ? this.openable.get(message.path) : undefined;
    if (!file) {return;}
    const line = typeof message.line === 'number' && Number.isInteger(message.line) && message.line >= 1 ? message.line - 1 : undefined;
    await vscode.window.showTextDocument(vscode.Uri.file(file), { preview: true, selection: line === undefined ? undefined : new vscode.Range(line, 0, line, 0) });
    return;
   }
   case 'openIssue':
    if (typeof message.number === 'number' && this.model?.work.issues.some((issue) => issue.number === message.number)) {
     await vscode.commands.executeCommand('frontier.showIssue', String(message.number));
    }
    return;
   case 'selectSession':
    if (typeof message.id === 'string' && this.model?.telemetry?.sessions.some((session) => session.id === message.id)) {
     this.sessionId = message.id;
     this.requestEnd = undefined;
     this.refresh();
    }
    return;
   case 'requestPage': {
    const telemetry = this.model?.telemetry;
    if (!telemetry?.available || (message.action !== 'older' && message.action !== 'newer')) {return;}
    this.sessionId = telemetry.sessionId;
    this.requestEnd = requestPageEnd(telemetry, message.action === 'older');
    this.refresh();
    return;
   }
    case 'selectPlan':
     if (typeof message.path === 'string' && this.model?.workflow?.plans?.includes(message.path)) {
      this.selectedPlan = message.path;
      this.refresh();
     }
     return;
  case 'exploreGraph': {
   const graph = this.model?.graph;
   if (!root || !vscode.workspace.isTrusted || !this.model || this.model.workspace?.root !== root || !graph?.built) {return;}
   if (typeof message.id === 'string' && graph.shown.some(node => node.id === message.id)) {
    this.graphView = { query: graph.view?.query, focus: message.id };
   } else if (typeof message.query === 'string') {
    this.graphView = { query: message.query.trim().slice(0, 120) || undefined };
   } else {return;}
   this.publish(this.model);
   return;
  }
  case 'buildGraph':
    if (root && await buildCodeGraph(root)) {this.refresh();}
    return;
   case 'installGraphify':
    if (root && await installCodeGraph(root)) {this.refresh();}
    return;
   case 'pluginInstall': {
    const example = this.model?.packs?.examples.find((item) => item.path === message.path);
    const installed = !root ? false : message.from === 'example' ? !!example && await installPlugin(this.agentx, root, example.path)
     : message.from === 'folder' && await installPluginFromFolder(this.agentx, root);
    if (installed) {this.refresh();}
    return;
   }
   case 'pluginAction':
    if (root && typeof message.name === 'string' && typeof message.action === 'string'
     && this.model?.packs?.plugins.some((plugin) => plugin.name === message.name)
     && await setPlugin(this.agentx, root, message.name, message.action)) {this.refresh();}
    return;
   default:
    return;
  }
 }

 /** A first visit must not wait for, or restart, a workspace refresh. */
 private visit(page: Page): void {
  if (this.visited.has(page)) {return;}
  this.visited.add(page);
  const revision = this.revision;
  const root = this.model?.workspace?.root;
  if (page === 'overview' || page === 'setup') {return;}
  if (!root) {
   if (this.reading) {this.readAgain = true;}
   return;
  }
  void readPageData(this.agentx, root, this.options(page)).then(data => {
   if (revision === this.revision && this.model) {
    this.publish({ ...this.model, ...data });
   }
  }).catch((error: unknown) => {
   if (revision !== this.revision) {return;}
    void this.panel?.webview.postMessage({ type: 'readError', page });
   void vscode.window.showWarningMessage(`Mission Control could not read ${page}: ${String(error)}`);
  });
 }

 /** Type a command into a Frontier terminal without pressing Enter, so the user edits placeholders and runs it.
  * The terminal gets the same Frontier state environment as runCli, so private-state workspaces resolve the same state. */
 private prepareInTerminal(command: string): void {
  const root = this.agentx.workspaceRoot;
  const cli = this.agentx.getCliCommand();
  const pwsh = cli.endsWith('.ps1');
  const invoke = pwsh ? `& ${safeQuoteArg(cli, true)}` : `bash ${safeQuoteArg(cli, false)}`;
  const env = root ? this.agentx.workspaceState.environment(root) : undefined;
  const envKey = JSON.stringify([root, env]);
  if (!this.terminal || this.terminal.exitStatus !== undefined || this.terminalEnv !== envKey) {
   this.terminal = vscode.window.createTerminal({ name: 'Frontier', cwd: root, shellPath: pwsh ? 'pwsh' : undefined, env });
   this.terminalEnv = envKey;
  }
  this.terminal.show();
  this.terminal.sendText(command.replace(/^frontier\b/, invoke), false);
 }
}
