#!/usr/bin/env node
'use strict';

const assert = require('assert');
const { execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { renderInventory, indexNotices, decodeEntries, main, GIT_PREFIX, GIT_OPTIONS } = require('../../scripts/meta-harness-inventory');

const cli = path.join(__dirname, '..', '..', 'scripts', 'meta-harness-inventory.js');
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-inventory-'));
const repo = path.join(temp, 'upstream.git');

function git(args, input, dir = repo) {
  return execFileSync('git', ['-C', dir, ...args], { input, encoding: 'utf8' }).trim();
}

function blob(content, dir) {
  return git(['hash-object', '-w', '--stdin'], content, dir);
}

function mktree(entries, dir) {
  const lines = entries.map(([mode, type, oid, name]) => Buffer.concat([Buffer.from(`${mode} ${type} ${oid}\t`), Buffer.from(name), Buffer.from('\n')]));
  return git(['mktree'], Buffer.concat(lines), dir);
}

function commit(tree, dir) {
  return git(['-c', 'user.name=f', '-c', 'user.email=f@localhost', 'commit-tree', '--no-gpg-sign', '-m', 'f', tree], undefined, dir);
}

// Values are file text or an explicit [mode, type, oid] tree entry; null-prototype nodes keep '__proto__' an ordinary name.
function commitFiles(files) {
  const root = Object.create(null);
  for (const [file, value] of Object.entries(files)) {
    const parts = file.split('/');
    let node = root;
    for (const part of parts.slice(0, -1)) node = node[part] ??= Object.create(null);
    node[parts.at(-1)] = Array.isArray(value) ? value : ['100644', 'blob', blob(value)];
  }
  const write = (node) => mktree(Object.entries(node).map(([name, value]) => (Array.isArray(value) ? [...value, name] : ['040000', 'tree', write(value), name])));
  return commit(write(root));
}

try {
  execFileSync('git', ['init', '--bare', '-q', repo]);

  const happy = commitFiles({ 'README.md': 'readme\n', 'tools/plugins/x.py': ['100755', 'blob', blob('x\n')] });
  const text = renderInventory(repo, happy);
  const inventory = JSON.parse(text);
  assert.deepStrictEqual(inventory.assets, [
    ['README.md', blob('readme\n'), '100644', 'reference'],
    ['tools/plugins/x.py', blob('x\n'), '100755', 'plugin-manager'],
  ]);
  assert.strictEqual(inventory.commit, happy);
  assert.strictEqual(inventory.assetCount, 2);
  assert.strictEqual(inventory.permission, 'Concept comparison only; file-level redistribution not cleared.');
  const dispositions = ['Retain', 'Extend', 'Adapt', 'Research', 'Exclude', 'Compare', 'Reference'];
  for (const [key, { disposition, destination, concepts }] of Object.entries(inventory.categories)) {
    assert.ok(dispositions.includes(disposition), `${key} has a disposition outside the Legend`);
    assert.strictEqual(destination === null, disposition === 'Exclude', `${key} needs a null destination exactly when excluded`);
    assert.ok(concepts.length, `${key} lists no concept`);
  }
  const conceptIds = Array.from({ length: 41 }, (_, index) => `C${String(index + 1).padStart(2, '0')}`);
  const covered = new Set(Object.values(inventory.categories).flatMap(({ concepts }) => concepts));
  assert.deepStrictEqual([...covered].sort(), conceptIds);
  console.log('[PASS] Rows are [path, blob, mode, category]; categories use Legend dispositions, each lists a concept, and together they cover exactly C01-C41');

  const unmapped = commitFiles({ 'README.md': 'readme\n', 'zzz-unmapped/file.txt': 'z\n' });
  assert.throws(() => renderInventory(repo, unmapped), /Unmapped upstream path: "zzz-unmapped\/file\.txt"/);
  const mixed = ['tools/skills/new.py', 'tools/observe/new.py', 'hooks/new_hook.py', 'hooks/loop_guardXpy', '.github/agents/new.agent.md',
    'extension/agents/new.agent.md'];
  for (const name of mixed) {
    assert.throws(() => renderInventory(repo, commitFiles({ [name]: 'n\n' })), { message: `Unmapped upstream path: ${JSON.stringify(name)}` });
  }
  console.log('[PASS] An unmapped path, including a new file in tools/skills, tools/observe, hooks or an agent folder, fails closed and names the path');

  const routed = commitFiles({
    '.github/agents/minimal.agent.md': 'm\n', 'extension/agents/lite.agent.md': 'l\n', 'extension/agents/research-single.agent.md': 'r\n',
    'hooks/loop_guard.py': 'g\n', 'skills/categories.json': '{}\n', 'skills/registry.json': '{}\n', 'tests/test_extension.py': 't\n',
    'tools/observe/otel_prune.py': 'p\n', 'tools/observe/otel_trim.py': 'o\n',
  });
  assert.deepStrictEqual(JSON.parse(renderInventory(repo, routed)).assets.map(([name, , , category]) => [name, category]), [
    ['.github/agents/minimal.agent.md', 'benchmark-agents'], ['extension/agents/lite.agent.md', 'agents'],
    ['extension/agents/research-single.agent.md', 'benchmark-agents'], ['hooks/loop_guard.py', 'policy'],
    ['skills/categories.json', 'skill-selection'], ['skills/registry.json', 'skill-registry'], ['tests/test_extension.py', 'plugin-checks'],
    ['tools/observe/otel_prune.py', 'benchmark-research'], ['tools/observe/otel_trim.py', 'observation'],
  ]);
  console.log('[PASS] Benchmark and listed agents, listed hooks, the skill registry, skill categories, test_extension.py and observe tools route to their categories');

  const committed = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', 'docs', 'execution', 'plans', 'meta-harness-inventory.json'), 'utf8'));
  assert.deepStrictEqual(committed.categories, inventory.categories, 'Committed inventory categories are stale; delete and regenerate it');
  assert.ok(committed.assets.every(([, , , category]) => Object.hasOwn(inventory.categories, category)));
  console.log('[PASS] The committed inventory carries the current category rules, and every committed row names an existing category');

  const symlink = commitFiles({ 'README.md': 'readme\n', 'docs/link.md': ['120000', 'blob', blob('../README.md')] });
  assert.throws(() => renderInventory(repo, symlink), /Unsupported blob entry with mode 120000: "docs\/link\.md"/);
  const gitlink = commitFiles({ 'README.md': 'readme\n', 'docs/vendor': ['160000', 'commit', 'a'.repeat(40)] });
  assert.throws(() => renderInventory(repo, gitlink), /Unsupported commit entry with mode 160000: "docs\/vendor"/);
  console.log('[PASS] Symlink (120000) and gitlink (160000) entries fail closed with mode and path');

  assert.throws(() => renderInventory(repo, commit(mktree([]))), /Empty or incomplete upstream tree/);
  const sha256 = path.join(temp, 'sha256.git');
  execFileSync('git', ['init', '--bare', '-q', '--object-format=sha256', sha256]);
  const sha256Commit = commit(mktree([['100644', 'blob', blob('readme\n', sha256), 'README.md']], sha256), sha256);
  assert.throws(() => renderInventory(sha256, sha256Commit), /Malformed tree entry 0: /);
  console.log('[PASS] An empty tree and a SHA-256 tree entry (64-hex object ID) fail closed');

  const entry = `100644 blob ${'a'.repeat(40)}\tREADME.md`;
  assert.deepStrictEqual(decodeEntries(Buffer.from(`${entry}\0`)), [entry]);
  for (const bytes of [Buffer.alloc(0), Buffer.from(entry), Buffer.from(`${entry}\0${entry}`)]) {
    assert.throws(() => decodeEntries(bytes), { message: 'Empty or incomplete upstream tree' });
  }
  console.log('[PASS] decodeEntries splits NUL-terminated entries and rejects empty output, a missing terminator and trailing bytes');

  assert.deepStrictEqual(GIT_PREFIX, ['--no-lazy-fetch', '--no-replace-objects']);
  assert.deepStrictEqual(GIT_OPTIONS, { stdio: ['ignore', 'pipe', 'pipe'], timeout: 60000, maxBuffer: 64 * 1024 * 1024 });
  console.log('[PASS] The shared git prefix disables lazy fetch and replace objects; git options cap time at 60 s and output at 64 MiB');

  const existing = path.join(temp, 'existing.json');
  fs.writeFileSync(existing, 'existing\n');
  assert.throws(() => main(['--create', repo], existing, happy), { code: 'EEXIST' });
  assert.strictEqual(fs.readFileSync(existing, 'utf8'), 'existing\n');
  console.log('[PASS] --create refuses to overwrite an existing manifest and leaves it unchanged');

  const manifest = path.join(temp, 'inventory.json');
  const verify = () => main(['--verify', repo], manifest, happy);
  main(['--create', repo], manifest, happy);
  assert.strictEqual(fs.readFileSync(manifest, 'utf8'), text);
  verify();
  fs.writeFileSync(manifest, text.replace(/\n/g, '\r\n'));
  verify();
  const lines = text.split('\n');
  const countLine = lines.indexOf('  "assetCount": 2,') + 1;
  assert.ok(countLine > 0);
  fs.writeFileSync(manifest, text.replace('"assetCount": 2', '"assetCount": 3'));
  const drift = `at line ${countLine} col 17: expected ${JSON.stringify('  "assetCount": 2,')}, actual ${JSON.stringify('  "assetCount": 3,')}`;
  assert.throws(verify, (error) => error.message.endsWith(drift));
  const longLine = lines.findIndex((line) => line.length > 200);
  assert.ok(longLine > 0 && lines[longLine][180] !== '~');
  const changed = `${lines[longLine].slice(0, 180)}~${lines[longLine].slice(181)}`;
  fs.writeFileSync(manifest, lines.map((line, index) => (index === longLine ? changed : line)).join('\n'));
  const around = (line) => JSON.stringify(line.slice(140, 260));
  const late = `at line ${longLine + 1} col 181: expected ${around(lines[longLine])}, actual ${around(changed)}`;
  assert.throws(verify, (error) => error.message.endsWith(late));
  fs.writeFileSync(manifest, `\ufeff${text}`);
  assert.throws(verify, (error) => error.message.endsWith('at line 1 col 1: expected "{", actual "\\ufeff{"'));
  fs.writeFileSync(manifest, lines.slice(0, -3).join('\n'));
  assert.throws(verify, (error) => error.message.endsWith(`at line ${lines.length - 2} col 1: expected "  ]", actual end of file`));
  console.log('[PASS] --verify accepts identical and CRLF copies and names the first drifted line and column, windowed past column 120 or at end of file');

  const unicode = commitFiles({ 'docs/caf\u00e9.md': 'c\n', 'docs/\u{1F600}.md': 'e\n' });
  const escaped = renderInventory(repo, unicode);
  assert.match(escaped, /^[\x00-\x7f]*$/);
  assert.ok(escaped.includes('"docs/caf\\u00e9.md"') && escaped.includes('"docs/\\ud83d\\ude00.md"'));
  assert.deepStrictEqual(JSON.parse(escaped).assets.map(([name]) => name), ['docs/caf\u00e9.md', 'docs/\u{1F600}.md']);
  console.log('[PASS] Non-ASCII and astral paths escape to \\u sequences and round-trip through JSON.parse');

  const badName = Buffer.from([0x62, 0x61, 0x64, 0xff]);
  const invalid = commit(mktree([['100644', 'blob', blob('readme\n'), 'README.md'], ['100644', 'blob', blob('b\n'), badName]]));
  assert.throws(() => renderInventory(repo, invalid), /Invalid UTF-8 in tree entry 1$/);
  console.log('[PASS] Invalid UTF-8 path bytes fail closed by entry index');

  const notices = commitFiles({ 'docs/constructor/LICENSE': 'l\n', 'docs/__proto__/NOTICE': 'n\n', 'docs/guide.md': 'g\n' });
  assert.deepStrictEqual(Object.entries(JSON.parse(renderInventory(repo, notices)).noticeFilesByDirectory),
    [['docs/__proto__', ['docs/__proto__/NOTICE']], ['docs/constructor', ['docs/constructor/LICENSE']]]);
  const topLevel = JSON.parse(JSON.stringify(indexNotices(['constructor/LICENSE', '__proto__/NOTICE', 'README.md'])));
  assert.deepStrictEqual(Object.entries(topLevel), [['constructor', ['constructor/LICENSE']], ['__proto__', ['__proto__/NOTICE']]]);
  console.log('[PASS] The notice index lists LICENSE/NOTICE files by directory, including Object.prototype member names');

  const licensed = commitFiles({ 'extension/package.json': '{"license":"UNLICENSED"}\n', 'plugins/demo/plugin.json': '{"name":"demo"}\n' });
  assert.deepStrictEqual(JSON.parse(renderInventory(repo, licensed)).licenseDeclarations, [['extension/package.json', 'UNLICENSED']]);
  const structured = commitFiles({ 'examples/plugins/demo/hve-plugin.json': '\ufeff{"license":{"type":"MIT"}}\n' });
  assert.deepStrictEqual(JSON.parse(renderInventory(repo, structured)).licenseDeclarations,
    [['examples/plugins/demo/hve-plugin.json', '{"type":"MIT"}']]);
  assert.throws(() => renderInventory(repo, commitFiles({ 'extension/package.json': '{"license":\n' })),
    { message: 'Invalid JSON in license-bearing manifest: "extension/package.json"' });
  const several = commitFiles({
    'docs/a/package.json': '{"license":"MIT"}\n', 'docs/b/plugin.json': 'null\n', 'docs/c/hve-plugin.json': '[]\n', 'docs/d/package.json': '{"license":"ISC"}\n',
  });
  assert.deepStrictEqual(JSON.parse(renderInventory(repo, several)).licenseDeclarations, [['docs/a/package.json', 'MIT'], ['docs/d/package.json', 'ISC']]);
  console.log('[PASS] licenseDeclarations records top-level license fields of package/plugin manifests in path order, after a BOM; null and array manifests declare none; invalid JSON fails closed');

  const original = commitFiles({ 'extension/package.json': '{"license":"UNLICENSED"}\n' });
  const swapped = commitFiles({ 'extension/package.json': '{"license":"MIT"}\n' });
  const originalBlob = git(['rev-parse', `${original}:extension/package.json`]);
  const originalTree = git(['rev-parse', `${original}^{tree}`]);
  git(['replace', originalBlob, git(['rev-parse', `${swapped}:extension/package.json`])]);
  git(['replace', originalTree, git(['rev-parse', `${swapped}^{tree}`])]);
  assert.strictEqual(JSON.parse(git(['cat-file', 'blob', originalBlob])).license, 'MIT', 'fixture replacement is active for plain git');
  const pinned = JSON.parse(renderInventory(repo, original));
  assert.deepStrictEqual(pinned.assets, [['extension/package.json', originalBlob, '100644', 'packaging']]);
  assert.deepStrictEqual(pinned.licenseDeclarations, [['extension/package.json', 'UNLICENSED']]);
  git(['replace', '-d', originalBlob, originalTree]);
  console.log('[PASS] Replace refs cannot change the listed tree or the license blob: both git calls use the shared prefix');

  const cafe = path.join(temp, 'caf\u00e9');
  for (const [args, mention] of [[['--verify'], ''], [['--verify', repo], ''], [['--verify', cafe], 'caf\\u00e9']]) {
    assert.throws(() => execFileSync(process.execPath, [cli, ...args], { encoding: 'utf8', stdio: 'pipe' }),
      (error) => error.status === 1 && error.stdout === '' && /^\[FAIL\] [\x20-\x7e]+\n$/.test(error.stderr) && error.stderr.includes(mention));
  }
  console.log('[PASS] CLI usage and git failures print one ASCII [FAIL] line and exit 1');
} finally {
  fs.rmSync(temp, { recursive: true, force: true });
}
