/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as sinon from 'sinon';
import * as vscode from 'vscode';
import { buildMissionControlModel } from '../../views/missionControlModel';
import { findGraphify, readGraph, summarizeGraph } from '../../views/missionControlGraph';
import { findExamplePlugins, isUnchangedInstall, parsePluginList, parsePluginReview } from '../../views/missionControlPacks';
import { parseTranscript, readTelemetry, requestPageEnd, transcriptFolder } from '../../views/missionControlTelemetry';
import { collectOpenableFiles, MissionControlProvider } from '../../views/missionControlProvider';

const tempRoot = () => fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-mc-insights-'));
const event = (type: string, data: object, timestamp: string) => JSON.stringify({ type, data, timestamp });

function writeTranscript(folder: string, id: string, root: string): string {
  const file = path.join(folder, `${id}.jsonl`);
  fs.writeFileSync(path.join(root, 'a.ts'), 'x'.repeat(400), 'utf8');
  fs.writeFileSync(file, [
   event('session.start', { sessionId: id }, '2026-11-28T10:00:00.000Z'),
   event('user.message', { content: 'Build the telemetry page' }, '2026-11-28T10:00:00.000Z'),
   event('assistant.turn_start', {}, '2026-11-28T10:00:01.000Z'),
   event('tool.execution_start', { toolName: 'read_file', arguments: { filePath: path.join(root, 'skills', 'ui-ux-uplift', 'SKILL.md'), startLine: 1, endLine: 10 } }, '2026-11-28T10:00:02.000Z'),
   event('tool.execution_start', { toolName: 'read_file', arguments: { filePath: path.join(root, 'a.ts'), startLine: 1, endLine: 2 } }, '2026-11-28T10:00:03.000Z'),
   event('tool.execution_start', { toolName: 'run_in_terminal', arguments: { command: 'npm test' } }, '2026-11-28T10:00:04.000Z'),
   event('tool.execution_complete', { success: false }, '2026-11-28T10:00:20.000Z'),
   'not json',
   event('assistant.message', { content: 'Done.' }, '2026-11-28T10:00:30.000Z'),
   event('user.message', { content: 'Second request' }, '2026-11-28T10:01:00.000Z'),
   event('assistant.turn_start', {}, '2026-11-28T10:01:02.000Z'),
  ].join('\n'), 'utf8');
  return file;
}

describe('Mission Control telemetry', () => {
  it('pages back to the first request and distinguishes a tool update from a reply', async () => {
    const root = tempRoot();
    const at = '2026-12-19T10:00:00Z';
    fs.writeFileSync(path.join(root, 'long.jsonl'), Array.from({ length: 61 }, (_, index) => [
      event('user.message', { content: `Request ${index + 1}` }, at),
      event('assistant.message', { content: 'Checking', toolRequests: [{ name: 'read_file' }] }, at),
    ]).flat().join('\n'));
    const latest = await readTelemetry(root);
    assert.equal(latest.requests[0].index, 2);
    const first = await readTelemetry(root, latest.sessionId, requestPageEnd(latest, true));
    assert.deepEqual(first.requests.map(request => request.index), [1]);
    assert.equal(first.totalRequests, 61);
    assert.equal(first.requests[0].updateOnly, true);
    assert.equal(first.requests[0].reply, 'Checking');
    assert.equal(requestPageEnd(first, false), undefined);
  });

  it('keeps parallel call outcomes, skill and agent labels and the reply with their request', async () => {
    const file = path.join(tempRoot(), 'trace.jsonl');
    const at = '2026-12-19T10:00:00Z';
    fs.writeFileSync(file, [
      event('user.message', { content: 'Inspect' }, at),
      event('tool.execution_start', { toolCallId: 'one', toolName: 'runSubagent',
        arguments: { agentName: 'Reviewer', prompt: 'private delegation' } }, at),
      event('tool.execution_start', { toolCallId: 'two', toolName: 'read_file',
        arguments: { filePath: 'skills/testing/SKILL.md' } }, at),
      event('tool.execution_complete', { toolCallId: 'two', success: true }, '2026-12-19T10:00:01Z'),
      event('tool.execution_complete', { toolCallId: 'one', success: false }, '2026-12-19T10:00:03Z'),
      event('assistant.message', { content: 'Review incomplete.' }, '2026-12-19T10:00:04Z'),
      event('user.message', { content: 'Retry' }, at),
      event('tool.execution_start', { toolName: 'run_in_terminal', arguments: { command: 'private command' } }, at),
    ].join('\n'));
    const { requests } = await parseTranscript(file);
    assert.equal(requests.length, 2);
    assert.doesNotMatch(JSON.stringify(requests), /private command|private delegation/);
    assert.equal(requests[0].reply, 'Review incomplete.');
    assert.deepEqual(requests[0].agents, ['Reviewer']);
    assert.deepEqual(requests[0].activity?.map(call => [call.label, call.success, call.durationMs]),
      [['Reviewer', false, 3000], ['testing', true, 1000]]);
    assert.equal(requests[1].reply, '');
    assert.equal(requests[1].activity?.[0].success, undefined);
  });

  it('counts current patch inputs as edits and includes their size once', async () => {
    const root = tempRoot();
    const file = path.join(root, 'patch.jsonl');
    const input = 'p'.repeat(400);
    fs.writeFileSync(file, [event('user.message', { content: 'Patch' }, '2026-12-02T10:00:00Z'),
      event('tool.execution_start', { toolName: 'apply_patch', arguments: { input } }, '2026-12-02T10:00:01Z')].join('\n'));
    const { requests } = await parseTranscript(file);
    assert.deepEqual(requests[0].groups, [{ group: 'edits', calls: 1, tokens: 100 }]);
  });
  it('splits a transcript into requests with tool groups, skills, files and failures', async () => {
    const root = tempRoot();
    const { requests, skipped } = await parseTranscript(writeTranscript(root, 'chat-1', root));
    assert.equal(skipped, 1);
    assert.equal(requests.length, 2);
    const [first, second] = requests;
    assert.equal(first.prompt, 'Build the telemetry page');
    assert.equal(first.durationMs, 30000);
    assert.deepEqual([first.turns, first.toolCalls, first.failures], [1, 3, 1]);
    assert.deepEqual(first.skills, ['ui-ux-uplift']);
    assert.deepEqual(first.filesRead, [path.join(root, 'a.ts')]);
    assert.deepEqual(first.groups.map((group) => group.group).sort(), ['commands', 'reads', 'skills']);
    assert.equal(first.groups.find((group) => group.group === 'reads')?.tokens, 40);
    assert.equal(second.durationMs, 2000);
  });

  it('lists recent chats, opens the chosen one and reports a missing folder', async () => {
    assert.equal((await readTelemetry(undefined)).available, false);
    assert.equal(transcriptFolder(undefined), undefined);
    assert.equal(transcriptFolder(path.join('/s', 'frontier')), path.join('/s', 'GitHub.copilot-chat', 'transcripts'));
    const root = tempRoot();
    const older = writeTranscript(root, 'older', root);
    writeTranscript(root, 'newer', root);
    fs.utimesSync(older, new Date('2026-01-01T00:00:00Z'), new Date('2026-01-01T00:00:00Z'));
    const latest = await readTelemetry(root);
    assert.deepEqual(latest.sessions.map((session) => session.id), ['newer', 'older']);
    assert.equal(latest.sessionId, 'newer');
    assert.equal(latest.sessions[0].title, 'Build the telemetry page');
    assert.equal((await readTelemetry(root, 'older')).sessionId, 'older');
  });
});

describe('Mission Control code graph', () => {
  it('finds nodes outside the drawn hubs and follows their incoming and outgoing links', () => {
    const root = tempRoot();
    const graph = { nodes: [{ id: 'core' }, { id: 'leaf', file: 'src/entry.ts' }, { id: 'other' }],
      links: [{ source: 'core', target: 'leaf', relation: 'calls' }, { source: 'other', target: 'core' }] };
    assert.equal(summarizeGraph(graph, root, 1).shown[0].id, 'core');
    const match = summarizeGraph(graph, root, 1, { query: 'ENTRY' });
    assert.equal(match.shown[0].id, 'leaf');
    const focused = summarizeGraph(graph, root, 3, { focus: 'core', query: 'entry' });
    assert.deepEqual(focused.shown.map(node => node.id), ['core', 'leaf', 'other']);
    assert.equal(focused.edges[0].relation, 'calls');
    assert.equal(summarizeGraph(graph, root, 2, { query: 'absent' }).matches, 0);
  });

  it('keeps the best-connected nodes, drops self-links and files outside the workspace', () => {
    const root = tempRoot();
    const graph = { nodes: [{ id: 'a', label: 'A', source_file: 'src/views/a.ts' }, { id: 'b', label: 'B', source_file: path.join(root, 'b.ts'), community: 2 },
      { id: 'c', name: 'C', file: '../outside.ts' }],
    links: [{ source: 'a', target: 'b' }, { source: 0, target: 2 }, { source: 'a', target: 'a' }] };
    const summary = summarizeGraph(graph, root, 2);
    assert.deepEqual([summary.nodes, summary.links], [3, 2]);
    assert.deepEqual(summary.shown.map((node) => [node.id, node.degree]), [['a', 2], ['b', 1]]);
    assert.deepEqual(summary.shown.map((node) => node.group), ['src/views', 'community 2']);
    assert.equal(summary.shown[1].file, 'b.ts');
    assert.deepEqual(summary.edges, [{ source: 'a', target: 'b' }]);
    assert.equal(summarizeGraph({ nodes: [{ id: 'c', file: '../outside.ts' }] }, root).shown[0].file, undefined);
    const numeric = summarizeGraph({ nodes: [{ id: 2 }, { id: 0 }, { id: 1 }], links: [{ source: 0, target: 1 }] }, root);
    assert.deepEqual(numeric.shown.map((node) => [node.id, node.degree]), [['0', 1], ['1', 1], ['2', 0]]);
  });

  it('reports a missing or unreadable graph and finds graphify on PATH', () => {
    const root = tempRoot();
    assert.equal(readGraph(root, false).built, false);
    fs.mkdirSync(path.join(root, '.frontier', 'state', 'graph'), { recursive: true });
    fs.writeFileSync(path.join(root, '.frontier', 'state', 'graph', 'graph.json'), '{oops', 'utf8');
    assert.match(String(readGraph(root, true).error), /cannot be read/);
    fs.writeFileSync(path.join(root, '.frontier', 'state', 'graph', 'graph.json'), '{"edges":[]}', 'utf8');
    assert.match(String(readGraph(root, true).error), /no nodes list/);
    const bin = tempRoot();
    fs.writeFileSync(path.join(bin, process.platform === 'win32' ? 'graphify.exe' : 'graphify'), '', 'utf8');
    assert.ok(findGraphify({ PATH: bin }));
    assert.equal(findGraphify({ PATH: '', HOME: root, USERPROFILE: root }), undefined);
  });

  it('finds uv-managed graphify outside the extension startup PATH', () => {
    const root = tempRoot();
    const bin = path.join(root, '.local', 'bin');
    fs.mkdirSync(bin, { recursive: true });
    const file = path.join(bin, process.platform === 'win32' ? 'graphify.exe' : 'graphify');
    fs.writeFileSync(file, '');
    assert.equal(findGraphify({ PATH: '', HOME: root, USERPROFILE: root }), file);
    assert.equal(findGraphify({ PATH: '', HOME: tempRoot(), USERPROFILE: tempRoot(), UV_TOOL_BIN_DIR: bin }), file);
    fs.unlinkSync(file);
    fs.mkdirSync(file);
    assert.equal(findGraphify({ PATH: '', HOME: root, USERPROFILE: root }), undefined);
  });
});

describe('Mission Control packs', () => {
  it('parses plugin lists and requires an id and a content hash before install', () => {
    assert.deepEqual(parsePluginList(''), []);
    const one = parsePluginList('{"name":"oracle","version":"1.0.0","enabled":false,"agents":["dba"],"skills":[1]}');
    assert.deepEqual([one.length, one[0].enabled, one[0].agents.length, one[0].skills.length], [1, false, 1, 0]);
    assert.equal(parsePluginList('[{"name":"a"},{"name":"b"},{"id":"no-name"}]').length, 2);
    const sha256 = 'a'.repeat(64);
    const review = parsePluginReview(JSON.stringify({ id: 'oracle', version: '1.0.0', publisher: 'contoso', sha256, tools: ['a', 'b'], newTools: ['b'], verifiedByIndex: false }));
    assert.deepEqual([review.sha256, review.publisher, review.newTools, review.verifiedByIndex, review.needsConfirmation], [sha256, 'contoso', ['b'], false, true]);
    assert.throws(() => parsePluginReview('{"id":"oracle"}'), /no id or content hash/);
    assert.equal(isUnchangedInstall('{"installed":false,"unchanged":true,"id":"oracle"}'), true);
    assert.equal(isUnchangedInstall('{"installed":true,"id":"oracle"}'), false);
  });

  it('finds example plugins that carry a manifest', () => {
    const root = tempRoot();
    fs.mkdirSync(path.join(root, 'examples', 'plugins', 'demo'), { recursive: true });
    fs.mkdirSync(path.join(root, 'examples', 'plugins', 'empty'), { recursive: true });
    fs.writeFileSync(path.join(root, 'examples', 'plugins', 'demo', 'frontier-plugin.json'), '{"description":"Demo pack"}', 'utf8');
    assert.deepEqual(findExamplePlugins(root).map((example) => [example.name, example.description]), [['demo', 'Demo pack']]);
  });
});

describe('Mission Control insight actions', () => {
  let sandbox: sinon.SinonSandbox;
  beforeEach(() => { sandbox = sinon.createSandbox(); });
  afterEach(() => { sandbox.restore(); });
  it('opens graph and telemetry files listed in the model only', () => {
    const graphFile = path.join('/w', '.frontier', 'state', 'graph', 'graph.json');
    const model = buildMissionControlModel({ availability: 'ready', workspace: { name: 'w', root: '/w' }, issues: [], setup: [], now: new Date(),
      graph: { installed: true, built: true, nodes: 1, links: 0, shown: [{ id: 'a', label: 'A', file: 'src/a.ts', group: 'src', degree: 0 }], edges: [], groups: [], graphFile },
      telemetry: { available: true, sessions: [], requests: [{ index: 1, at: '', prompt: '', durationMs: 0, turns: 0, toolCalls: 0, failures: 0, promptTokens: 0, replyTokens: 0,
        groups: [], filesRead: ['/w/src/x.ts'], skills: [] }], skippedLines: 0 } });
    const files = collectOpenableFiles(model);
    assert.equal(files.get('src/a.ts'), path.resolve('/w', 'src/a.ts'));
    assert.equal(files.get('/w/src/x.ts'), '/w/src/x.ts');
    assert.equal(files.get(graphFile), graphFile);
    assert.equal(files.has('src/other.ts'), false);
  });

  it('refuses graph nodes outside the workspace and transcript paths that are relative or UNC', () => {
    const node = (file: string) => ({ id: file, label: file, file, group: 'src', degree: 0 });
    const model = buildMissionControlModel({ availability: 'ready', workspace: { name: 'w', root: '/w' }, issues: [], setup: [], now: new Date(),
      graph: { installed: true, built: false, nodes: 3, links: 0, shown: [node('../outside.ts'), node('/elsewhere/b.ts'), node('/w/src/c.ts')], edges: [], groups: [],
        graphFile: '/w/.frontier/state/graph/graph.json' },
      telemetry: { available: true, sessions: [], requests: [{ index: 1, at: '', prompt: '', durationMs: 0, turns: 0, toolCalls: 0, failures: 0, promptTokens: 0, replyTokens: 0,
        groups: [], filesRead: ['src/relative.ts', '\\\\server\\share\\x.ts', '//server/share/y.ts', '/w/src/x.ts'], skills: [] }], skippedLines: 0 } });
    const files = collectOpenableFiles(model);
    assert.deepEqual([...files.keys()].sort(), ['/w/src/c.ts', '/w/src/x.ts']);
    assert.equal(files.get('/w/src/c.ts'), path.resolve('/w', '/w/src/c.ts'));
  });

  it('ignores plugin actions and chat selections that are not in the model', async () => {
    const calls: string[] = [];
    const context = { workspaceRoot: tempRoot(), extensionContext: { extensionUri: vscode.Uri.file(os.tmpdir()) }, githubConnected: false, adoConnected: false,
      getPendingClarification: async () => undefined, hasCliRuntime: () => true, getCliCommand: () => '/ext/frontier.ps1',
      runCli: async (command: string, args: string[]) => {
       calls.push([command, ...args].join(' '));
       return command === 'task' ? '{"ok":true,"tasks":[]}' : command === 'loop' ? '{"active":false}' : '[]';
      } } as any;
    const provider = new MissionControlProvider(context);
    let handler: (message: unknown) => void = () => undefined;
    const webview = { cspSource: 'x', asWebviewUri: (uri: vscode.Uri) => uri, postMessage: async () => true, options: {}, html: '',
      onDidReceiveMessage: (listener: (message: unknown) => void) => { handler = listener; return { dispose: () => undefined }; } };
    sandbox.stub(vscode.window, 'createWebviewPanel').returns({ webview, onDidDispose: () => ({ dispose: () => undefined }) } as any);
    provider.openDashboard();
    handler({ type: 'ready', page: 'overview' });
    for (let wait = 0; wait < 100 && !calls.some((call) => call.startsWith('loop status')); wait++) {await new Promise((resolve) => setTimeout(resolve, 5));}
    await new Promise((resolve) => setTimeout(resolve, 5));
    handler({ type: 'pluginAction', name: 'oracle', action: 'uninstall' });
    handler({ type: 'pluginInstall', from: 'example', path: '/elsewhere/plugin' });
    handler({ type: 'selectSession', id: '../../etc' });
    await new Promise((resolve) => setTimeout(resolve, 0));
    assert.deepEqual(calls.filter((call) => call.startsWith('plugin')), []);
  });
});
