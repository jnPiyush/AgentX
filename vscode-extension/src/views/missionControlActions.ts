import * as vscode from 'vscode';
import { execFile } from 'child_process';
import * as os from 'os';
import * as path from 'path';
import { FrontierContext } from '../frontierContext';
import { buildGraph, findGraphify, findGraphTool, GRAPHIFY_PACKAGE } from './missionControlGraph';
import { isUnchangedInstall, parsePluginReview, PLUGIN_ACTIONS } from './missionControlPacks';

/** Mission Control actions that change state; each one runs only after an explicit, informed user choice. */

let graphBuild: Promise<void> | undefined;
let graphInstallation: Promise<boolean> | undefined;

export async function installCodeGraph(root: string): Promise<boolean> {
 if (!vscode.workspace.isTrusted) {throw new Error('Trust this workspace before installing graphify.');}
 if (graphInstallation) {return graphInstallation;}
 const install = async (): Promise<boolean> => {
    if (findGraphify()) {return true;}
    const uv = findGraphTool('uv');
    const python = uv ? undefined : findGraphTool('python') ?? findGraphTool('python3') ?? findGraphTool('py');
    if (!uv && !python) {throw new Error('Install Python or uv first, then refresh Code graph and install graphify.');}
    const detail = `Download and install ${GRAPHIFY_PACKAGE} into your user tool directory.${uv ? '' : ' This also installs uv with Python pip --user.'} No administrator access is requested.`;
    if (await vscode.window.showWarningMessage('Install graphify?', { modal: true, detail }, 'Install') !== 'Install') {return false;}
    const env = { ...process.env, UV_TOOL_BIN_DIR: process.env.UV_TOOL_BIN_DIR || path.join(os.homedir(), '.local', 'bin') };
   try {
    await vscode.window.withProgress({ location: vscode.ProgressLocation.Notification, title: 'Installing graphify', cancellable: true }, async (_progress, token) => {
     const controller = new AbortController();
     const cancellation = token.onCancellationRequested(() => controller.abort());
     const run = (file: string, args: string[]) => new Promise<void>((resolve, reject) => {
      if (token.isCancellationRequested) {reject(new vscode.CancellationError()); return;}
      execFile(file, args, { cwd: root, env, signal: controller.signal, timeout: 5 * 60 * 1000, windowsHide: true, maxBuffer: 4 * 1024 * 1024 },
      (error, _stdout, stderr) => token.isCancellationRequested || controller.signal.aborted ? reject(new vscode.CancellationError())
       : error ? reject(new Error(`graphify installation failed: ${String(stderr || error.message).trim().slice(-1200)}`)) : resolve());
     });
     try {
      if (!uv && python) {await run(python, ['-m', 'pip', 'install', '--user', 'uv']);}
      await run(uv ?? python!, [...(uv ? [] : ['-m', 'uv']), 'tool', 'install', GRAPHIFY_PACKAGE]);
      if (token.isCancellationRequested) {throw new vscode.CancellationError();}
      if (!findGraphify()) {throw new Error('Installation finished but graphify was not found. Check UV_TOOL_BIN_DIR and refresh Code graph.');}
     } finally {cancellation.dispose();}
    });
   } catch (error) {
    if (error instanceof vscode.CancellationError) {return false;}
    throw error;
   }
    void vscode.window.showInformationMessage('graphify installed. You can now build the code graph.');
    return true;
 };
 graphInstallation = install();
 try {return await graphInstallation;} finally {graphInstallation = undefined;}
}

/** Inspect a plugin folder, show what it is and what it may use, and install only with that content hash confirmed. */
export async function installPlugin(agentx: FrontierContext, root: string, source: string): Promise<boolean> {
 const review = parsePluginReview(await agentx.runCli('plugin', ['inspect', source, '-Json'], root));
 const detail = [`Version ${review.version}${review.publisher ? ` from ${review.publisher}` : ''}`, `SHA-256 ${review.sha256}`,
  `Tools: ${review.tools.join(', ') || 'none'}`, review.newTools.length && review.newTools.length < review.tools.length ? `New tools: ${review.newTools.join(', ')}` : '',
  review.verifiedByIndex ? 'Verified by the plugin index.' : 'Not verified by a plugin index.', `Source: ${source}`].filter(Boolean).join('\n');
 const choice = await vscode.window.showWarningMessage(`Install the plugin ${review.id}?`, { modal: true, detail }, 'Install');
 if (choice !== 'Install') {return false;}
 const output = await agentx.runCli('plugin', ['install', source, '-ConfirmHash', review.sha256, '-Json'], root);
 void vscode.window.showInformationMessage(isUnchangedInstall(output)
  ? `${review.id} ${review.version} is already installed with this content; enable it on the Skills & packs page if it is disabled.`
  : `Installed ${review.id} ${review.version}.`);
 return true;
}

/** Ask for a folder that holds frontier-plugin.json, then install it. */
export async function installPluginFromFolder(agentx: FrontierContext, root: string): Promise<boolean> {
 const picked = await vscode.window.showOpenDialog({ canSelectFolders: true, canSelectFiles: false, canSelectMany: false, openLabel: 'Inspect plugin' });
 return picked?.[0] ? installPlugin(agentx, root, picked[0].fsPath) : false;
}

/** Enable, disable or uninstall an installed plugin; disable and uninstall ask first. */
export async function setPlugin(agentx: FrontierContext, root: string, name: string, action: string): Promise<boolean> {
 if (!PLUGIN_ACTIONS.has(action)) {return false;}
 if (action !== 'enable') {
  const verb = action === 'uninstall' ? 'Uninstall' : 'Disable';
  const detail = action === 'uninstall' ? 'Its agents, skills and templates are removed from your plugin store.' : 'Its agents, skills and templates stop loading until you enable it.';
  if (await vscode.window.showWarningMessage(`${verb} the plugin ${name}?`, { modal: true, detail }, verb) !== verb) {return false;}
 }
 await agentx.runCli('plugin', [action, name, '-Json'], root);
 return true;
}

/** Build the graphify code graph with progress; one build at a time; without graphify, say how to install it. */
export async function buildCodeGraph(root: string): Promise<boolean> {
 if (!vscode.workspace.isTrusted) {throw new Error('Trust this workspace before building the graph.');}
 if (graphBuild) {
  void vscode.window.showInformationMessage('The code graph is already being built.');
  return false;
 }
 const graphify = findGraphify();
 if (!graphify) {
  const name = process.platform === 'win32' ? 'graphify.exe' : 'graphify';
    void vscode.window.showInformationMessage(`${name} was not found. Use "Install graphify" on the Code graph page, then refresh.`);
  return false;
 }
 graphBuild = buildGraph(graphify, root);
 try {
  await vscode.window.withProgress({ location: vscode.ProgressLocation.Notification, title: 'Building the code graph with graphify' }, () => graphBuild as Promise<void>);
 } finally {
  graphBuild = undefined;
 }
 return true;
}
