import * as fs from 'fs';
import * as path from 'path';
import * as vscode from 'vscode';

export async function disableBundledAgentsForSeededWorkspace(
  root: string | undefined,
): Promise<void> {
  if (!vscode.workspace.isTrusted || !root) { return; }
  const uri = vscode.Uri.file(root);
  if (!vscode.workspace.getWorkspaceFolder(uri)) { return; }

  try {
    const identities = [
      ['frontier.agent.md', 'Frontier E2E SDLC'],
      ['engineer.agent.md', 'Frontier Engineer'],
    ];
    for (const [file, name] of identities) {
      const agentPath = path.join(root, '.github', 'agents', file);
      if (!fs.existsSync(agentPath) || !fs.statSync(agentPath).isFile()) { return; }
      const header = /^---\r?\n([\s\S]*?)\r?\n---(?:\r?\n|$)/
        .exec(fs.readFileSync(agentPath, 'utf8'))?.[1];
      const identity = header?.match(/^name:\s*([^\r\n]+)$/m)?.[1].trim();
      if (identity !== name && identity !== `'${name}'` && identity !== `"${name}"`) {
        return;
      }
    }

    const configuration = vscode.workspace.getConfiguration('frontier', uri);
    if (configuration.get<boolean>('useBundledAgents', true) === false) { return; }
    await configuration.update('useBundledAgents', false, vscode.ConfigurationTarget.Workspace);
  } catch (error) {
    console.error('Frontier bundled agent configuration failed:', error);
  }
}