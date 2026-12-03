import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';
import { MissionControlProvider } from './missionControlProvider';
import { MissionControlLauncher } from './missionControlLauncher';

const registeredSidebarViewIds = new Set<string>();

export interface SidebarProviders {
 readonly missionControlProvider: MissionControlProvider;
}

export function createSidebarProviders(agentx: FrontierContext): SidebarProviders {
 return { missionControlProvider: new MissionControlProvider(agentx) };
}

export function registerSidebarProviders(providers: SidebarProviders): vscode.Disposable[] {
 const launcher = new MissionControlLauncher(() => providers.missionControlProvider.openDashboard());
 const disposables = [
    vscode.window.registerWebviewViewProvider('frontier-work', launcher),
  vscode.commands.registerCommand('frontier.openMissionControl', () => providers.missionControlProvider.openDashboard()),
    launcher,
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