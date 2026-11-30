import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';
import { buildGraph, findGraphify } from './missionControlGraph';
import { isUnchangedInstall, parsePluginReview, PLUGIN_ACTIONS } from './missionControlPacks';

/** Mission Control actions that change state; each one runs only after an explicit, informed user choice. */

let graphBuild: Promise<void> | undefined;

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
 if (graphBuild) {
  void vscode.window.showInformationMessage('The code graph is already being built.');
  return false;
 }
 const graphify = findGraphify();
 if (!graphify) {
  const name = process.platform === 'win32' ? 'graphify.exe' : 'graphify';
  void vscode.window.showInformationMessage(`${name} is not on PATH. Use "Install graphify" on the Visuals page, then restart VS Code.`);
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
