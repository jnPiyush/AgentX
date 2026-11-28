import * as crypto from 'crypto';
import * as vscode from 'vscode';
import { Page } from './missionControlModel';

export type MissionControlMode = 'sidebar' | 'dashboard';

const SCRIPTS = ['ui.js', 'views.js', 'workflow.js', 'telemetry.js', 'visuals.js', 'packs.js', 'pages.js', 'app.js'];

export function createNonce(): string {
 return crypto.randomBytes(16).toString('base64');
}

/** The webview shell: strict CSP (no inline script or style), local assets only, one nonce for the scripts. */
export function renderMissionControlHtml(webview: vscode.Webview, mediaRoot: vscode.Uri, mode: MissionControlMode, page: Page, nonce = createNonce()): string {
 const asset = (name: string) => webview.asWebviewUri(vscode.Uri.joinPath(mediaRoot, name)).toString();
 const csp = [
  "default-src 'none'",
  `style-src ${webview.cspSource}`,
  `img-src ${webview.cspSource} data:`,
  `font-src ${webview.cspSource}`,
  `script-src 'nonce-${nonce}'`,
 ].join('; ');
 const scripts = SCRIPTS.map((name) => `<script nonce="${nonce}" src="${asset(name)}"></script>`).join('\n  ');
 return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta http-equiv="Content-Security-Policy" content="${csp}">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <link rel="stylesheet" href="${asset('app.css')}">
  <title>Mission Control</title>
</head>
<body data-mode="${mode}" data-page="${page}">
  <div id="app"></div>
  ${scripts}
</body>
</html>`;
}
