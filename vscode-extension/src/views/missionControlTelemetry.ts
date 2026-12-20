import * as fs from 'fs';
import * as path from 'path';
import * as readline from 'readline';

/** Per-request telemetry from Copilot Chat's local transcripts (best effort; token figures are estimates). */
export type ToolGroup = 'reads' | 'skills' | 'searches' | 'edits' | 'commands' | 'subagents' | 'web' | 'questions' | 'images' | 'other';

export interface GroupUse { readonly group: ToolGroup; readonly calls: number; readonly tokens: number }
export interface ToolActivity {
 readonly name: string;
 readonly group: ToolGroup;
 readonly label?: string;
 readonly at: string;
 success?: boolean;
 durationMs?: number;
}
export interface RequestTelemetry {
 readonly index: number;
 readonly at: string;
 readonly prompt: string;
 readonly durationMs: number;
 readonly turns: number;
 readonly toolCalls: number;
 readonly failures: number;
 readonly promptTokens: number;
 readonly replyTokens: number;
 readonly groups: readonly GroupUse[];
 readonly filesRead: readonly string[];
 readonly skills: readonly string[];
 readonly activity?: readonly ToolActivity[];
 readonly agents?: readonly string[];
 readonly reply?: string;
 readonly updateOnly?: boolean;
 readonly replyTruncated?: boolean;
}
export interface SessionSummary { readonly id: string; readonly title: string; readonly updatedAt: string; readonly sizeBytes: number }
export interface TelemetryModel {
 readonly available: boolean;
 readonly reason?: string;
 readonly sessions: readonly SessionSummary[];
 readonly sessionId?: string;
 readonly requests: readonly RequestTelemetry[];
 readonly totalRequests?: number;
 readonly skippedLines: number;
}

const GROUP_OF: Record<string, ToolGroup> = {
 read_file: 'reads', read_notebook_cell_output: 'reads', view_image: 'images', screenshot_page: 'images',
 grep_search: 'searches', file_search: 'searches', semantic_search: 'searches', list_dir: 'searches', vscode_listCodeUsages: 'searches', github_text_search: 'searches',
 apply_patch: 'edits', replace_string_in_file: 'edits', multi_replace_string_in_file: 'edits', create_file: 'edits', edit_notebook_file: 'edits', vscode_renameSymbol: 'edits',
 run_in_terminal: 'commands', execution_subagent: 'commands', send_to_terminal: 'commands', get_terminal_output: 'commands', create_and_run_task: 'commands',
 runSubagent: 'subagents', fetch_webpage: 'web', open_browser_page: 'web', navigate_page: 'web', read_page: 'web', vscode_askQuestions: 'questions',
};
const MAX_SESSIONS = 12;
const MAX_REQUESTS = 60;
const MAX_ACTIVITY = 200;
const MAX_REPLY = 8000;
const CHARS_PER_TOKEN = 4;
const CHARS_PER_LINE = 80;

type Json = Record<string, unknown>;
interface Draft {
 index: number; at: string; prompt: string; last: string; turns: number; toolCalls: number; failures: number; promptChars: number; replyChars: number;
 groups: Map<ToolGroup, { calls: number; chars: number }>; files: Set<string>; skills: Set<string>;
 agents: Set<string>; activity: ToolActivity[]; pending: Map<string, ToolActivity>; reply: string; updateOnly: boolean;
}

const cache = new Map<string, { key: string; requests: RequestTelemetry[]; skipped: number; total: number }>();
const titles = new Map<string, { key: string; title: string }>();

const tokens = (chars: number) => Math.round(chars / CHARS_PER_TOKEN);
const text = (value: unknown) => (typeof value === 'string' ? value : '');

/** Copilot Chat keeps one transcript per chat under the workspace's storage folder. */
export function transcriptFolder(extensionStorage: string | undefined): string | undefined {
 return extensionStorage ? path.join(path.dirname(extensionStorage), 'GitHub.copilot-chat', 'transcripts') : undefined;
}

/** Estimated characters of one file read: the local file's size capped by the line range. Network (UNC) and relative paths are never touched. */
function fileChars(filePath: string, args: Json): number {
 const lines = typeof args.endLine === 'number' && typeof args.startLine === 'number' ? Math.max(1, args.endLine - args.startLine + 1) * CHARS_PER_LINE : Infinity;
 const byLines = Number.isFinite(lines) ? lines : 0;
 if (!path.isAbsolute(filePath) || /^[\\/]{2}/.test(filePath)) {return byLines;}
 try {
  return Math.min(fs.statSync(filePath).size, lines);
 } catch {
  return byLines;
 }
}

function argumentChars(args: Json): number {
 return ['command', 'query', 'prompt', 'oldString', 'newString', 'content', 'input', 'code', 'url'].reduce((sum, key) => sum + text(args[key]).length, 0)
  + (Array.isArray(args.replacements) ? JSON.stringify(args.replacements).length : 0);
}

function addTool(draft: Draft, name: string, args: Json, id: string, at: string): void {
 const filePath = text(args.filePath);
 const isSkill = name === 'read_file' && /[\\/]SKILL\.md$/i.test(filePath);
 const group: ToolGroup = isSkill ? 'skills' : Object.hasOwn(GROUP_OF, name) ? GROUP_OF[name] : 'other';
 const use = draft.groups.get(group) ?? { calls: 0, chars: 0 };
 use.calls += 1;
 use.chars += group === 'reads' || group === 'skills' ? fileChars(filePath, args) : argumentChars(args);
 draft.groups.set(group, use);
 draft.toolCalls += 1;
 let label: string | undefined;
 if (isSkill) {
  label = filePath.split(/[\\/]/).at(-2)?.slice(0, 120);
  if (label) {draft.skills.add(label);}
 } else if (group === 'subagents') {
  label = text(args.agentName).trim().slice(0, 120) || 'Default agent';
  draft.agents.add(label);
 } else if (group === 'reads' && filePath) {
  draft.files.add(filePath);
  label = filePath.split(/[\\/]/).at(-1)?.slice(0, 120);
 }
 const call = { name: name.slice(0, 120), group, label, at };
 if (draft.activity.length === MAX_ACTIVITY) {
  const removed = draft.activity.shift();
  for (const [key, entry] of draft.pending) {
   if (entry === removed) {draft.pending.delete(key); break;}
  }
 }
 draft.activity.push(call);
 if (id) {draft.pending.set(id, call);}
}

function completeTool(draft: Draft, data: Json, at: string): void {
 if (data.success === false) {draft.failures += 1;}
 const id = text(data.toolCallId);
 const call = draft.pending.get(id);
 if (!call) {return;}
 draft.pending.delete(id);
 if (typeof data.success === 'boolean') {call.success = data.success;}
 const elapsed = Date.parse(at) - Date.parse(call.at);
 if (Number.isFinite(elapsed) && elapsed >= 0) {call.durationMs = elapsed;}
}

function finish(draft: Draft): RequestTelemetry {
 return {
  index: draft.index, at: draft.at, prompt: draft.prompt.replace(/\s+/g, ' ').trim().slice(0, 160),
  durationMs: Math.max(0, Date.parse(draft.last) - Date.parse(draft.at)) || 0,
  turns: draft.turns, toolCalls: draft.toolCalls, failures: draft.failures,
  promptTokens: tokens(draft.promptChars), replyTokens: tokens(draft.replyChars),
  groups: [...draft.groups].map(([group, use]) => ({ group, calls: use.calls, tokens: tokens(use.chars) })).sort((a, b) => b.tokens - a.tokens),
  filesRead: [...draft.files].slice(0, 40), skills: [...draft.skills],
  activity: draft.activity, agents: [...draft.agents],
  reply: draft.reply.slice(0, MAX_REPLY), replyTruncated: draft.reply.length > MAX_REPLY, updateOnly: draft.updateOnly,
 };
}

/** Split one transcript into requests (a user message and everything until the next one). */
export async function parseTranscript(filePath: string, endAt?: number): Promise<{ requests: RequestTelemetry[]; skipped: number; total: number }> {
 const requests: RequestTelemetry[] = [];
 let draft: Draft | undefined;
 let index = 0;
 let skipped = 0;
 const lines = readline.createInterface({ input: fs.createReadStream(filePath, { encoding: 'utf8' }), crlfDelay: Infinity });
 for await (const line of lines) {
  if (!line.trim()) {continue;}
  let event: Json;
  try {
   event = JSON.parse(line) as Json;
  } catch {
   skipped += 1;
   continue;
  }
  if (!event || typeof event !== 'object') {skipped += 1; continue;}
  const data = (event.data && typeof event.data === 'object' ? event.data : {}) as Json;
  const at = text(event.timestamp);
  if (event.type === 'user.message') {
  if (draft) {requests.push(finish(draft));}
   index++;
   if (endAt !== undefined && index > endAt) {draft = undefined; continue;}
  if (requests.length >= MAX_REQUESTS) {requests.shift();}
   draft = { index, at, prompt: text(data.content), last: at, turns: 0, toolCalls: 0, failures: 0, promptChars: text(data.content).length,
    replyChars: 0, groups: new Map(), files: new Set(), skills: new Set(), agents: new Set(), activity: [], pending: new Map(), reply: '', updateOnly: false };
   continue;
  }
  if (!draft) {continue;}
  if (at) {draft.last = at;}
  if (event.type === 'assistant.turn_start') {draft.turns += 1;}
  else if (event.type === 'assistant.message') {
   const content = text(data.content);
   draft.replyChars += content.length;
  if (content.trim()) {
   draft.updateOnly = Array.isArray(data.toolRequests) && data.toolRequests.length > 0;
    draft.reply = content.trim().slice(0, MAX_REPLY + 1);
   }
  } else if (event.type === 'tool.execution_start') {
   const args = (data.arguments && typeof data.arguments === 'object' ? data.arguments : {}) as Json;
   addTool(draft, text(data.toolName), args, text(data.toolCallId), at);
  } else if (event.type === 'tool.execution_complete') {completeTool(draft, data, at);}
 }
 if (draft) {requests.push(finish(draft));}
 return { requests, skipped, total: index };
}

export function requestPageEnd(model: TelemetryModel, older: boolean): number | undefined {
 const first = model.requests[0]?.index;
 const last = model.requests.at(-1)?.index;
 if (older && first && first > 1) {return first - 1;}
 if (!older && last && last + MAX_REQUESTS < (model.totalRequests ?? 0)) {return last + MAX_REQUESTS;}
 return undefined;
}

async function firstPrompt(filePath: string, key: string): Promise<string> {
 const known = titles.get(filePath);
 if (known && known.key === key) {return known.title;}
 let title = 'Untitled chat';
 const stream = fs.createReadStream(filePath, { encoding: 'utf8', end: 256 * 1024 });
 const lines = readline.createInterface({ input: stream, crlfDelay: Infinity });
 try {
  for await (const line of lines) {
   if (!line.includes('"user.message"')) {continue;}
   try {
    title = text(((JSON.parse(line) as Json).data as Json)?.content).replace(/\s+/g, ' ').trim().slice(0, 80) || title;
    break;
   } catch {
    continue;
   }
  }
 } catch {
  title = 'Unreadable chat transcript';
 } finally {
  lines.close();
  stream.destroy();
 }
 titles.set(filePath, { key, title });
 return title;
}

/** Transcripts in the folder, newest first; one that vanishes or cannot be read between listing and stat is left out. */
function listTranscripts(folder: string): { id: string; file: string; mtime: number; size: number }[] {
 return fs.readdirSync(folder).filter((name) => name.endsWith('.jsonl')).flatMap((name) => {
  const file = path.join(folder, name);
  try {
   const stat = fs.statSync(file);
   return [{ id: name.replace(/\.jsonl$/, ''), file, mtime: stat.mtimeMs, size: stat.size }];
  } catch {
   return [];
  }
 }).sort((a, b) => b.mtime - a.mtime).slice(0, MAX_SESSIONS);
}

/** Recent chats of this workspace and the requests of the chosen (default: most recent) chat. */
export async function readTelemetry(folder: string | undefined, sessionId?: string, endAt?: number): Promise<TelemetryModel> {
 const none = (reason: string, sessions: SessionSummary[] = []): TelemetryModel => ({ available: false, reason, sessions, requests: [], skippedLines: 0 });
 if (!folder || !fs.existsSync(folder)) {return none('No Copilot Chat transcripts were found for this workspace yet.');}
 let files: ReturnType<typeof listTranscripts>;
 try {
  files = listTranscripts(folder);
 } catch (error) {
  return none(`The transcript folder cannot be read: ${error instanceof Error ? error.message : String(error)}`);
 }
 const sessions = await Promise.all(files.map(async (entry) => ({
  id: entry.id, title: await firstPrompt(entry.file, `${entry.mtime}:${entry.size}`), updatedAt: new Date(entry.mtime).toISOString(), sizeBytes: entry.size,
 })));
 const chosen = files.find((entry) => entry.id === sessionId) ?? files[0];
 if (!chosen) {return none('No Copilot Chat transcripts were found for this workspace yet.', sessions);}
 const end = chosen.id === sessionId ? endAt : undefined;
 const key = `${chosen.mtime}:${chosen.size}:${end ?? 'latest'}`;
 let parsed = cache.get(chosen.file);
 if (!parsed || parsed.key !== key) {
  try {
  parsed = { key, ...(await parseTranscript(chosen.file, end)) };
  } catch (error) {
   return { ...none(`This chat's transcript cannot be read: ${error instanceof Error ? error.message : String(error)}`, sessions), sessionId: chosen.id };
  }
  cache.set(chosen.file, parsed);
 }
 return { available: true, sessions, sessionId: chosen.id, requests: parsed.requests, skippedLines: parsed.skipped, totalRequests: parsed.total };
}
