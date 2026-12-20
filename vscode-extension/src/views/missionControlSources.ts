import * as path from 'path';
import * as vscode from 'vscode';
import { FrontierContext } from '../frontierContext';
import { getConfiguredLlmProviderRecord } from '../frontierContextInternals';
import { getAzureCompanionState } from '../utils/companionExtensions';
import { resolveFrontierStatePath } from '../utils/frontierPaths';
import { readHarnessState } from '../utils/harnessState';
import { collectSkillEntries } from './skillTreeProviderInternals';
import { parseTemplate, resolveTemplateFiles } from './templateTreeProviderInternals';
import { getLocalIssues, LocalIssue, normalizeIssues, readJsonFile } from './workTreeProviderInternals';
import { CliRead, describeCliError, LoopSnapshot, parseLoopStatus, parseTaskShow, pickOpenTaskId, TaskSnapshot } from './missionControlData';
import { findGraphify, readGraph } from './missionControlGraph';
import { buildMissionControlModel, Library, MissionControlModel, PageData, SetupFact, WorkIssue } from './missionControlModel';
import { readPacks } from './missionControlPacks';
import { readTelemetry } from './missionControlTelemetry';
import { readLocalWorkflow, readWorkflow } from './missionControlWorkflow';

/** Which optional dashboard data to read; each is read only while its page is in use. */
export interface ReadOptions {
 readonly library: boolean;
 readonly workflow?: boolean;
 readonly planPath?: string;
 readonly telemetry?: { readonly folder?: string; readonly sessionId?: string; readonly endAt?: number };
 readonly graph?: boolean;
 readonly packs?: boolean;
}

interface VersionStamp {
 readonly version?: string;
 readonly provider?: string;
 readonly integration?: string;
 readonly mode?: string;
 readonly llmProvider?: string;
}

/** Read the most recent open task with its plan status; a failure becomes one reason, never an exception. */
export async function readTask(agentx: FrontierContext, root: string): Promise<CliRead<TaskSnapshot | undefined>> {
 let command = 'task list';
 try {
  const id = pickOpenTaskId(await agentx.runCli('task', ['list', '-Json'], root));
  if (!id) {
   return { ok: true, value: undefined };
  }
  command = 'task show';
  return { ok: true, value: parseTaskShow(await agentx.runCli('task', ['show', '-Id', id, '-Json'], root)) };
 } catch (error) {
  return describeCliError(command, error);
 }
}

export async function readLoop(agentx: FrontierContext, root: string): Promise<CliRead<LoopSnapshot>> {
 try {
  return { ok: true, value: parseLoopStatus(await agentx.runCli('loop', ['status', '--json'], root)) };
 } catch (error) {
  return describeCliError('loop status', error);
 }
}

/** Provider issues when the CLI lists any; otherwise the local issue records (the former Work view behaviour). */
export async function readOpenIssues(agentx: FrontierContext, root: string, cliReady: boolean, includeClosed = false): Promise<WorkIssue[]> {
 const isOpen = (issue: LocalIssue) => issue.state?.toLowerCase() !== 'closed';
 let issues: LocalIssue[] = [];
 let source: 'local' | 'provider' = 'local';
 if (cliReady) {
  try {
  issues = normalizeIssues(JSON.parse(await agentx.runCli('issue', ['list', '--json'], root)));
  source = 'provider';
  } catch {
   // Provider listing is optional: local issue records stay available when GitHub or ADO cannot be reached.
  }
 }
 if (issues.length === 0) {
  issues = getLocalIssues(root);
  source = 'local';
 }
 return issues.filter((issue) => includeClosed || isOpen(issue)).flatMap((issue) => typeof issue.number === 'number' ? [{
  ...issue, number: issue.number, title: issue.title ?? '', source, key: `${source}:${issue.number}`,
 }] : []);
}

function llmAdapterLabel(root: string, config: VersionStamp | undefined): string {
 const provider = config?.llmProvider ?? 'copilot';
 if (provider !== 'claude-code') {
  return provider;
 }
 const record = getConfiguredLlmProviderRecord(root, 'claude-code');
 return typeof record?.profile === 'string' && record.profile.trim() === 'local-gateway' ? 'claude-code (LiteLLM + Ollama)' : 'claude-code';
}

/** The facts the former Status view showed. */
export function readSetupFacts(root: string, githubConnected: boolean, adoConnected: boolean): SetupFact[] {
 const version = readJsonFile<VersionStamp>(resolveFrontierStatePath(root, 'version.json'));
 const config = readJsonFile<VersionStamp>(resolveFrontierStatePath(root, 'config.json'));
 const azure = getAzureCompanionState(root);
 return [
  { label: 'Workspace', value: 'ready' },
  { label: 'Version', value: version?.version ?? 'not installed', tone: version?.version ? undefined : 'warn' },
  { label: 'Mode', value: config?.provider ?? config?.integration ?? config?.mode ?? version?.mode ?? 'workspace only' },
  { label: 'LLM adapter', value: llmAdapterLabel(root, config) },
  { label: 'GitHub MCP', value: githubConnected ? 'connected' : 'not connected' },
  { label: 'ADO MCP', value: adoConnected ? 'connected' : 'not connected' },
  { label: 'Azure skills', value: azure === 'installed' ? 'installed' : azure === 'legacy' ? 'upgrade recommended' : azure === 'recommended' ? 'recommended' : 'not needed',
   tone: azure === 'legacy' || azure === 'recommended' ? 'warn' : undefined },
 ];
}

/** Skills and deliverable templates for the Library page (the former Skills and Templates views). */
export function readLibrary(agentx: FrontierContext): Library {
 const skills = collectSkillEntries(agentx.workspaceRoot, agentx.extensionContext.extensionPath)
  .map((entry) => ({ name: entry.name, group: entry.category, description: entry.description, path: entry.filePath }));
 const templates = resolveTemplateFiles(agentx).map((filePath) => {
  const template = parseTemplate(filePath, path.basename(filePath));
  return { name: template.name, group: 'Deliverable templates', description: template.inputs.length ? `${template.inputs.length} inputs` : undefined, path: filePath };
 });
 return { skills, templates };
}

export async function readPageData(agentx: FrontierContext, root: string, options: ReadOptions): Promise<PageData> {
 const [telemetry, packs] = await Promise.all([
  options.telemetry ? readTelemetry(options.telemetry.folder, options.telemetry.sessionId, options.telemetry.endAt) : undefined,
  options.packs && vscode.workspace.isTrusted && agentx.hasCliRuntime() ? readPacks(agentx, root) : undefined,
 ]);
 return {
  ...(options.library && { library: readLibrary(agentx) }),
  ...(options.graph && { graph: readGraph(root, !!findGraphify()) }),
  ...(options.telemetry && { telemetry }),
  ...(options.packs && { packs }),
 };
}

/** Read everything Mission Control shows. Only read-only CLI commands run here. */
export async function readMissionControlModel(agentx: FrontierContext, options: ReadOptions,
 onUpdate?: (model: MissionControlModel) => void): Promise<MissionControlModel> {
 const now = new Date();
 const root = agentx.workspaceRoot;
 if (!root) {
  return buildMissionControlModel({ availability: 'no-workspace', issues: [], setup: [], now });
 }
 const trusted = vscode.workspace.isTrusted;
 const cliReady = trusted && agentx.hasCliRuntime();
 const base = {
  availability: !trusted ? 'untrusted' : cliReady ? 'ready' : 'no-runtime',
  workspace: { name: path.basename(root), root },
  setup: readSetupFacts(root, agentx.githubConnected, agentx.adoConnected), now,
 } as const;
 if (cliReady && onUpdate) {
  onUpdate(buildMissionControlModel({ ...base, issues: [], issuesLoading: true }));
 }
 let boardPending = true;
 const board = readOpenIssues(agentx, root, cliReady, true).finally(() => { boardPending = false; });
 const workspace = Promise.all([
  agentx.getPendingClarification(),
  cliReady ? readTask(agentx, root) : undefined,
  cliReady ? readLoop(agentx, root) : undefined,
  readPageData(agentx, root, options),
 ]).then(([pending, task, loop, pages]) => {
  const input = {
   ...base, ...pages, task, loop,
   pending: pending ? { agentName: pending.agentName, kind: pending.interaction?.kind } : undefined,
   workflow: trusted ? task?.ok && task.value
    ? options.workflow ? readWorkflow(root, task.value) : undefined
    : readLocalWorkflow(root, options.planPath ?? readHarnessState(root).threads.find((thread) => thread.status === 'active' && thread.planPath)?.planPath) : undefined,
  };
  if (boardPending && onUpdate) {
   onUpdate(buildMissionControlModel({ ...input, issues: [], issuesLoading: true }));
  }
  return input;
 });
 const [input, records] = await Promise.all([workspace, board]);
 return buildMissionControlModel({ ...input, issues: records });
}
