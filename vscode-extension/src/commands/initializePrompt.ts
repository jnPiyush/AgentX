import * as path from 'path';
import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';

export const INITIALIZE_ACTION = 'Initialize Workspace';
export const NOT_NOW_ACTION = 'Not now';
export const NEVER_ACTION = "Don't ask again";
const DISMISSED_KEY = 'frontier.initializePrompt.dismissed';

const offered = new Set<string>();

/**
 * Offer Initialize Workspace once per window for a trusted folder that has no Frontier state yet.
 * "Don't ask again" is remembered per workspace.
 */
export async function maybePromptToInitialize(agentx: FrontierContext): Promise<void> {
 const root = agentx.workspaceRoot;
 const memento = agentx.extensionContext.workspaceState;
 if (!root || !vscode.workspace.isTrusted || offered.has(root) || agentx.hasCliRuntime()
  || memento.get<boolean>(DISMISSED_KEY, false)) {
  return;
 }
 offered.add(root);
 const choice = await vscode.window.showInformationMessage(
  `Frontier is not initialized in ${path.basename(root)}. Initialize this workspace so Mission Control can track the backlog, plan and quality loop?`,
  INITIALIZE_ACTION, NOT_NOW_ACTION, NEVER_ACTION);
 if (choice === INITIALIZE_ACTION) {
  await vscode.commands.executeCommand('frontier.initializeLocalRuntime');
 } else if (choice === NEVER_ACTION) {
  await memento.update(DISMISSED_KEY, true);
 }
}

/** Test hook: forget which folders were offered in this window. */
export function resetInitializePromptForTests(): void {
 offered.clear();
}
