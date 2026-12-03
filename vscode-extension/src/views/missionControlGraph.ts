import { execFile } from 'child_process';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { resolveFrontierStatePath } from '../utils/frontierPaths';

/** Graphify code graph for the Visuals page: build on request, then summarise graph.json for the webview. */
export interface GraphNode { readonly id: string; readonly label: string; readonly file?: string; readonly group: string; readonly degree: number }
export interface GraphEdge { readonly source: string; readonly target: string }
export interface GraphModel {
 readonly installed: boolean;
 readonly built: boolean;
 readonly builtAt?: string;
 readonly nodes: number;
 readonly links: number;
 readonly shown: readonly GraphNode[];
 readonly edges: readonly GraphEdge[];
 readonly groups: readonly { readonly name: string; readonly count: number }[];
 readonly graphFile: string;
 readonly error?: string;
}

/** Graphify version pinned by meta_harness (decision D-016), shared by confirmed installers. */
export const GRAPHIFY_PACKAGE = 'graphifyy[mcp]==0.9.71';
export const GRAPHIFY_INSTALL = `uv tool install "${GRAPHIFY_PACKAGE}"; uv tool update-shell`;
const SHOWN_MAX = 120;
const BUILD_TIMEOUT_MS = 5 * 60 * 1000;

type Json = Record<string, unknown>;
const summaries = new Map<string, { key: string; summary: Pick<GraphModel, 'nodes' | 'links' | 'shown' | 'edges' | 'groups'> }>();

/** Frontier's state folder for the graph (private state root in private-state mode). */
export function graphFolder(root: string): string {
 return resolveFrontierStatePath(root, 'state', 'graph');
}

/** Search PATH and user tool bins. On Windows use .exe files because execFile cannot start a .cmd. */
export function findGraphTool(tool: string, env: NodeJS.ProcessEnv = process.env): string | undefined {
 const name = process.platform === 'win32' ? `${tool}.exe` : tool;
 const home = env.USERPROFILE ?? env.HOME ?? os.homedir();
 const directories = [...(env.PATH ?? env.Path ?? '').split(path.delimiter),
  env.UV_TOOL_BIN_DIR, env.XDG_BIN_HOME, path.join(home, '.local', 'bin'), path.join(home, '.cargo', 'bin'),
  env.APPDATA ? path.join(env.APPDATA, 'Python', 'Scripts') : undefined];
 for (const dir of directories) {
  if (!dir) {continue;}
  const candidate = path.join(dir.replace(/^"|"$/g, ''), name);
  try {if (fs.statSync(candidate).isFile()) {return candidate;}} catch {continue;}
 }
 return undefined;
}

export function findGraphify(env: NodeJS.ProcessEnv = process.env): string | undefined {
 return findGraphTool('graphify', env);
}

function relativeFile(root: string, value: unknown): string | undefined {
 if (typeof value !== 'string' || !value) {return undefined;}
 const absolute = path.resolve(root, value);
 const relative = path.relative(root, absolute);
 return relative && !relative.startsWith('..') && !path.isAbsolute(relative) ? relative.split(path.sep).join('/') : undefined;
}

/** Keep the best-connected nodes and the edges among them; group by community, else by top folders. */
export function summarizeGraph(graph: unknown, root: string, limit = SHOWN_MAX): Pick<GraphModel, 'nodes' | 'links' | 'shown' | 'edges' | 'groups'> {
 const data = (graph && typeof graph === 'object' ? graph : {}) as Json;
 const nodes = (Array.isArray(data.nodes) ? data.nodes : []).filter((node): node is Json => !!node && typeof node === 'object');
 const links = (Array.isArray(data.links) ? data.links : Array.isArray(data.edges) ? data.edges : []).filter((link): link is Json => !!link && typeof link === 'object');
 const ids = nodes.map((node, index) => String(node.id ?? index));
 const known = new Set(ids);
 const endpoint = (value: unknown) => (known.has(String(value)) ? String(value) : typeof value === 'number' && ids[value] !== undefined ? ids[value] : String(value));
 const degree = new Map<string, number>();
 const pairs = links.map((link) => ({ source: endpoint(link.source), target: endpoint(link.target) })).filter((pair) => pair.source !== pair.target);
 for (const pair of pairs) {
  degree.set(pair.source, (degree.get(pair.source) ?? 0) + 1);
  degree.set(pair.target, (degree.get(pair.target) ?? 0) + 1);
 }
 const all = nodes.map((node, index): GraphNode => {
  const id = ids[index];
  const file = relativeFile(root, node.source_file ?? node.file ?? node.path);
  const community = node.community ?? node.group;
  const folder = file ? path.posix.dirname(file) : undefined;
  const group = community !== undefined && community !== null ? `community ${String(community)}`
   : folder === undefined ? 'other' : folder === '.' ? '(root)' : folder.split('/').slice(0, 2).join('/');
  return { id, label: String(node.label ?? node.name ?? id).slice(0, 80), file, group, degree: degree.get(id) ?? 0 };
 });
 const shown = [...all].sort((a, b) => b.degree - a.degree || a.label.localeCompare(b.label)).slice(0, limit);
 const keep = new Set(shown.map((node) => node.id));
 const counts = new Map<string, number>();
 for (const node of shown) {counts.set(node.group, (counts.get(node.group) ?? 0) + 1);}
 return {
  nodes: nodes.length, links: pairs.length, shown,
  edges: pairs.filter((pair) => keep.has(pair.source) && keep.has(pair.target)).slice(0, limit * 4),
  groups: [...counts].map(([name, count]) => ({ name, count })).sort((a, b) => b.count - a.count),
 };
}

export function readGraph(root: string, installed: boolean): GraphModel {
 const empty = { installed, built: false, nodes: 0, links: 0, shown: [], edges: [], groups: [], graphFile: '' };
 const message = (error: unknown) => (error instanceof Error ? error.message : String(error));
 let graphFile: string;
 try {
  graphFile = path.join(graphFolder(root), 'graph.json');
 } catch (error) {
  return { ...empty, error: `Frontier state folder unavailable: ${message(error)}` };
 }
 let fd: number;
 try {
  fd = fs.openSync(graphFile, 'r');
 } catch (error) {
  const missing = (error as NodeJS.ErrnoException).code === 'ENOENT';
  return missing ? { ...empty, graphFile } : { ...empty, graphFile, error: `graph.json cannot be read: ${message(error)}` };
 }
 try {
  const stat = fs.fstatSync(fd);
  const key = `${stat.mtimeMs}:${stat.size}`;
  let cached = summaries.get(graphFile);
  if (!cached || cached.key !== key) {
   const graph = JSON.parse(fs.readFileSync(fd, 'utf8')) as Json;
   if (!graph || !Array.isArray(graph.nodes)) {throw new Error('it has no nodes list (expected node-link JSON from graphify)');}
   cached = { key, summary: summarizeGraph(graph, root) };
   summaries.set(graphFile, cached);
  }
  return { ...empty, graphFile, built: true, builtAt: stat.mtime.toISOString(), ...cached.summary };
 } catch (error) {
  return { ...empty, graphFile, error: `graph.json cannot be read: ${message(error)}` };
 } finally {
  fs.closeSync(fd);
 }
}

/** Run `graphify extract` on the workspace (code only, no HTML) and keep graph.json in Frontier's state folder. */
export function buildGraph(graphify: string, root: string): Promise<void> {
 const staging = path.join(graphFolder(root), 'staging');
 fs.mkdirSync(staging, { recursive: true });
 return new Promise((resolve, reject) => {
  execFile(graphify, ['extract', root, '--code-only', '--out', staging, '--no-viz', '--force'],
   { timeout: BUILD_TIMEOUT_MS, windowsHide: true, maxBuffer: 16 * 1024 * 1024, env: { ...process.env, GRAPHIFY_QUERY_LOG_DISABLE: '1' } },
   (error, _stdout, stderr) => {
    if (error) {
     reject(new Error(`graphify extract failed: ${String(stderr || error.message).trim().slice(0, 400)}`));
     return;
    }
    try {
     fs.renameSync(path.join(staging, 'graphify-out', 'graph.json'), path.join(graphFolder(root), 'graph.json'));
     resolve();
    } catch (moveError) {
     reject(new Error(`graphify did not write graph.json: ${moveError instanceof Error ? moveError.message : String(moveError)}`));
    }
   });
 });
}
