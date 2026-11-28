import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';
import { MissionControlProvider } from './missionControlProvider';

const registeredSidebarViewIds = new Set<string>();

export interface SidebarProviders {
 readonly missionControlProvider: MissionControlProvider;
}

export function createSidebarProviders(agentx: FrontierContext): SidebarProviders {
 return { missionControlProvider: new MissionControlProvider(agentx) };
}

/** The Frontier side panel is one Mission Control webview; its dashboard opens in an editor panel. */
export function registerSidebarProviders(providers: SidebarProviders): vscode.Disposable[] {
 const disposables = [
  vscode.window.registerWebviewViewProvider('frontier-work', providers.missionControlProvider, { webviewOptions: { retainContextWhenHidden: true } }),
  vscode.commands.registerCommand('frontier.openMissionControl', () => providers.missionControlProvider.openDashboard()),
 ];
 registeredSidebarViewIds.add('frontier-work');
 return disposables;
}

export function getRegisteredSidebarViewIds(): readonly string[] {
 return [...registeredSidebarViewIds];
}

export function refreshSidebarProviders(providers: SidebarProviders): void {
 providers.missionControlProvider.refresh();
}