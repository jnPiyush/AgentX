import * as path from 'path';
import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';
import { safeQuoteArg } from '../frontierContextInternals';
import { MissionControlModel, Page, PAGES } from './missionControlModel';
import { MissionControlMode, renderMissionControlHtml } from './missionControlHtml';
import { readMissionControlModel } from './missionControlSources';
import { buildCodeGraph, installPlugin, installPluginFromFolder, setPlugin } from './missionControlActions';
import { GRAPHIFY_INSTALL } from './missionControlGraph';
import { transcriptFolder } from './missionControlTelemetry';

/** VS Code commands the webview may request; every other id is ignored. */
export const MISSION_CONTROL_COMMANDS: ReadonlySet<string> = new Set([
 'frontier.addAgent', 'frontier.addSkill', 'frontier.initializeCli', 'frontier.initializeLocalRuntime', 'frontier.runWorkflow',
 'frontier.showPendingClarification', 'workbench.trust.manage',
]);

type Message = {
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
 const planPath = model.task?.ok ? model.task.value?.planPath : undefined;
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

/** Mission Control: the Frontier sidebar webview plus a dashboard panel, both fed by one read-only model. */
export class MissionControlProvider implements vscode.WebviewViewProvider {
 private view?: vscode.WebviewView;
 private panel?: vscode.WebviewPanel;
 private model?: MissionControlModel;
 private openable = new Map<string, string>();
 private terminal?: vscode.Terminal;
 private terminalEnv?: string;
 private reading?: Promise<void>;
 private readAgain = false;
 private readonly visited = new Set<Page>();
 private sessionId?: string;

 constructor(private readonly agentx: FrontierContext) {}

 private get mediaRoot(): vscode.Uri {
  return vscode.Uri.joinPath(this.agentx.extensionContext.extensionUri, 'media', 'mission-control');
 }

 resolveWebviewView(view: vscode.WebviewView): void {
  this.view = view;
  this.attach(view.webview, 'sidebar', 'overview');
  view.onDidDispose(() => { this.view = undefined; });
  view.onDidChangeVisibility(() => { if (view.visible) {this.refresh();} });
 }

 openDashboard(page: Page = 'overview'): void {
  if (this.panel) {
   this.panel.reveal();
   void this.panel.webview.postMessage({ type: 'page', page });
   this.visit(page);
   return;
  }
  this.panel = vscode.window.createWebviewPanel('frontierMissionControl', 'Mission Control', vscode.ViewColumn.One,
   { enableScripts: true, retainContextWhenHidden: true, localResourceRoots: [this.mediaRoot] });
  this.panel.onDidDispose(() => { this.panel = undefined; });
  this.attach(this.panel.webview, 'dashboard', page);
 }

 /** Re-read the workspace and update every open Mission Control surface; a request during a read runs once after it. */
 refresh(): void {
  if (this.reading) {
   this.readAgain = true;
   return;
  }
  this.reading = this.read().finally(() => {
   this.reading = undefined;
   if (this.readAgain) {
    this.readAgain = false;
    this.refresh();
   }
  });
 }

 private async read(): Promise<void> {
  try {
   const skillsPage = !!this.panel && this.visited.has('library');
   const model = await readMissionControlModel(this.agentx, {
    library: skillsPage,
    workflow: !!this.panel && this.visited.has('workflow'),
    telemetry: this.panel && (this.visited.has('telemetry') || skillsPage)
     ? { folder: transcriptFolder(this.agentx.extensionContext.storageUri?.fsPath), sessionId: this.sessionId } : undefined,
    graph: !!this.panel && this.visited.has('visuals'),
    packs: skillsPage,
   });
   this.model = model;
   this.openable = collectOpenableFiles(model);
   for (const webview of [this.view?.webview, this.panel?.webview]) {
    if (webview) {void webview.postMessage({ type: 'model', model });}
   }
  } catch (error) {
   void vscode.window.showWarningMessage(`Mission Control could not read the workspace: ${error instanceof Error ? error.message : String(error)}`);
  }
 }

 private attach(webview: vscode.Webview, mode: MissionControlMode, page: Page): void {
  webview.options = { enableScripts: true, localResourceRoots: [this.mediaRoot] };
  webview.html = renderMissionControlHtml(webview, this.mediaRoot, mode, page);
  webview.onDidReceiveMessage((message: Message) => {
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
     this.refresh();
    }
    return;
   case 'buildGraph':
    if (root && await buildCodeGraph(root)) {this.refresh();}
    return;
   case 'installGraphify':
    this.prepareInTerminal(GRAPHIFY_INSTALL);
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

 /** Pages with their own data (Telemetry, Visuals, Skills & packs) are read from their first visit on. */
 private visit(page: Page): void {
  if (!this.visited.has(page)) {
   this.visited.add(page);
   this.refresh();
  }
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
