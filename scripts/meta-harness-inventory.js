'use strict';

const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');

const PINNED_COMMIT = 'e11ce15526eca1d17e60c1ad10937ae9659d0dc3';
const DEFAULT_MANIFEST = path.join(__dirname, '../docs/execution/plans/meta-harness-inventory.json');
const GIT_PREFIX = ['--no-lazy-fetch', '--no-replace-objects'];
const GIT_OPTIONS = { stdio: ['ignore', 'pipe', 'pipe'], timeout: 60000, maxBuffer: 64 * 1024 * 1024 };
const utf8 = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
const workflowSkillConcepts = ['C09', 'C16', 'C18', 'C21', 'C22', 'C24', 'C26', 'C27', 'C31', 'C33', 'C39'];
const checkConcepts = ['C02', 'C03', 'C04', 'C05', 'C06', 'C07', 'C08', 'C09', 'C10', 'C11', 'C12', 'C13', 'C14', 'C15', 'C16', 'C17', 'C18',
  'C19', 'C20', 'C21', 'C22', 'C23', 'C24', 'C25', 'C26', 'C27', 'C28', 'C29', 'C31', 'C32', 'C33', 'C35', 'C36', 'C37', 'C38', 'C40', 'C41'];
const referenceConcepts = ['C01', 'C02', 'C03', 'C04', 'C05', 'C06', 'C07', 'C08', 'C13', 'C16', 'C19', 'C20', 'C21', 'C22', 'C24', 'C28',
  'C29', 'C30', 'C31', 'C32', 'C33', 'C34', 'C35', 'C37', 'C39', 'C41'];
const policyHooks = ['brand.py', 'budget.py', 'compaction.py', 'error_guard.py', 'flow_guard.py', 'graph_refresh.py', 'guard_mode.json',
  'guard_policy.py', 'hve_paths.py', 'loop_guard.py', 'module_guard.py', 'no_fallback.py', 'plan_check.py', 'profile_detector.py',
  'skill_loader.py', 'template_guard.py'];
const extensionAgents = ['architecture-reviewer', 'auto', 'azure-devops', 'code-reviewer', 'collab', 'council', 'creator-flow',
  'creator-github', 'data-scientist', 'db-architect', 'db-engineer', 'devops-engineer', 'engineer', 'evaluation-reviewer', 'flow-architect',
  'flow-designer', 'flow-grower', 'flow-maintainer', 'flow-prototyper', 'flow-sweeper', 'lite', 'product-manager', 'product-reviewer',
  'prototype-creator', 'security-architect', 'security-reviewer', 'skill-evaluator', 'skill-judge', 'skill-worker', 'solution-architect',
  'test-architect', 'test-engineer', 'test-reviewer', 'ui-engineer', 'uplift-judge', 'ux-designer', 'ux-reviewer'];

// Exact paths, so a new file in a directory that mixes research and production assets fails closed.
function exactFiles(directories) {
  const files = Object.entries(directories).flatMap(([directory, names]) => names.map((name) => `${directory}/${name}`));
  const escaped = files.map((file) => file.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'));
  return new RegExp(`^(?:${escaped.join('|')})$`);
}

const rules = [
  ['run-history', /^(?:\.aria\/|feature_list\.json$|progress\.txt$|tracker\.json$)/, 'Exclude', null,
    ['C04', 'C09', 'C10', 'C11', 'C13', 'C14', 'C16', 'C18', 'C21', 'C22', 'C24', 'C28', 'C29', 'C32', 'C33', 'C41'],
    'Upstream workspace state and research run outputs (loop files, map, profile, evaluations, run logs and benchmark-arm outputs), excluded as runtime state and never imported as Frontier evidence; the concepts name the formats these files show.'],
  ['distribution', /^(?:extension\/(?:runtime\/|[^/]+\.vsix$))/, 'Exclude', null, ['C37'],
    'Generated runtime bundle and built VSIX files. At e11ce155, 166 of the 193 extension/runtime files match their root sources, 21 differ (13 docs/wiki pages, 7 templates, 1 example lifecycle) and 6 have no same-path root source but are blob-identical copies of plugins/harness-assist/scripts/ (3 files), skills/authored/NOTICE and skills/imported/agentx/ (LICENSE, NOTICE). Compare a change against its source before excluding it.'],
  ['plugin-schema', /^schemas\/hve-plugin\.schema\.json$/, 'Adapt', 'scripts/plugins.ps1', ['C23']],
  ['plugin-manager', /^(?:tools\/plugins\/|extension\/packs\.js$)/, 'Extend', 'scripts/plugins.ps1', ['C23']],
  ['plugin-rendering', /^extension\/render\.js$/, 'Compare', 'scripts/plugins.ps1', ['C23', 'C37'],
    'Mixed: renders the core agent plugin (C37; compare vscode-extension/scripts/prepare-chat-contributions.js) and each expertise pack as <pack>:<agent> plugins (C23).'],
  ['plugin-example', /^examples\/plugins\//, 'Adapt', 'examples/plugins/', ['C36']],
  ['plugin-workflows', /^plugins\//, 'Adapt', '.github/skills/', workflowSkillConcepts],
  ['plugin-checks', /^tests\/test_(?:plugins|flow_plugin|extension)\.py$/, 'Adapt', 'tests/', ['C07', 'C18', 'C23', 'C37']],
  ['pack-guides', /^(?:docs\/expertise-pack-guides\/|docs\/wiki\/(?:Plugins|Pack-Checklist)\.md$)/, 'Adapt', 'docs/guides/', ['C23', 'C36']],
  ['mission-control', /^extension\/ui\//, 'Extend', 'vscode-extension/src/views/', ['C29', 'C30']],
  ['mission-control-checks', /^(?:tests\/mission-control\/|tests\/test_ui_reviews\.py$)/, 'Adapt', 'vscode-extension/src/test/', ['C08', 'C29', 'C30']],
  ['mission-control-docs', /^docs\/wiki\/Mission-Control\.md$/, 'Adapt', 'docs/guides/', ['C30']],
  ['benchmark-agents', /^(?:\.github|extension)\/agents\/(?:minimal|single|research-minimal|research-single)\.agent\.md$/, 'Research', 'evaluation/', ['C04']],
  ['agents', exactFiles({
    '.github/agents': ['evaluation-reviewer.agent.md', 'flow-maintainer.agent.md'],
    'extension/agents': extensionAgents.map((name) => `${name}.agent.md`),
  }), 'Adapt', '.github/agents/', ['C03', 'C07', 'C20', 'C27', 'C33', 'C35', 'C39'], 'Map these onto existing Frontier roles, not new personas.'],
  ['packaged-skills', /^extension\/skills\//, 'Compare', '.github/skills/', workflowSkillConcepts,
    'Blob-identical packaged copy of plugins/harness-assist/skills; decide each skill once under plugin-workflows.'],
  ['skill-library', /^skills\/(?:authored|admitted|imported)\//, 'Compare', '.github/skills/', ['C19', 'C20', 'C34']],
  ['skill-evaluation', /^(?:skills\/evals\/|tests\/skill_tasks\/|tools\/skills\/(?:eval_skill|micro_eval|evaluate|import_eval)\.py$)/,
    'Research', 'evaluation/skillopt/', ['C20', 'C34'],
    'Upstream paired-evaluation code and task data stay isolated research inputs; Frontier extends the C19/C20 admission gate under skill-admission.'],
  ['skill-admission', /^tools\/skills\/(?:scan|onboard|triage)\.py$/, 'Extend', 'scripts/score-skill.ps1', ['C19', 'C20']],
  ['skill-registry', /^skills\/registry\.json$/, 'Compare', 'scripts/recommend-skills.ps1', ['C19', 'C20', 'C21'],
    'Compare the registry schema only; upstream lift, overhead and run IDs are research results and never become Frontier admission or ranking evidence.'],
  ['skill-selection', /^(?:skills\/categories\.json|tools\/skills\/(?:recommend\.py|context_load\.py|\.gitkeep))$/,
    'Extend', 'scripts/recommend-skills.ps1', ['C19', 'C21', 'C22']],
  ['lifecycle', /^(?:tools\/loop\/|templates\/(?:personas|lifecycles)\/)/, 'Adapt', '.frontier/runtime/guided-interaction.ps1',
    ['C05', 'C06', 'C07', 'C08', 'C09', 'C10', 'C11', 'C21', 'C22', 'C23', 'C28', 'C35']],
  ['templates', /^(?:tools\/templates\/|templates\/deliverables\/)/, 'Extend', 'scripts/templates.ps1', ['C24']],
  ['host-adapters', /^(?:tools\/adapters\/|hooks\/agent_compat\.py$)/, 'Extend', '.frontier/runtime/adapters/', ['C31']],
  ['benchmark-research', /^(?:tools\/observe\/(?:bench|blind|collect|compare|trajectory|otel_prune)|hooks\/metrics)\.py$/, 'Research', 'evaluation/',
    ['C04', 'C29', 'C32', 'C40'],
    'Research arms split from observation; upstream README limits the Copilot telemetry export to research metrics, and otel_prune.py archives collected benchmark-run OTel records through hooks/metrics.py. Build the C29 usage adapter and C40 retention (P4) natively, not from these files.'],
  ['observation', /^(?:tools\/observe\/(?:provenance\.py|otel_trim\.py|\.gitkeep)|hooks\/(?:agent_ledger|interventions)\.py)$/,
    'Extend', 'scripts/provenance.ps1', ['C13', 'C15', 'C28', 'C29', 'C40', 'C41']],
  ['policy', exactFiles({ hooks: policyHooks }), 'Adapt', '.frontier/runtime/hooks/',
    ['C02', 'C07', 'C08', 'C09', 'C11', 'C12', 'C13', 'C14', 'C16', 'C17', 'C18', 'C21', 'C24', 'C26', 'C27', 'C41']],
  ['git-choices', /^tools\/git\//, 'Adapt', 'vscode-extension/src/parallel/', ['C27']],
  ['solution-map', /^(?:tools\/map\/|docs\/architecture\/)/, 'Extend', '.frontier/runtime/repository-context.ps1', ['C16']],
  ['prototype', /^tools\/prototype\//, 'Extend', 'docs/ux/', ['C25']],
  ['backlog', /^tools\/backlog\//, 'Adapt', '.frontier/runtime/local-issue-manager.ps1', ['C35']],
  ['evaluation', /^(?:tools\/(?:evaluation|verify)\/|evaluation\/|tests\/prompts\/|research\/)/, 'Research', 'evaluation/', ['C04', 'C32', 'C33'],
    'Output reflection (C33) is Adapt in the plan; the upstream implementation and research data stay research inputs, and Frontier builds C33 on its own rubrics (P5/P7).'],
  ['checks', /^tests\//, 'Compare', 'tests/', checkConcepts,
    'Mixed: suites for many subsystems (loop, skills, hooks, map, metrics, adapters and more); map each file to its subject concept before reuse as a fixture.'],
  ['packaging', /^(?:extension\/(?!agents\/)|init\.sh$)/, 'Compare', 'vscode-extension/', ['C02', 'C23', 'C29', 'C30', 'C31', 'C37', 'C40'],
    'Mixed ownership: extension.js activates the extension, renders and registers the agent plugin, and wires Mission Control (C30), pack commands (C23), host installs (C31) and a research-telemetry switch that writes global Copilot OTel settings recording full chat content (C29/C40; rebuild only as opt-in, minimized telemetry); build.py assembles the VSIX (C37). Split per owner before reuse.'],
  ['reference', /^(?:reference\/|debug\/|docs\/|README\.md$|ARIA_REBRAND_INVENTORY\.md$)/, 'Reference', 'docs/', referenceConcepts,
    'Mixed: wiki pages, design notes, release notes, benchmark prompts and background research; map each file to its subject concept before reuse.'],
  ['configuration', /^(?:\.vscode\/|\.github\/copilot-instructions\.md$|AGENTS\.md$|\.gitattributes$|\.gitignore$|brand\.json$)/, 'Compare', 'docs/BRAND.md', ['C02']],
];

function toAscii(text) {
  return text.replace(/[^\x00-\x7f]/g, (char) => `\\u${char.charCodeAt(0).toString(16).padStart(4, '0')}`);
}

function git(repository, args) {
  try {
    return execFileSync('git', [...GIT_PREFIX, '-C', repository, ...args], GIT_OPTIONS);
  } catch (error) {
    const detail = `${error.stderr || ''}`.trim() || error.message;
    throw new Error(`git ${args[0]} ${args.at(-1)} failed: ${detail.split(/\r?\n/)[0]}`, { cause: error });
  }
}

function decodeEntries(output) {
  const entries = [];
  let start = 0;
  for (let end = output.indexOf(0); end !== -1; end = output.indexOf(0, start)) {
    entries.push(output.subarray(start, end));
    start = end + 1;
  }
  if (start !== output.length || !entries.length) throw new Error('Empty or incomplete upstream tree');
  return entries.map((bytes, index) => {
    try {
      return utf8.decode(bytes);
    } catch (error) {
      throw new Error(`Invalid UTF-8 in tree entry ${index}`, { cause: error });
    }
  });
}

function indexNotices(names) {
  const index = Object.create(null);
  for (const name of names) {
    if (!/^(?:license|notice|copying)(?:\.(?:md|txt))?$/i.test(path.posix.basename(name))) continue;
    (index[path.posix.dirname(name)] ??= []).push(name);
  }
  return index;
}

function declaredLicenses(repository, assets) {
  return assets.filter(([name]) => /^(?:package|plugin|hve-plugin)\.json$/.test(path.posix.basename(name))).flatMap(([name, oid]) => {
    const bytes = git(repository, ['cat-file', 'blob', oid]);
    let manifest;
    try {
      manifest = JSON.parse(utf8.decode(bytes).replace(/^\uFEFF/, ''));
    } catch (error) {
      throw new Error(`Invalid JSON in license-bearing manifest: ${JSON.stringify(name)}`, { cause: error });
    }
    if (!Object.hasOwn(Object(manifest), 'license')) return [];
    return [[name, typeof manifest.license === 'string' ? manifest.license : JSON.stringify(manifest.license)]];
  });
}

function renderInventory(repository, commit = PINNED_COMMIT) {
  const assets = decodeEntries(git(repository, ['ls-tree', '-rz', '--full-tree', commit])).map((entry, index) => {
    const match = /^(\d{6}) ([a-z]+) ([a-f0-9]{40})\t([\s\S]+)$/.exec(entry);
    if (!match) throw new Error(`Malformed tree entry ${index}: ${JSON.stringify(entry.slice(0, 120))}`);
    const [, mode, type, oid, name] = match;
    if (type !== 'blob' || !['100644', '100755'].includes(mode)) {
      throw new Error(`Unsupported ${type} entry with mode ${mode}: ${JSON.stringify(name)}`);
    }
    const rule = rules.find(([, pattern]) => pattern.test(name));
    if (!rule) throw new Error(`Unmapped upstream path: ${JSON.stringify(name)}`);
    return [name, oid, mode, rule[0]];
  });
  const categories = Object.fromEntries(rules.map(([key, , disposition, destination, concepts, note]) =>
    [key, { disposition, destination, concepts, ...(note && { note }) }]));
  const noticeFilesByDirectory = indexNotices(assets.map(([name]) => name));
  const licenseDeclarations = declaredLicenses(repository, assets);
  const metadata = {
    schemaVersion: 1, upstream: 'https://github.com/muralim-ai2/meta_harness', branch: 'main-frontier-hve', commit,
    permission: 'Concept comparison only; file-level redistribution not cleared.',
    hashFormat: 'git-blob-sha1', assetCount: assets.length, categories, noticeFilesByDirectory, licenseDeclarations,
    columns: ['path', 'blob', 'mode', 'category'],
  };
  const header = JSON.stringify(metadata, null, 2).slice(0, -2);
  const rows = assets.map((asset) => `    ${JSON.stringify(asset)}`);
  return toAscii(`${header},\n  "assets": [\n${rows.join(',\n')}\n  ]\n}\n`);
}

function firstDifference(expected, actual) {
  const want = expected.split('\n');
  const got = actual.split('\n');
  let index = 0;
  while (index < want.length && want[index] === got[index]) index += 1;
  const left = want[index] ?? '';
  const right = got[index] ?? '';
  let column = 0;
  while (column < left.length && left[column] === right[column]) column += 1;
  const start = column < 120 ? 0 : column - 40;
  const excerpt = (line) => (line === undefined ? 'end of file' : toAscii(JSON.stringify(line.slice(start, start + 120))));
  return `line ${index + 1} col ${column + 1}: expected ${excerpt(want[index])}, actual ${excerpt(got[index])}`;
}

function main(args, manifestPath = DEFAULT_MANIFEST, commit = PINNED_COMMIT) {
  const [mode, repository] = args;
  if (args.length !== 2 || !['--create', '--verify'].includes(mode)) {
    throw new Error('Usage: node scripts/meta-harness-inventory.js --create|--verify <local-upstream-clone>');
  }
  const expected = renderInventory(repository, commit);
  if (mode === '--create') {
    fs.writeFileSync(manifestPath, expected, { flag: 'wx' });
  } else {
    const actual = fs.readFileSync(manifestPath, 'utf8').replace(/\r\n/g, '\n');
    if (actual !== expected) throw new Error(`Manifest differs from pinned inventory at ${firstDifference(expected, actual)}`);
  }
  process.stdout.write(`[PASS] Inventory ${mode === '--create' ? 'created' : 'verified'}: ${JSON.parse(expected).assetCount} tracked paths at ${commit}\n`);
}

module.exports = { renderInventory, indexNotices, decodeEntries, main, GIT_PREFIX, GIT_OPTIONS };

if (require.main === module) {
  try {
    main(process.argv.slice(2));
  } catch (error) {
    process.stderr.write(`[FAIL] ${toAscii(error.message)}\n`);
    process.exitCode = 1;
  }
}