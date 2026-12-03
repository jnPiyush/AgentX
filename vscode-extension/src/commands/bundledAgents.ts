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
      const content = readFileIfPresent(path.join(root, '.github', 'agents', file));
      if (content === undefined) { return; }
      const header = /^---\r?\n([\s\S]*?)\r?\n---(?:\r?\n|$)/.exec(content)?.[1];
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

// Check the type and read through one handle, so the file cannot change between the two.
function readFileIfPresent(filePath: string): string | undefined {
  let fd: number | undefined;
  try {
    fd = fs.openSync(filePath, fs.constants.O_RDONLY | (fs.constants.O_NONBLOCK ?? 0));
    return fs.fstatSync(fd).isFile() ? fs.readFileSync(fd, 'utf8') : undefined;
  } catch {
    return undefined;
  } finally {
    if (fd !== undefined) { fs.closeSync(fd); }
  }
}