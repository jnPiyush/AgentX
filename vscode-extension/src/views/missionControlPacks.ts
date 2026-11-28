import * as fs from 'fs';
import * as path from 'path';
import { FrontierContext } from '../frontierContext';

/** Frontier offering plugins (expertise packs) for the Skills & packs page, through `frontier plugin`. */
export interface PluginInfo {
 readonly id: string;
 readonly name: string;
 readonly version: string;
 readonly enabled: boolean;
 readonly disabledReason?: string;
 readonly source?: string;
 readonly agents: readonly string[];
 readonly skills: readonly string[];
 readonly templates: readonly string[];
}
export interface ExamplePlugin { readonly name: string; readonly path: string; readonly description?: string }
export interface PacksModel { readonly plugins: readonly PluginInfo[]; readonly examples: readonly ExamplePlugin[]; readonly error?: string }
export interface PluginReview {
 readonly id: string;
 readonly version: string;
 readonly publisher: string;
 readonly sha256: string;
 readonly tools: readonly string[];
 readonly newTools: readonly string[];
 readonly verifiedByIndex: boolean;
 readonly needsConfirmation: boolean;
}

export const PLUGIN_ACTIONS: ReadonlySet<string> = new Set(['enable', 'disable', 'uninstall']);
const SHA256 = /^[a-f0-9]{64}$/;

type Json = Record<string, unknown>;
const strings = (value: unknown) => (Array.isArray(value) ? value.filter((item): item is string => typeof item === 'string') : []);

function parseJson(output: string): unknown {
 const trimmed = output.replace(/^\uFEFF/, '').trim();
 return trimmed ? JSON.parse(trimmed) : [];
}

export function parsePluginList(output: string): PluginInfo[] {
 const value = parseJson(output);
 return (Array.isArray(value) ? value : [value]).filter((item): item is Json => !!item && typeof item === 'object' && typeof (item as Json).name === 'string')
  .map((item) => ({
   id: String(item.id ?? item.name), name: String(item.name), version: String(item.version ?? ''), enabled: item.enabled !== false,
   disabledReason: typeof item.disabledReason === 'string' ? item.disabledReason : undefined, source: typeof item.source === 'string' ? item.source : undefined,
   agents: strings(item.agents), skills: strings(item.skills), templates: strings(item.templates),
  }));
}

/** What `frontier plugin inspect` reports before install; the hash is what the user confirms. */
export function parsePluginReview(output: string): PluginReview {
 const value = parseJson(output) as Json;
 const sha256 = String(value?.sha256 ?? '').toLowerCase();
 if (typeof value?.id !== 'string' || !SHA256.test(sha256)) {
  throw new Error('plugin inspect returned no id or content hash');
 }
 return { id: value.id, version: String(value.version ?? ''), publisher: String(value.publisher ?? ''), sha256, tools: strings(value.tools),
  newTools: strings(value.newTools), verifiedByIndex: value.verifiedByIndex === true, needsConfirmation: value.needsConfirmation !== false };
}

/** True when `frontier plugin install` reports the same version and content already installed. */
export function isUnchangedInstall(output: string): boolean {
 const value = parseJson(output) as Json;
 return !!value && value.unchanged === true;
}

/** Example plugins shipped in the workspace (examples/plugins/<name>/frontier-plugin.json). */
export function findExamplePlugins(root: string): ExamplePlugin[] {
 const folder = path.join(root, 'examples', 'plugins');
 if (!fs.existsSync(folder)) {return [];}
 return fs.readdirSync(folder, { withFileTypes: true }).filter((entry) => entry.isDirectory())
  .map((entry) => path.join(folder, entry.name))
  .filter((dir) => fs.existsSync(path.join(dir, 'frontier-plugin.json')))
  .map((dir) => {
   let description: string | undefined;
   try {
    const manifest = JSON.parse(fs.readFileSync(path.join(dir, 'frontier-plugin.json'), 'utf8')) as Json;
    description = typeof manifest.description === 'string' ? manifest.description : undefined;
   } catch {
    description = 'frontier-plugin.json cannot be read';
   }
   return { name: path.basename(dir), path: dir, description };
  });
}

export async function readPacks(agentx: FrontierContext, root: string): Promise<PacksModel> {
 let examples: ExamplePlugin[] = [];
 try {
  examples = findExamplePlugins(root);
  return { plugins: parsePluginList(await agentx.runCli('plugin', ['list', '-Json'], root)), examples };
 } catch (error) {
  return { plugins: [], examples, error: `Plugins cannot be read: ${error instanceof Error ? error.message : String(error)}`.slice(0, 300) };
 }
}
