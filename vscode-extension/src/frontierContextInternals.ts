import * as vscode from 'vscode';
import * as fs from 'fs';
import * as path from 'path';
import { AgentBoundaries, AgentDefinition } from './frontierContextTypes';
import { collectAssetFiles, resolveAssetPath } from './utils/runtimeAssets';
import { hasFrontierState, resolveFrontierStatePath } from './utils/frontierPaths';
import { parseConfigurationJson } from './utils/configurationJson';

interface McpConfig {
  servers?: Record<string, { type?: string; url?: string; command?: string }>;
}

interface FrontierConfig {
  provider?: string;
  integration?: string;
  mode?: string;
  llmProvider?: string;
  llmProviders?: Record<string, unknown>;
  organization?: string;
  project?: string | number;
  adapters?: Record<string, unknown>;
}

export function readFrontierConfig(root: string | undefined): FrontierConfig | undefined {
  if (!root) {
    return undefined;
  }

  const configPath = resolveFrontierStatePath(root, 'config.json');
  if (!fs.existsSync(configPath)) {
    return undefined;
  }

  try {
    return parseConfigurationJson(fs.readFileSync(configPath, 'utf-8')) as FrontierConfig;
  } catch {
    return undefined;
  }
}

export function getConfiguredLlmProvider(root: string | undefined): string | undefined {
  const config = readFrontierConfig(root);
  if (!config || typeof config.llmProvider !== 'string') {
    return undefined;
  }

  const normalized = config.llmProvider.trim().toLowerCase();
  return normalized || undefined;
}

export function getConfiguredLlmProviderRecord(
  root: string | undefined,
  providerId: string,
): Record<string, unknown> | undefined {
  const config = readFrontierConfig(root);
  if (!config?.llmProviders) {
    return undefined;
  }

  const record = config.llmProviders[providerId];
  if (!record || typeof record !== 'object' || Array.isArray(record)) {
    return undefined;
  }

  return record as Record<string, unknown>;
}

export function readMcpConfig(root: string): McpConfig {
  const mcpPath = path.join(root, '.vscode', 'mcp.json');
  if (!fs.existsSync(mcpPath)) { return {}; }

  try {
    const raw = fs.readFileSync(mcpPath, 'utf-8');
    try {
      return JSON.parse(raw);
    } catch {
      let stripped = '';
      let inString = false;
      let escape = false;

      for (let i = 0; i < raw.length; i++) {
        const ch = raw[i];
        if (escape) {
          stripped += ch;
          escape = false;
          continue;
        }
        if (inString) {
          if (ch === '\\') {
            escape = true;
          } else if (ch === '"') {
            inString = false;
          }
          stripped += ch;
          continue;
        }
        if (ch === '"') {
          inString = true;
          stripped += ch;
          continue;
        }
        if (ch === '/' && raw[i + 1] === '/') {
          while (i < raw.length && raw[i] !== '\n') { i++; }
          continue;
        }
        if (ch === '/' && raw[i + 1] === '*') {
          i += 2;
          while (i < raw.length && !(raw[i] === '*' && raw[i + 1] === '/')) { i++; }
          i++;
          continue;
        }
        stripped += ch;
      }

      return JSON.parse(stripped);
    }
  } catch {
    return {};
  }
}

export function hasCliRuntime(dir: string): boolean {
  return hasFrontierState(dir);
}

export function findCliRuntimeInDir(dir: string, depth: number): string | undefined {
  if (hasCliRuntime(dir)) { return dir; }
  if (depth <= 0) { return undefined; }

  let entries: fs.Dirent[];
  try {
    entries = fs.readdirSync(dir, { withFileTypes: true });
  } catch {
    return undefined;
  }

  for (const entry of entries) {
    if (!entry.isDirectory()) { continue; }
    if (
      entry.name.startsWith('.')
      || entry.name === 'node_modules'
      || entry.name === 'dist'
      || entry.name === 'out'
      || entry.name === 'build'
      || entry.name === '__pycache__'
    ) {
      continue;
    }

    const found = findCliRuntimeInDir(path.join(dir, entry.name), depth - 1);
    if (found) { return found; }
  }

  return undefined;
}

export function collectMatchingFiles(
  dir: string,
  predicate: (name: string) => boolean,
  results: string[],
): void {
  if (!fs.existsSync(dir)) { return; }

  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      collectMatchingFiles(fullPath, predicate, results);
      continue;
    }
    if (entry.isFile() && predicate(entry.name)) {
      results.push(fullPath);
    }
  }
}

export function resolveAgentDefinitionPath(
  workspaceRoot: string | undefined,
  extensionPath: string,
  agentFile: string,
): string | undefined {
  return resolveAssetPath(workspaceRoot, extensionPath, `.github/agents/${agentFile}`)
    ?? resolveAssetPath(workspaceRoot, extensionPath, `.github/agents/internal/${agentFile}`);
}

export function parseAgentDefinition(content: string, agentFile: string): AgentDefinition | undefined {
  const match = content.match(/^---\r?\n([\s\S]*?)\r?\n---/);
  if (!match) { return undefined; }

  const frontmatter = match[1];
  const get = (key: string): string => {
    const valueMatch = frontmatter.match(new RegExp(`^${key}:\\s*(.+)$`, 'm'));
    return valueMatch ? valueMatch[1].replace(/^['"]|['"]$/g, '').trim() : '';
  };

  const getList = (key: string): string[] => {
    const re = new RegExp(`^${key}:\\s*\\n((?:\\s+-\\s+.+\\n?)*)`, 'm');
    const listMatch = frontmatter.match(re);
    if (!listMatch) { return []; }
    return listMatch[1]
      .split('\n')
      .map((line) => line.replace(/^\s*-\s*/, '').replace(/^['"]|['"]$/g, '').trim())
      .filter((line) => line.length > 0);
  };

  const parseTools = (): string[] => {
    const bracketMatch = frontmatter.match(/^tools:\s*\[([^\]]+)\]/m);
    if (bracketMatch) {
      return bracketMatch[1]
        .split(',')
        .map((tool) => tool.trim().replace(/^['"]|['"]$/g, ''))
        .filter((tool) => tool.length > 0);
    }
    return getList('tools');
  };

  const parseBoundaries = (): AgentBoundaries | undefined => {
    const boundariesMatch = frontmatter.match(/^boundaries:\s*\n((?:\s+\w[\s\S]*?)(?=\n\w|$))/m);
    if (!boundariesMatch) { return undefined; }
    const block = boundariesMatch[1];
    const extractPaths = (key: string): string[] => {
      const re = new RegExp(`${key}:\\s*\\n((?:\\s+-\\s+.+\\n?)*)`, 'm');
      const pathMatch = block.match(re);
      if (!pathMatch) { return []; }
      return pathMatch[1]
        .split('\n')
        .map((line) => line.replace(/^\s*-\s*/, '').replace(/^['"]|['"]$/g, '').trim())
        .filter((line) => line.length > 0);
    };
    return { canModify: extractPaths('can_modify'), cannotModify: extractPaths('cannot_modify') };
  };

  const fmName = get('name') || undefined;
  const frontmatterStart = match.index ?? 0;
  const bodyAfterFm = content.substring(frontmatterStart + match[0].length);
  const headingMatch = bodyAfterFm.match(/^#\s+(.+)$/m);
  const displayName = fmName || (headingMatch ? headingMatch[1].trim() : undefined);

  return {
    name: displayName,
    description: get('description'),
    model: get('model'),
    visibility: (get('visibility') as 'public' | 'internal') || undefined,
    constraints: getList('constraints'),
    boundaries: parseBoundaries(),
    fileName: agentFile,
    tools: parseTools(),
    agents: getList('agents'),
  };
}

export function resolveWorkspaceRoot(
  config: vscode.WorkspaceConfiguration,
  folders: readonly vscode.WorkspaceFolder[] | undefined,
  activeRoot?: string,
): string | undefined {
  const explicit = config.get<string>('rootPath', '').trim();
  if (explicit && fs.existsSync(explicit)) {
    return explicit;
  }

  if (!folders || folders.length === 0) {
    return undefined;
  }

  if (activeRoot && folders.some(folder => folder.uri.fsPath === activeRoot)) {
    return activeRoot;
  }
  return folders.length === 1 ? folders[0].uri.fsPath : undefined;
}

export function hasConfiguredIntegration(root: string | undefined, integration: string): boolean {
  if (!root) {
    return false;
  }

  const mcpConfig = readMcpConfig(root);
  if (!mcpConfig.servers) {
    return false;
  }

  return Object.keys(mcpConfig.servers).some(
    (name) => name.toLowerCase().includes(integration.toLowerCase()),
  );
}

export function hasConfiguredAdoAdapter(root: string | undefined): boolean {
  if (!root) {
    return false;
  }

  const config = readFrontierConfig(root);
  if (!config) {
    return false;
  }

  try {
    const adapter = (config.adapters?.ado ?? {}) as Record<string, unknown>;
    const organization = typeof adapter.organization === 'string'
      ? adapter.organization
      : typeof config.organization === 'string'
        ? config.organization
        : '';
    const project = typeof adapter.project === 'string' || typeof adapter.project === 'number'
      ? String(adapter.project)
      : typeof config.project === 'string' || typeof config.project === 'number'
        ? String(config.project)
        : '';
    const activeProvider = [config.provider, config.integration, config.mode]
      .filter((value): value is string => typeof value === 'string')
      .map((value) => value.toLowerCase());

    return activeProvider.includes('ado') || (!!organization && !!project);
  } catch {
    return false;
  }
}

export function hasConfiguredGitHubAdapter(root: string | undefined): boolean {
  const config = readFrontierConfig(root);
  return !!config && [config.provider, config.integration, config.mode].includes('github');
}

export function getConfiguredShell(config: vscode.WorkspaceConfiguration): string {
  return config.get<string>('shell', 'auto');
}

export function buildCliCommand(extensionPath: string, shell: string): string {
  const runtimeDir = path.join(extensionPath, '.github', 'frontier', '.frontier', 'runtime');
  if (shell === 'bash' || (shell === 'auto' && process.platform !== 'win32')) {
    return path.join(runtimeDir, 'frontier.sh');
  }

  return path.join(runtimeDir, 'frontier.ps1');
}

export function safeQuoteArg(arg: string, isPwsh: boolean): string {
  return isPwsh
    ? `'${arg.replace(/['\u2018\u2019\u201a\u201b]/g, quote => quote + quote)}'`
    : `'${arg.replace(/'/g, "'\"'\"'")}'`;
}

export function buildCliInvocation(
  cliPath: string,
  shell: string,
  subcommand: string,
  cliArgs: string[],
): { command: string; shellKind: 'pwsh' | 'bash' } {
  const isPwsh = shell === 'pwsh' || (shell === 'auto' && process.platform === 'win32');
  const argStr = cliArgs.length > 0 ? ' ' + cliArgs.map((a) => safeQuoteArg(a, isPwsh)).join(' ') : '';

  return {
    command: isPwsh
      ? `& ${safeQuoteArg(cliPath, true)} ${safeQuoteArg(subcommand, true)}${argStr}`
      : `bash ${safeQuoteArg(cliPath, false)} ${safeQuoteArg(subcommand, false)}${argStr}`,
    shellKind: isPwsh ? 'pwsh' : 'bash',
  };
}

export function listExecutionPlanFilesForRoot(root: string | undefined): string[] {
  if (!root) {
    return [];
  }

  const candidates: string[] = [];
  // Primary canonical location (docs/execution/plans/)
  collectMatchingFiles(path.join(root, 'docs', 'execution', 'plans'), (name) => name.endsWith('.md'), candidates);
  // Legacy shim paths retained for migration compatibility
  collectMatchingFiles(path.join(root, 'docs', 'plans'), (name) => name.endsWith('.md'), candidates);
  collectMatchingFiles(path.join(root, 'docs'), (name) => /^EXEC-PLAN.+\.md$/i.test(name), candidates);

  return candidates
    .map((candidate) => path.relative(root, candidate).replace(/\\/g, '/'))
    .filter((candidate, index, all) => all.indexOf(candidate) === index)
    .sort();
}

export function collectAgentDefinitionFiles(
  workspaceRoot: string | undefined,
  extensionPath: string,
): string[] {
  const fileSet = new Set<string>();
  for (const filePath of collectAssetFiles(workspaceRoot, extensionPath, '.github/agents', (entry) => entry.endsWith('.agent.md'))) {
    fileSet.add(path.basename(filePath));
  }
  for (const filePath of collectAssetFiles(workspaceRoot, extensionPath, '.github/agents/internal', (entry) => entry.endsWith('.agent.md'))) {
    fileSet.add(path.basename(filePath));
  }
  return [...fileSet].sort();
}