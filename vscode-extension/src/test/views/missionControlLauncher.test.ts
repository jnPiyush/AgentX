import { strict as assert } from 'assert';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { FrontierContext } from '../../frontierContext';
import { MissionControlLauncher } from '../../views/missionControlLauncher';
import { MissionControlProvider } from '../../views/missionControlProvider';

function launcherView(initiallyVisible: boolean) {
 let visible = initiallyVisible;
 const visibility = new Set<() => void>();
 const disposal = new Set<() => void>();
 const webview = { html: '', options: {}, onDidReceiveMessage: sinon.spy() };
 const view = {
  webview,
  get visible() {return visible;},
  onDidChangeVisibility: (listener: () => void) => {
   visibility.add(listener);
   return { dispose: () => {visibility.delete(listener);} };
  },
  onDidDispose: (listener: () => void) => {
   disposal.add(listener);
   return { dispose: () => {disposal.delete(listener);} };
  },
 } as unknown as vscode.WebviewView;
 return {
  view, webview, visibility, disposal,
  setVisible: (next: boolean) => {
   visible = next;
   for (const listener of visibility) {listener();}
  },
  disposeView: () => { for (const listener of disposal) {listener();} },
 };
}

describe('Mission Control launcher', () => {
 let sandbox: sinon.SinonSandbox;
 beforeEach(() => { sandbox = sinon.createSandbox(); });
 afterEach(() => { sandbox.restore(); });

 it('opens the editor before closing a visible Frontier sidebar without rendering content', () => {
  const open = sandbox.spy();
  const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
  const view = launcherView(true);
  const launcher = new MissionControlLauncher(open);
  launcher.resolveWebviewView(view.view);
  assert.ok(open.calledOnce);
  assert.deepEqual(execute.firstCall.args, ['workbench.action.closeSidebar']);
  sinon.assert.callOrder(open, execute);
  assert.equal(view.webview.html, '');
  assert.deepEqual(view.webview.options, {});
  assert.equal(view.webview.onDidReceiveMessage.callCount, 0);
  launcher.dispose();
 });

 it('does nothing for a hidden launcher, ignores repeated visible events and relaunches on reopen', () => {
  const open = sandbox.spy();
  const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
  const view = launcherView(false);
  const launcher = new MissionControlLauncher(open);
  launcher.resolveWebviewView(view.view);
  assert.equal(open.callCount, 0);
  assert.equal(execute.callCount, 0);
  view.setVisible(true);
  view.setVisible(true);
  assert.equal(open.callCount, 1);
  assert.equal(execute.callCount, 1);
  view.setVisible(false);
  assert.equal(open.callCount, 1);
  view.setVisible(true);
  assert.equal(open.callCount, 2);
  assert.equal(execute.callCount, 2);
  launcher.dispose();
 });

 it('does not close a sidebar after the Frontier launcher is no longer visible', () => {
  const view = launcherView(true);
  const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
  const launcher = new MissionControlLauncher(() => view.setVisible(false));
  launcher.resolveWebviewView(view.view);
  assert.equal(execute.callCount, 0);
  launcher.dispose();
 });

 it('does not recurse if opening the dashboard repeats its visibility event', () => {
  const view = launcherView(true);
  const open = sandbox.spy(() => view.setVisible(true));
  const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
  const launcher = new MissionControlLauncher(open);
  launcher.resolveWebviewView(view.view);
  assert.equal(open.callCount, 1);
  assert.equal(execute.callCount, 1);
  launcher.dispose();
 });

 it('releases view listeners on view disposal and registration disposal', () => {
  const open = sandbox.spy();
  sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
  const launcher = new MissionControlLauncher(open);
  const first = launcherView(false);
  const second = launcherView(false);
  launcher.resolveWebviewView(first.view);
  launcher.resolveWebviewView(second.view);
  first.disposeView();
  assert.equal(first.visibility.size, 0);
  assert.equal(first.disposal.size, 0);
  assert.equal(second.visibility.size, 1);
  launcher.dispose();
  launcher.dispose();
  assert.equal(second.visibility.size, 0);
  assert.equal(second.disposal.size, 0);
  first.setVisible(true);
  second.setVisible(true);
  assert.equal(open.callCount, 0);
 });

 it('reuses and reopens the editor panel with existing page ids without closing unrelated sidebars', () => {
  const execute = sandbox.stub(vscode.commands, 'executeCommand').resolves(undefined);
  const reveal = sandbox.spy();
  const postMessage = sandbox.stub().resolves(true);
  const releaseMessages = sandbox.spy();
    let disposePanel: () => void = () => undefined;
  const webview = { cspSource: 'x', asWebviewUri: (uri: vscode.Uri) => uri,
   postMessage, html: '', options: {},
   onDidReceiveMessage: () => ({ dispose: releaseMessages }),
  };
  const panel = { webview, reveal, onDidDispose: (listener: () => void) => {
   disposePanel = listener;
   return { dispose: () => undefined };
  } } as unknown as vscode.WebviewPanel;
  const create = sandbox.stub(vscode.window, 'createWebviewPanel').returns(panel);
  const context = { extensionContext: { extensionUri: vscode.Uri.file('/extension') } } as FrontierContext;
  const provider = new MissionControlProvider(context);
  sandbox.stub(provider, 'refresh');
  provider.openDashboard('workflow');
  assert.match(webview.html, /data-mode="dashboard" data-page="workflow"/);
  provider.openDashboard('library');
  assert.equal(create.callCount, 1);
  assert.ok(reveal.calledOnce);
  assert.deepEqual(postMessage.firstCall.args, [{ type: 'page', page: 'library' }]);
  disposePanel();
  assert.ok(releaseMessages.calledOnce);
  provider.openDashboard('overview');
  assert.equal(create.callCount, 2);
  assert.match(webview.html, /data-page="overview"/);
  assert.equal(execute.callCount, 0);
  disposePanel();
 });
});