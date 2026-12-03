import * as vscode from 'vscode';

export class MissionControlLauncher implements vscode.WebviewViewProvider, vscode.Disposable {
 private readonly subscriptions: vscode.Disposable[] = [];

 constructor(private readonly openDashboard: () => void) {}

 resolveWebviewView(view: vscode.WebviewView): void {
  let wasVisible = false;
  const launch = () => {
   const becameVisible = view.visible && !wasVisible;
   wasVisible = view.visible;
   if (!becameVisible) {return;}
   this.openDashboard();
   if (view.visible) {
    void vscode.commands.executeCommand('workbench.action.closeSidebar').then(undefined, (error: unknown) => {
     void vscode.window.showErrorMessage(`Mission Control launcher failed: ${String(error)}`);
    });
   }
  };
  const visibility = view.onDidChangeVisibility(launch);
  const disposed = view.onDidDispose(() => {
   visibility.dispose();
   disposed.dispose();
   const index = this.subscriptions.indexOf(visibility);
   if (index >= 0) {this.subscriptions.splice(index, 2);}
  });
  this.subscriptions.push(visibility, disposed);
  launch();
 }

 dispose(): void {
  for (const subscription of this.subscriptions.splice(0)) {subscription.dispose();}
 }
}