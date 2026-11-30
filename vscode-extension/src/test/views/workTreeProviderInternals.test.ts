/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and FrontierContext mocks. */
import { strict as assert } from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import {
  buildActionChildren,
  buildActiveAgentChildren,
  buildActiveThreadChildren,
  buildIssueChildren,
  buildPendingClarificationItem,
  buildWorkflowGuidanceChildren,
  formatTimestamp,
  getLocalIssues,
  normalizeIssues,
  readJsonFile,
} from '../../views/workTreeProviderInternals';

describe('workTreeProviderInternals', () => {
  let tempRoot: string;

  beforeEach(() => {
    tempRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-worktree-'));
  });

  afterEach(() => {
    fs.rmSync(tempRoot, { recursive: true, force: true });
  });

  it('reads JSON files when they exist and returns undefined for missing or invalid files', () => {
    const validPath = path.join(tempRoot, 'valid.json');
    const invalidPath = path.join(tempRoot, 'invalid.json');
    fs.writeFileSync(validPath, JSON.stringify({ title: 'ok' }), 'utf-8');
    fs.writeFileSync(invalidPath, '{not json', 'utf-8');

    assert.deepEqual(readJsonFile<{ title: string }>(validPath), { title: 'ok' });
    assert.equal(readJsonFile(path.join(tempRoot, 'missing.json')), undefined);
    assert.equal(readJsonFile(invalidPath), undefined);
  });

  it('formats timestamps and preserves invalid values', () => {
    assert.equal(formatTimestamp(undefined), undefined);
    assert.equal(formatTimestamp(null), undefined);
    assert.equal(formatTimestamp('not-a-date'), 'not-a-date');
    assert.ok(formatTimestamp('2026-03-24T10:00:00Z'));
  });

  it('loads and sorts local issues while skipping invalid records', () => {
    const issuesDir = path.join(tempRoot, '.frontier', 'issues');
    fs.mkdirSync(issuesDir, { recursive: true });
    fs.writeFileSync(path.join(issuesDir, '2.json'), JSON.stringify({ number: 2, title: 'Second' }), 'utf-8');
    fs.writeFileSync(path.join(issuesDir, '1.json'), JSON.stringify({ number: 1, title: 'First' }), 'utf-8');
    fs.writeFileSync(path.join(issuesDir, 'broken.json'), '{oops', 'utf-8');

    const issues = getLocalIssues(tempRoot);

    assert.deepEqual(issues.map((issue) => issue.number), [1, 2]);
  });

  it('normalizes issue arrays from provider and local sources', () => {
    const issues = normalizeIssues([
      { number: 2, title: 'Second', state: 'open' },
      { number: 1, title: 'First', state: 'closed' },
      null,
      { number: 'bad' },
    ]);

    assert.deepEqual(issues.map((issue) => issue.number), [1, 2]);
  });

  it('builds the pending clarification row with and without a pending request', () => {
    const withPending = buildPendingClarificationItem({ agentName: 'Engineer' });
    const planApproval = buildPendingClarificationItem({ agentName: 'Architect', interaction: { kind: 'plan' } });
    const withoutPending = buildPendingClarificationItem(undefined);

    assert.equal(withPending.label, 'Pending clarification');
    assert.equal(withPending.description, 'Engineer');
    assert.equal(planApproval.label, 'Pending plan approval');
    assert.equal(withoutPending.label, 'Pending clarification');
    assert.equal(withoutPending.description, 'none');
  });

  it('builds active thread children for missing and populated active threads', () => {
    const emptyChildren = buildActiveThreadChildren(tempRoot, undefined, undefined);
    assert.equal(emptyChildren.length, 1);
    assert.equal(emptyChildren[0].label, 'No active harness thread.');

    const populatedChildren = buildActiveThreadChildren(
      tempRoot,
      {
        title: 'Implement feature',
        taskType: 'story',
        status: 'active',
        issueNumber: 42,
        updatedAt: '2026-03-24T10:00:00Z',
        planPath: 'docs/execution/plans/EXEC-PLAN-42.md',
      },
      3,
    );

    assert.ok(populatedChildren.some((item) => item.label === 'Open execution plan'));
    assert.ok(populatedChildren.some((item) => item.label === 'Open linked issue'));
    assert.ok(populatedChildren.some((item) => item.label === 'Check linked issue dependencies'));
    assert.equal(populatedChildren[2].description, '3');
  });

  it('builds active agent children for empty and populated agent lists', () => {
    const emptyChildren = buildActiveAgentChildren([]);
    assert.equal(emptyChildren.length, 1);
    assert.equal(emptyChildren[0].label, 'No agents are actively working.');

    const populatedChildren = buildActiveAgentChildren([
      ['engineer', { status: 'working', issue: 42 }],
      ['reviewer', { status: 'idle' }],
    ]);

    assert.equal(populatedChildren.length, 2);
    assert.equal(populatedChildren[0].command?.command, 'frontier.showIssue');
    assert.equal(populatedChildren[1].command?.command, 'frontier.showStatus');
  });

  it('builds issue children and caps the list to five items', () => {
    const emptyChildren = buildIssueChildren([]);
    assert.equal(emptyChildren.length, 1);
    assert.equal(emptyChildren[0].label, 'No open issues found.');

    const issueChildren = buildIssueChildren([
      { number: 1, title: 'One', status: 'Backlog' },
      { number: 2, title: 'Two', status: 'Backlog' },
      { number: 3, title: 'Three', status: 'Backlog' },
      { number: 4, title: 'Four', status: 'Backlog' },
      { number: 5, title: 'Five', status: 'Backlog' },
      { number: 6, title: 'Six', status: 'Backlog' },
    ]);

    assert.equal(issueChildren.length, 5);
    assert.ok(String(issueChildren[0].label).includes('#1 One'));
  });

  it('builds the static action children list', () => {
    const children = buildActionChildren();

    assert.ok(children.some((item) => item.label === 'Brainstorm'));
    assert.ok(children.some((item) => item.label === 'Generate digest'));
  });

  it('builds workflow guidance children for missing and populated snapshots', () => {
    const emptyChildren = buildWorkflowGuidanceChildren(undefined);
    assert.equal(emptyChildren.length, 1);
    assert.equal(emptyChildren[0].label, 'Open a workspace folder to resolve workflow guidance.');

    const populatedChildren = buildWorkflowGuidanceChildren({
      currentCheckpoint: 'Plan',
      rationale: 'A plan exists but review evidence is missing.',
      recommendedAction: 'Kick off review',
      recommendedCommand: 'frontier.kickoffReview',
      recommendedCommandTitle: 'Kick Off Review',
      activeContractPath: 'docs/execution/contracts/CONTRACT-253-runtime.md',
      activeContractStatus: 'Blocked',
      activeContractNextAction: 'Resolve the active slice blocker',
      activeContractFindingCount: 1,
      activeContractFindingSummary: 'high: Run the runtime proof step',
      planDeepening: { allowed: true },
      reviewKickoff: { allowed: true },
      blockers: ['Waiting on review evidence'],
    } as any);

    assert.equal(populatedChildren[0].label, 'Kick off review');
    assert.ok(populatedChildren.some((item) => item.label === 'Deepen plan'));
    assert.ok(populatedChildren.some((item) => item.label === 'Kick off review'));
    assert.ok(populatedChildren.some((item) => item.label === 'Active contract'));
    assert.ok(populatedChildren.some((item) => item.label === 'Slice next action'));
    assert.ok(populatedChildren.some((item) => item.label === 'Slice findings'));
    assert.ok(populatedChildren.some((item) => item.label === 'Blocker'));
  });
});