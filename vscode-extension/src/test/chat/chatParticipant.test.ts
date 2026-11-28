/* eslint-disable @typescript-eslint/no-explicit-any -- Partial VS Code and chat mocks. */
import { strict as assert } from 'assert';
import * as vscode from 'vscode';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as sinon from 'sinon';
import { FrontierContext } from '../../frontierContext';
import { ShellExecutionOptions } from '../../utils/shell';
import { createMockResponseStream } from '../mocks/vscode';
import { matchesInitializeIntent, tryHandleWorkspaceSetupRequest } from '../../chat/requestRouterInternals';
import {
  getFrontierChatFollowups,
  handleFrontierChatRequest as handleRealFrontierChatRequest,
  registerChatParticipant,
  resetChatParticipantStateForTests,
} from '../../chat/chatParticipant';

describe('chatParticipant', () => {
  let tmpDir: string;

  it('does not treat AgentX or HVE names as workspace command aliases', async () => {
    for (const text of ['initialize agentx', 'init agent x', 'agentx: initialize workspace', 'hve: initialize workspace']) {
      assert.equal(matchesInitializeIntent(text), false, text);
    }
    assert.equal(matchesInitializeIntent('frontier: initialize workspace'), true);
    const response = createMockResponseStream();
    assert.equal(await tryHandleWorkspaceSetupRequest('agentx: add plugin', response as unknown as vscode.ChatResponseStream), undefined);
  });

  const handleFrontierChatRequest: typeof handleRealFrontierChatRequest = (request, response, agentx, token) => {
    agentx.ensureWorkspaceReady ??= async (root) => root ?? agentx.workspaceRoot ?? tmpDir;
    agentx.ensureWorkspaceState ??= agentx.ensureWorkspaceReady;
    agentx.forWorkspace ??= () => agentx;
    if (!agentx.workspaceState) {
      Object.defineProperty(agentx, 'workspaceState', {
        value: { withMutation: async <T>(_root: string, action: () => Promise<T>) => action() },
      });
    }
    return handleRealFrontierChatRequest(request, response, agentx, token);
  };

  for (const prompt of ['run engineer test cancellation', 'continue use the existing API', 'use the existing API']) {
    it(`propagates Stop and disposes its subscription for ${prompt}`, async () => {
      const response = createMockResponseStream();
      const dispose = sinon.spy();
      let cancel: (() => void) | undefined;
      const token = {
        isCancellationRequested: false,
        onCancellationRequested: (listener: (event: unknown) => void) => {
          cancel = () => listener(undefined);
          return { dispose };
        },
      } as vscode.CancellationToken;
      let capturedSignal: AbortSignal | undefined;
      const agentx = {
        workspaceRoot: tmpDir,
        checkInitialized: async () => true,
        runCli: async () => '[]',
        getPendingClarification: async () => ({ sessionId: 'test', agentName: 'engineer', prompt: 'test' }),
        runCliStreaming: async (
          _sub: string, _args: string[], _onLine: unknown, _env: unknown, root: string,
          options: ShellExecutionOptions,
        ) => {
          assert.equal(root, tmpDir);
          capturedSignal = options.signal;
          assert.equal(capturedSignal?.aborted, false);
          cancel!();
          assert.equal(capturedSignal?.aborted, true);
          throw Object.assign(new Error('Command cancelled.'), { name: 'AbortError' });
        },
      } as unknown as FrontierContext;
      await handleFrontierChatRequest(
        { prompt } as vscode.ChatRequest,
        response as unknown as vscode.ChatResponseStream, agentx, token,
      );
      assert.ok(capturedSignal);
      sinon.assert.calledOnce(dispose);
    });
  }

  beforeEach(() => {
    tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'frontier-chat-learnings-'));
    fs.mkdirSync(path.join(tmpDir, 'docs', 'artifacts', 'learnings'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'docs', 'guides'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'docs', 'artifacts', 'reviews', 'findings'), { recursive: true });
    fs.writeFileSync(
      path.join(tmpDir, 'docs', 'artifacts', 'learnings', 'LEARNING-163.md'),
      [
        '---',
        'id: LEARNING-163',
        'title: Use a five-phase knowledge-compounding lifecycle',
        'category: workflow-contract',
        'subcategory: compound-capture',
        'phases: planning,review,capture',
        'validation: approved',
        'evidence: high',
        'mode: shared',
        'keywords: workflow,review,compound,artifacts,planning',
        'sources: docs/artifacts/adr/ADR-163.md,docs/artifacts/specs/SPEC-163.md',
        '---',
        '## Summary',
        'Treat compound capture as a formal post-review phase over existing Frontier artifacts.',
        '',
        '## Guidance',
        '- Resolve capture after review rather than during early implementation.',
        '- Reuse issue, plan, progress, and review artifacts rather than a sidecar tracker.',
        '',
        '## Use When',
        '- Defining planning and review handoff behavior.',
        '',
        '## Avoid',
        '- Creating a second backlog for learnings.',
        '',
      ].join('\n'),
      'utf-8',
    );
    fs.writeFileSync(
      path.join(tmpDir, 'docs', 'guides', 'KNOWLEDGE-REVIEW-WORKFLOWS.md'),
      '# Knowledge And Review Workflows\n',
      'utf-8',
    );
    fs.writeFileSync(
      path.join(tmpDir, 'docs', 'artifacts', 'reviews', 'findings', 'FINDING-164-001.md'),
      [
        '---',
        'id: FINDING-164-001',
        'title: Promote deferred review gaps',
        'source_review: docs/artifacts/reviews/REVIEW-164.md',
        'source_issue: 164',
        'severity: high',
        'status: Backlog',
        'priority: p1',
        'owner: reviewer',
        'promotion: required',
        'suggested_type: story',
        'labels: type:story,needs:changes',
        'dependencies: #163',
        'evidence: docs/artifacts/reviews/REVIEW-164.md',
        'backlog_issue: ',
        'created: 2026-03-12',
        'updated: 2026-03-12',
        '---',
        '',
        '# Review Finding: Promote deferred review gaps',
        '',
        '## Summary',
        '',
        'Deferred review gaps should become tracked backlog work.',
        '',
        '## Impact',
        '',
        '- Important follow-up can disappear after review.',
        '',
        '## Recommended Action',
        '',
        '- Promote the finding into the normal Frontier backlog.',
        '',
        '## Promotion Notes',
        '',
        '- Required because the gap affects future review quality.',
        '',
      ].join('\n'),
      'utf-8',
    );
  });

  afterEach(() => {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  });

  it('uses the shared coloured brand icon for the chat participant', () => {
    const createParticipant = sinon.spy(vscode.chat, 'createChatParticipant');
    const context: Pick<vscode.ExtensionContext, 'extensionPath' | 'subscriptions'> = {
      extensionPath: tmpDir,
      subscriptions: [],
    };
    try {
      registerChatParticipant(context as vscode.ExtensionContext, {} as FrontierContext);
      sinon.assert.calledOnce(createParticipant);
      const participant = createParticipant.returnValues[0];
      assert.ok(participant.iconPath instanceof vscode.Uri);
      assert.equal(
        participant.iconPath.fsPath,
        path.join(tmpDir, 'resources', 'frontier-ai-coding-harness.png'),
      );
      assert.ok(context.subscriptions.includes(participant));
    } finally {
      createParticipant.restore();
    }
  });

  it('streams live CLI status lines into chat progress', async () => {
    const progressStream = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      runCliStreaming: async (
        _subcommand: string,
        _cliArgs: string[],
        onLine?: (line: string, source: 'stdout' | 'stderr') => void,
      ) => {
        onLine?.('  [COMPACTION] 8 messages pruned', 'stdout');
        onLine?.('  [CLARIFY 1/6] Asking architect about: auth flow', 'stdout');
        onLine?.('  [CLARIFY DETAIL] Use the existing auth provider and preserve refresh tokens.', 'stdout');
        onLine?.('  [SELF-REVIEW] Approved on iteration 1', 'stdout');
        onLine?.('  [SELF-REVIEW] Approved on iteration 2', 'stdout');
        onLine?.('  [SELF-REVIEW] Approved on iteration 3', 'stdout');
        return '[SELF-REVIEW SUMMARY] Completed 3/3 required review iterations\n[SELF-REVIEW SUMMARY] Iteration 1: APPROVED (0 findings, 0 actionable, minimum not yet met)\n[SELF-REVIEW SUMMARY] Iteration 2: APPROVED (0 findings, 0 actionable, minimum not yet met)\n[SELF-REVIEW SUMMARY] Iteration 3: APPROVED (0 findings, 0 actionable)\n\nFinal answer from Frontier';
      },
      clearPendingClarification: async () => undefined,
    };

    await handleFrontierChatRequest(
      { prompt: 'run engineer implement the login fix' } as any,
      progressStream as any,
      agentx as any,
    );

    const progressCalls = progressStream.calls
      .filter((call) => call.method === 'progress')
      .map((call) => String(call.args[0]));

    assert.ok(progressCalls.some((value) => value.includes('Running engineer agent...')));
    assert.ok(progressCalls.some((value) => value.includes('[COMPACTION]')));
    assert.ok(progressCalls.some((value) => value.includes('[CLARIFY 1/6]')));
    assert.ok(progressCalls.some((value) => value.includes('[CLARIFY DETAIL]')));
    assert.ok(progressCalls.some((value) => value.includes('[SELF-REVIEW] Approved')));
    assert.ok(progressCalls.some((value) => value.includes('iteration 3')));
    assert.ok(progressStream.getMarkdown().includes('Clarification Discussion'));
    assert.ok(progressStream.getMarkdown().includes('Asked architect about auth flow.'));
    assert.ok(progressStream.getMarkdown().includes('Guidance: Use the existing auth provider and preserve refresh tokens.'));
    assert.ok(progressStream.getMarkdown().includes('[SELF-REVIEW SUMMARY] Completed 3/3 required review iterations'));
    assert.ok(progressStream.getMarkdown().includes('Final answer from Frontier'));
  });

  it('shows usage guidance for non-run prompts', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'help me route this task' } as any,
      response as any,
      agentx as any,
    );

    assert.ok(response.getMarkdown().includes('During execution, live status updates'));
  });

  it('launches Initialize Local Runtime directly from chat', async () => {
    const response = createMockResponseStream();
    const executed: string[] = [];
    const originalExecuteCommand = vscode.commands.executeCommand;
    (vscode.commands as any).executeCommand = async (command: string) => {
      executed.push(command);
      return undefined;
    };

    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    try {
      await handleFrontierChatRequest(
        { prompt: 'initialize local runtime' } as any,
        response as any,
        agentx as any,
      );
    } finally {
      (vscode.commands as any).executeCommand = originalExecuteCommand;
    }

    assert.deepEqual(executed, ['frontier.initializeLocalRuntime']);
    assert.ok(response.getMarkdown().includes('Opened **Frontier: Initialize Local Runtime** for this workspace.'));
  });

  it('launches Initialize Local Runtime for natural-language phrasings', async () => {
    const phrasings = [
      'initialize frontier',
      'Initialize Frontier',
      'initalize frontier',
      'init frontier',
      'setup frontier',
      'frontier initialize',
      'Please initialize Frontier',
      'frontier: initialize workspace',
    ];

    for (const prompt of phrasings) {
      const response = createMockResponseStream();
      const executed: string[] = [];
      const originalExecuteCommand = vscode.commands.executeCommand;
      (vscode.commands as any).executeCommand = async (command: string) => {
        executed.push(command);
        return undefined;
      };

      const agentx = {
        checkInitialized: async () => true,
        workspaceRoot: tmpDir,
      };

      try {
        await handleFrontierChatRequest(
          { prompt } as any,
          response as any,
          agentx as any,
        );
      } finally {
        (vscode.commands as any).executeCommand = originalExecuteCommand;
      }

      assert.deepEqual(executed, ['frontier.initializeLocalRuntime'], `phrasing should match: ${prompt}`);
      assert.ok(
        response.getMarkdown().includes('Opened **Frontier: Initialize Local Runtime** for this workspace.'),
        `phrasing should produce launch message: ${prompt}`,
      );
    }
  });

  it('starts a chat-first remote adapter flow from chat', async () => {
    const response = createMockResponseStream();
    let pending: unknown;
    fs.mkdirSync(path.join(tmpDir, '.frontier'), { recursive: true });
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'config.json'), JSON.stringify({ provider: 'local' }, null, 2));

    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
      setPendingSetup: async (value: unknown) => { pending = value; },
      clearPendingSetup: async () => undefined,
      getPendingClarification: async () => undefined,
      getPendingSetup: async () => undefined,
    };

    await handleFrontierChatRequest(
      { prompt: 'add remote adapter' } as any,
      response as any,
      agentx as any,
    );

    assert.deepEqual(pending, {
      workspaceRoot: tmpDir,
      kind: 'remote-adapter',
      step: 'choose-remote-adapter',
      prompt: 'add remote adapter',
    });
    assert.ok(response.getMarkdown().includes('Choose a repo adapter'));
  });

  it('starts chat-first GitHub and Azure DevOps adapter flows for the supported aliases', async () => {
    const sandbox = sinon.createSandbox();
    const shell = await import('../../utils/shell');
    sandbox.stub(shell, 'execShell').rejects(new Error('no remote'));

    const cases = [
      {
        prompt: 'connect github',
        expectedPending: {
          kind: 'remote-adapter',
          step: 'enter-github-repo',
          prompt: 'connect github',
          adapterMode: 'github',
          detectedValue: undefined,
        },
        expectedText: 'GitHub adapter setup',
      },
      {
        prompt: 'connect ado',
        expectedPending: {
          kind: 'remote-adapter',
          step: 'enter-ado-project',
          prompt: 'connect ado',
          adapterMode: 'ado',
          detectedValue: undefined,
        },
        expectedText: 'Azure DevOps adapter setup',
      },
    ];

    try {
      for (const testCase of cases) {
        const response = createMockResponseStream();
        let pending: unknown;
        fs.mkdirSync(path.join(tmpDir, '.frontier'), { recursive: true });
        fs.writeFileSync(path.join(tmpDir, '.frontier', 'config.json'), JSON.stringify({ provider: 'local' }, null, 2));

        const agentx = {
          checkInitialized: async () => true,
          workspaceRoot: tmpDir,
          firstWorkspaceFolder: tmpDir,
          getPendingClarification: async () => undefined,
          getPendingSetup: async () => undefined,
          setPendingSetup: async (value: unknown) => { pending = value; },
          clearPendingSetup: async () => undefined,
        };

        await handleFrontierChatRequest(
          { prompt: testCase.prompt } as any,
          response as any,
          agentx as any,
        );

        assert.deepEqual(pending, { ...testCase.expectedPending, workspaceRoot: tmpDir });
        assert.ok(response.getMarkdown().includes(testCase.expectedText));
      }
    } finally {
      sandbox.restore();
    }
  });

  it('completes direct chat-first Copilot and Claude subscription setup for supported aliases', async () => {
    const originalExecuteCommand = vscode.commands.executeCommand;

    const cases = [
      {
        prompt: 'use copilot',
        expectedProvider: 'copilot',
        expectedText: 'Configured **GitHub Copilot**',
      },
      {
        prompt: 'connect claude',
        expectedProvider: 'claude-code',
        expectedText: 'Configured **Claude Subscription**',
      },
      {
        prompt: 'connect claude local',
        expectedProvider: 'claude-code',
        expectedText: 'Configured **Claude Code + LiteLLM + Ollama**',
      },
    ];

    try {
      for (const testCase of cases) {
        const response = createMockResponseStream();
        (vscode.commands as any).executeCommand = async () => undefined;
        fs.mkdirSync(path.join(tmpDir, '.frontier'), { recursive: true });
        fs.writeFileSync(
          path.join(tmpDir, '.frontier', 'config.json'),
          JSON.stringify({ provider: 'local', integration: 'local', mode: 'local', created: '2026-04-02T00:00:00.000Z' }, null, 2),
        );

        const agentx = {
          checkInitialized: async () => true,
          workspaceRoot: tmpDir,
          githubConnected: false,
          adoConnected: false,
          invalidateCache: () => undefined,
          getPendingClarification: async () => undefined,
          getPendingSetup: async () => undefined,
          clearPendingSetup: async () => undefined,
          storeWorkspaceLlmSecret: async () => undefined,
          deleteWorkspaceLlmSecret: async () => undefined,
        };

        const originalShowInputBox = vscode.window.showInputBox;
        (vscode.window as any).showInputBox = async () => undefined;

        await handleFrontierChatRequest(
          { prompt: testCase.prompt } as any,
          response as any,
          agentx as any,
        );

        (vscode.window as any).showInputBox = originalShowInputBox;

        const config = JSON.parse(fs.readFileSync(path.join(tmpDir, '.frontier', 'config.json'), 'utf-8'));
        assert.equal(config.llmProvider, testCase.expectedProvider);
        assert.ok(response.getMarkdown().includes(testCase.expectedText));
      }
    } finally {
      (vscode.commands as any).executeCommand = originalExecuteCommand;
    }
  });

  it('starts a chat-first LLM adapter setup flow for switch llm', async () => {
    const response = createMockResponseStream();
    let pending: unknown;
    fs.mkdirSync(path.join(tmpDir, '.frontier'), { recursive: true });
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'config.json'), JSON.stringify({ provider: 'local' }, null, 2));

    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
      setPendingSetup: async (value: unknown) => { pending = value; },
      clearPendingSetup: async () => undefined,
      getPendingClarification: async () => undefined,
    };

    await handleFrontierChatRequest(
      { prompt: 'switch llm' } as any,
      response as any,
      agentx as any,
    );

    assert.deepEqual(pending, {
      workspaceRoot: tmpDir,
      kind: 'llm-adapter',
      step: 'choose-llm-provider',
      prompt: 'switch llm',
    });
    assert.ok(response.getMarkdown().includes('Choose an LLM adapter'));
    assert.ok(response.getMarkdown().includes('claude local'));
    assert.ok(response.getMarkdown().includes('claude api'));
  });

  it('completes a chat-first Claude local setup flow using the LiteLLM gateway profile', async () => {
    const response = createMockResponseStream();
    let pending: unknown;
    const originalExecuteCommand = vscode.commands.executeCommand;
    const originalShowInputBox = vscode.window.showInputBox;

    fs.mkdirSync(path.join(tmpDir, '.frontier'), { recursive: true });
    fs.writeFileSync(
      path.join(tmpDir, '.frontier', 'config.json'),
      JSON.stringify({ provider: 'local', integration: 'local', mode: 'local', created: '2026-04-02T00:00:00.000Z' }, null, 2),
    );

    const storedSecrets = new Map<string, string>();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
      githubConnected: false,
      adoConnected: false,
      invalidateCache: () => undefined,
      getPendingClarification: async () => undefined,
      getPendingSetup: async () => pending,
      setPendingSetup: async (value: unknown) => { pending = value; },
      clearPendingSetup: async () => { pending = undefined; },
      storeWorkspaceLlmSecret: async (_providerId: 'openai-api' | 'anthropic-api' | 'claude-code', secret: string) => {
        storedSecrets.set('claude-code', secret);
      },
      deleteWorkspaceLlmSecret: async () => undefined,
    };

    try {
      (vscode.commands as any).executeCommand = async () => undefined;
      (vscode.window as any).showInputBox = async () => 'litellm-secret';

      await handleFrontierChatRequest(
        { prompt: 'switch llm' } as any,
        response as any,
        agentx as any,
      );

      const applyResponse = createMockResponseStream();
      await handleFrontierChatRequest(
        { prompt: 'claude local' } as any,
        applyResponse as any,
        agentx as any,
      );

      const config = JSON.parse(fs.readFileSync(path.join(tmpDir, '.frontier', 'config.json'), 'utf-8'));
      assert.equal(config.llmProvider, 'claude-code');
      assert.equal(config.llmProviders['claude-code'].profile, 'local-gateway');
      assert.equal(config.llmProviders['claude-code'].defaultModel, 'qwen2.5-coder:14b');
      assert.equal(storedSecrets.get('claude-code'), 'litellm-secret');
      assert.equal(pending, undefined);
      assert.ok(applyResponse.getMarkdown().includes('Configured **Claude Code + LiteLLM + Ollama**'));
    } finally {
      (vscode.commands as any).executeCommand = originalExecuteCommand;
      (vscode.window as any).showInputBox = originalShowInputBox;
    }
  });

  it('completes a chat-first OpenAI setup flow using a secure API key prompt', async () => {
    const response = createMockResponseStream();
    let pending: unknown;
    const originalExecuteCommand = vscode.commands.executeCommand;
    const originalShowInputBox = vscode.window.showInputBox;

    fs.mkdirSync(path.join(tmpDir, '.frontier'), { recursive: true });
    fs.writeFileSync(
      path.join(tmpDir, '.frontier', 'config.json'),
      JSON.stringify({ provider: 'local', integration: 'local', mode: 'local', created: '2026-04-02T00:00:00.000Z' }, null, 2),
    );

    const storedSecrets = new Map<string, string>();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
      githubConnected: false,
      adoConnected: false,
      invalidateCache: () => undefined,
      getPendingClarification: async () => undefined,
      getPendingSetup: async () => pending,
      setPendingSetup: async (value: unknown) => { pending = value; },
      clearPendingSetup: async () => { pending = undefined; },
      storeWorkspaceLlmSecret: async (_providerId: 'openai-api' | 'anthropic-api' | 'claude-code', secret: string) => {
        storedSecrets.set('openai-api', secret);
      },
      deleteWorkspaceLlmSecret: async () => undefined,
    };

    try {
      (vscode.commands as any).executeCommand = async () => undefined;
      (vscode.window as any).showInputBox = async () => 'sk-test-openai-key';

      await handleFrontierChatRequest(
        { prompt: 'switch llm' } as any,
        response as any,
        agentx as any,
      );

      const applyResponse = createMockResponseStream();
      await handleFrontierChatRequest(
        { prompt: 'openai' } as any,
        applyResponse as any,
        agentx as any,
      );

      const config = JSON.parse(fs.readFileSync(path.join(tmpDir, '.frontier', 'config.json'), 'utf-8'));
      assert.equal(config.llmProvider, 'openai-api');
      assert.equal(config.llmProviders['openai-api'].defaultModel, 'gpt-5.5');
      assert.equal(storedSecrets.get('openai-api'), 'sk-test-openai-key');
      assert.equal(pending, undefined);
      assert.ok(applyResponse.getMarkdown().includes('Configured **OpenAI API**'));
      assert.ok(applyResponse.getMarkdown().includes('secure VS Code prompt'));
    } finally {
      (vscode.commands as any).executeCommand = originalExecuteCommand;
      (vscode.window as any).showInputBox = originalShowInputBox;
    }
  });

  it('completes a chat-first Azure DevOps setup flow after collecting organization and project in chat', async () => {
    const response = createMockResponseStream();
    let pending: unknown;
    const sandbox = sinon.createSandbox();
    const originalExecuteCommand = vscode.commands.executeCommand;

    fs.mkdirSync(path.join(tmpDir, '.frontier'), { recursive: true });
    fs.writeFileSync(
      path.join(tmpDir, '.frontier', 'config.json'),
      JSON.stringify({ provider: 'local', integration: 'local', mode: 'local', created: '2026-04-02T00:00:00.000Z' }, null, 2),
    );

    const shell = await import('../../utils/shell');
    sandbox.stub(shell, 'execShell').rejects(new Error('no remote'));

    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
      firstWorkspaceFolder: tmpDir,
      githubConnected: false,
      adoConnected: false,
      invalidateCache: () => undefined,
      getPendingClarification: async () => undefined,
      getPendingSetup: async () => pending,
      setPendingSetup: async (value: unknown) => { pending = value; },
      clearPendingSetup: async () => { pending = undefined; },
    };

    try {
      (vscode.commands as any).executeCommand = async () => undefined;

      await handleFrontierChatRequest(
        { prompt: 'connect ado' } as any,
        response as any,
        agentx as any,
      );

      assert.deepEqual(pending, {
        workspaceRoot: tmpDir,
        kind: 'remote-adapter',
        step: 'enter-ado-project',
        prompt: 'connect ado',
        adapterMode: 'ado',
        detectedValue: undefined,
      });
      assert.ok(response.getMarkdown().includes('Azure DevOps adapter setup'));

      const applyResponse = createMockResponseStream();
      await handleFrontierChatRequest(
        { prompt: 'contoso/Platform' } as any,
        applyResponse as any,
        agentx as any,
      );

      const config = JSON.parse(fs.readFileSync(path.join(tmpDir, '.frontier', 'config.json'), 'utf-8'));
      assert.equal(config.provider, 'ado');
      assert.equal(config.integration, 'ado');
      assert.equal(config.organization, 'contoso');
      assert.equal(config.project, 'Platform');
      assert.equal(pending, undefined);
      assert.ok(applyResponse.getMarkdown().includes('Configured **Azure DevOps** mode'));
    } finally {
      (vscode.commands as any).executeCommand = originalExecuteCommand;
      sandbox.restore();
    }
  });

  it('launches Add Plugin directly from chat', async () => {
    const response = createMockResponseStream();
    const executed: string[] = [];
    const originalExecuteCommand = vscode.commands.executeCommand;
    (vscode.commands as any).executeCommand = async (command: string) => {
      executed.push(command);
      return undefined;
    };

    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    try {
      await handleFrontierChatRequest(
        { prompt: 'add plugin' } as any,
        response as any,
        agentx as any,
      );
    } finally {
      (vscode.commands as any).executeCommand = originalExecuteCommand;
    }

    assert.deepEqual(executed, ['frontier.addPlugin']);
    assert.ok(response.getMarkdown().includes('Opened **Frontier: Add Plugin** for this workspace.'));
  });

  it('surfaces a first-use readiness failure without starting a task', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      hasCliRuntime: () => false,
      ensureWorkspaceReady: async () => { throw new Error('Trust this workspace before running Frontier operations.'); },
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'run engineer implement the login fix' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Frontier error'));
    assert.ok(markdown.includes('Trust this workspace'));
  });

  it('returns ranked planning learnings from chat', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'learnings planning workflow review' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Planning Learnings'));
    assert.ok(markdown.includes('Use a five-phase knowledge-compounding lifecycle'));
    assert.ok(markdown.includes('Resolve capture after review'));
  });

  it('returns knowledge capture guidance from chat', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'capture guidance' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Knowledge Capture Guidance'));
    assert.ok(markdown.includes('docs/artifacts/learnings/LEARNING-<issue>.md'));
  });

  it('returns brainstorm guidance from chat', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'brainstorm workflow capture loop' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Brainstorm'));
    assert.ok(markdown.includes('Top planning learnings'));
  });

  it('returns workflow next-step guidance from chat', async () => {
    fs.mkdirSync(path.join(tmpDir, '.frontier', 'issues'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, '.frontier', 'state'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'docs', 'execution', 'plans'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'docs', 'execution', 'progress'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'docs', 'artifacts', 'specs'), { recursive: true });
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'issues', '219.json'), JSON.stringify({ number: 219, title: 'Create rollout scorecard', state: 'open', status: 'In Progress' }), 'utf-8');
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'state', 'harness-state.json'), JSON.stringify({ version: 1, threads: [{ id: 'thread-1', title: 'Create rollout scorecard', taskType: 'story', status: 'active', issueNumber: 219, planPath: 'docs/execution/plans/ROLLOUT-SCORECARD-IMPLEMENTATION-PLAN.md', startedAt: '2026-03-13T10:00:00Z', updatedAt: '2026-03-13T10:05:00Z' }], turns: [], items: [], evidence: [] }), 'utf-8');
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'state', 'loop-state.json'), JSON.stringify({ active: false, status: 'complete', prompt: 'Done', iteration: 3, minIterations: 3, maxIterations: 10, completionCriteria: 'TASK_COMPLETE', startedAt: '2026-03-13T10:00:00Z', lastIterationAt: '2026-03-13T10:05:00Z', history: [] }), 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'execution', 'plans', 'ROLLOUT-SCORECARD-IMPLEMENTATION-PLAN.md'), '# Plan', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'execution', 'progress', 'ROLLOUT-SCORECARD-IMPLEMENTATION-PROGRESS.md'), '# Progress', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'guides', 'WORKFLOW-ROLLOUT-SCORECARD.md'), '# Scorecard', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'guides', 'WORKFLOW-PILOT-ORDER.md'), '# Pilot', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'guides', 'WORKFLOW-OPERATOR-CHECKLIST.md'), '# Checklist', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'artifacts', 'specs', 'SPEC-218.md'), '# Spec', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'artifacts', 'specs', 'SPEC-219.md'), '# Spec', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'artifacts', 'specs', 'SPEC-220.md'), '# Spec', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'artifacts', 'specs', 'SPEC-221.md'), '# Spec', 'utf-8');

    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'workflow next step' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Workflow Guidance'));
    assert.ok(markdown.includes('Current checkpoint'));
  });

  it('returns review kickoff context from chat', async () => {
    fs.mkdirSync(path.join(tmpDir, '.frontier', 'issues'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, '.frontier', 'state'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'docs', 'execution', 'plans'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'docs', 'execution', 'progress'), { recursive: true });
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'issues', '219.json'), JSON.stringify({ number: 219, title: 'Create rollout scorecard', state: 'open', status: 'In Progress' }), 'utf-8');
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'state', 'harness-state.json'), JSON.stringify({ version: 1, threads: [{ id: 'thread-1', title: 'Create rollout scorecard', taskType: 'story', status: 'active', issueNumber: 219, planPath: 'docs/execution/plans/ROLLOUT-SCORECARD-IMPLEMENTATION-PLAN.md', startedAt: '2026-03-13T10:00:00Z', updatedAt: '2026-03-13T10:05:00Z' }], turns: [], items: [], evidence: [] }), 'utf-8');
    fs.writeFileSync(path.join(tmpDir, '.frontier', 'state', 'loop-state.json'), JSON.stringify({ active: false, status: 'complete', prompt: 'Done', iteration: 3, minIterations: 3, maxIterations: 10, completionCriteria: 'TASK_COMPLETE', startedAt: '2026-03-13T10:00:00Z', lastIterationAt: '2026-03-13T10:05:00Z', history: [] }), 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'execution', 'plans', 'ROLLOUT-SCORECARD-IMPLEMENTATION-PLAN.md'), '# Plan', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'docs', 'execution', 'progress', 'ROLLOUT-SCORECARD-IMPLEMENTATION-PROGRESS.md'), '# Progress', 'utf-8');

    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'kick off review' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Kick Off Review'));
    assert.ok(markdown.includes('Context Package'));
  });

  it('returns compound loop guidance from chat', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'compound' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Compound Loop'));
    assert.ok(markdown.includes('Promotable findings'));
  });

  it('returns agent-native review output from chat', async () => {
    fs.writeFileSync(path.join(tmpDir, 'docs', 'guides', 'KNOWLEDGE-REVIEW-WORKFLOWS.md'), '# Knowledge And Review Workflows\n', 'utf-8');
    fs.mkdirSync(path.join(tmpDir, '.github', 'templates'), { recursive: true });
    fs.writeFileSync(path.join(tmpDir, '.github', 'templates', 'REVIEW-TEMPLATE.md'), '# Review\n', 'utf-8');
    fs.mkdirSync(path.join(tmpDir, 'vscode-extension', 'src', 'views'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'vscode-extension', 'src', 'chat'), { recursive: true });
    fs.mkdirSync(path.join(tmpDir, 'vscode-extension', 'src'), { recursive: true });
    fs.writeFileSync(path.join(tmpDir, 'vscode-extension', 'package.json'), JSON.stringify({ contributes: { commands: [{ command: 'frontier.runWorkflow' }, { command: 'frontier.showReviewLearnings' }, { command: 'frontier.showKnowledgeCaptureGuidance' }] } }), 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'vscode-extension', 'src', 'views', 'missionControlProvider.ts'), 'Show workflow steps\nfrontier.runWorkflow\nReview learnings\nfrontier.showReviewLearnings\nCapture guidance\nfrontier.showKnowledgeCaptureGuidance\n', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'vscode-extension', 'src', 'views', 'qualityTreeProvider.ts'), 'frontier.showAgentNativeReview\n', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'vscode-extension', 'src', 'chat', 'chatParticipant.ts'), 'run engineer\nrun reviewer\nrun architect\nlearnings review\nshowReviewLearnings\ncapture guidance\nshowKnowledgeCaptureGuidance\n', 'utf-8');
    fs.writeFileSync(path.join(tmpDir, 'vscode-extension', 'src', 'frontierContext.ts'), 'workspaceRoot\ngetPendingClarification\nlistExecutionPlanFiles\ngetStatePath\n', 'utf-8');

    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'agent-native review' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Agent-Native Review'));
    assert.ok(markdown.includes('advisory-first'));
  });

  it('returns durable review findings from chat', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
    };

    await handleFrontierChatRequest(
      { prompt: 'review findings' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Review Findings'));
    assert.ok(markdown.includes('FINDING-164-001'));
  });

  it('promotes a finding from chat through the Frontier issue flow', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      workspaceRoot: tmpDir,
      runCli: async () => 'Created issue #88: Resolve review finding',
    };

    await handleFrontierChatRequest(
      { prompt: 'promote finding FINDING-164-001' } as any,
      response as any,
      agentx as any,
    );

    assert.ok(response.getMarkdown().includes('Promoted FINDING-164-001 as issue #88.'));
  });

  it('stores pending clarification and shows continue guidance when human input is required', async () => {
    const response = createMockResponseStream();
    let pending: unknown;
    const agentx = {
      checkInitialized: async () => true,
      runCliStreaming: async (
        _subcommand: string,
        _cliArgs: string[],
        onLine?: (line: string, source: 'stdout' | 'stderr') => void,
      ) => {
        onLine?.('  [HUMAN ESCALATION] Clarification not resolved after 6 iterations.', 'stdout');
        onLine?.('  [HUMAN REQUIRED SESSION] engineer-20260309120000-abcd', 'stdout');
        return 'Need your guidance on auth rollout.';
      },
      setPendingClarification: async (value: unknown) => { pending = value; },
      clearPendingClarification: async () => undefined,
    };

    await handleFrontierChatRequest(
      { prompt: 'run engineer implement the login fix' } as any,
      response as any,
      agentx as any,
    );

    assert.deepEqual(pending, {
      workspaceRoot: tmpDir,
      sessionId: 'engineer-20260309120000-abcd',
      agentName: 'engineer',
      prompt: 'implement the login fix',
      humanPrompt: 'Need your guidance on auth rollout.',
    });
    assert.ok(response.getMarkdown().includes('Clarification Discussion'));
    assert.ok(response.getMarkdown().includes('Escalated for human input: Clarification not resolved after 6 iterations.'));
    assert.ok(response.getMarkdown().includes('@frontier continue'));
  });

  it('summarizes large output in chat and writes the full transcript to the output channel', async () => {
    const response = createMockResponseStream();
    const largeOutput = [
      ...Array.from({ length: 34 }, (_, index) => `line ${index + 1} ${'x'.repeat(120)}`),
      '[EXECUTION SUMMARY] Notable runtime events (3)',
      '[EXECUTION SUMMARY] COMPACTION: 8 messages pruned to stay within the token threshold.',
      '[EXECUTION SUMMARY] HUMAN RESPONSE: Use the existing auth flow.',
      '[SELF-REVIEW SUMMARY] Completed 3/3 required review iterations',
      '[SELF-REVIEW SUMMARY] Iteration 1: APPROVED (0 findings, 0 actionable, minimum not yet met)',
      '[SELF-REVIEW SUMMARY] Iteration 2: APPROVED (0 findings, 0 actionable, minimum not yet met)',
      '[SELF-REVIEW SUMMARY] Iteration 3: APPROVED (0 findings, 0 actionable)',
      'Final answer from Frontier',
    ].join('\n');
    const written: string[] = [];
    const originalCreateOutputChannel = vscode.window.createOutputChannel;
    resetChatParticipantStateForTests();
    (vscode.window as any).createOutputChannel = () => ({
      appendLine: (value: string) => { written.push(value); },
      append: (value: string) => { written.push(value); },
      clear: () => { written.length = 0; },
      show: () => undefined,
      hide: () => undefined,
      dispose: () => undefined,
    });

    const agentx = {
      checkInitialized: async () => true,
      runCliStreaming: async () => largeOutput,
      clearPendingClarification: async () => undefined,
    };

    try {
      await handleFrontierChatRequest(
        { prompt: 'run engineer generate a large report' } as any,
        response as any,
        agentx as any,
      );
    } finally {
      (vscode.window as any).createOutputChannel = originalCreateOutputChannel;
    }

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Large output detected'));
    assert.ok(markdown.includes('Full output was written to the **Frontier Chat** output channel'));
    assert.ok(markdown.includes('Execution summary:'));
    assert.ok(markdown.includes('[EXECUTION SUMMARY] COMPACTION: 8 messages pruned to stay within the token threshold.'));
    assert.ok(markdown.includes('Self-review summary:'));
    assert.ok(markdown.includes('[SELF-REVIEW SUMMARY] Completed 3/3 required review iterations'));
    assert.ok(/\.\.\. \(\d+ lines omitted\) \.\.\./.test(markdown));
    assert.ok(!markdown.includes(largeOutput));
    assert.ok(written.some((value) => value.includes('Frontier Chat Run: engineer')));
    assert.ok(written.some((value) => value.includes('line 1')));
    assert.ok(written.some((value) => value.includes('Final answer from Frontier')));
  });

  it('resumes a pending clarification with continue', async () => {
    const response = createMockResponseStream();
    let cleared = false;
    let capturedArgs: string[] = [];
    const agentx = {
      checkInitialized: async () => true,
      getPendingClarification: async () => ({
        sessionId: 'engineer-20260309120000-abcd',
        agentName: 'engineer',
        prompt: 'implement the login fix',
      }),
      runCli: async () => JSON.stringify({ sessionId: 'engineer-20260309120000-abcd', pendingInteraction: null }),
      runCliStreaming: async (
        _subcommand: string,
        cliArgs: string[],
      ) => {
        capturedArgs = cliArgs;
        return 'Final answer after human clarification';
      },
      setPendingClarification: async () => undefined,
      clearPendingClarification: async () => { cleared = true; },
    };

    await handleFrontierChatRequest(
      { prompt: 'continue "use the existing auth flow"' } as any,
      response as any,
      agentx as any,
    );

    assert.deepEqual(capturedArgs, [
      '--resume-session', 'engineer-20260309120000-abcd',
      '--clarification-response', 'use the existing auth flow', '--json',
    ]);
    assert.equal(cleared, true);
    assert.ok(response.getMarkdown().includes('Final answer after human clarification'));
  });

  it('keeps clarification discussion visible in markdown after resume', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      getPendingClarification: async () => ({
        sessionId: 'engineer-20260309120000-abcd',
        agentName: 'engineer',
        prompt: 'implement the login fix',
      }),
      runCli: async () => JSON.stringify({ sessionId: 'engineer-20260309120000-abcd', pendingInteraction: null }),
      runCliStreaming: async (
        _subcommand: string,
        _cliArgs: string[],
        onLine?: (line: string, source: 'stdout' | 'stderr') => void,
      ) => {
        onLine?.('  [CLARIFY 2/6] Asking architect about: token semantics', 'stdout');
        onLine?.('  [CLARIFY DETAIL] Keep refresh tokens unchanged.', 'stdout');
        onLine?.('  [HUMAN RESPONSE] Use the existing auth flow.', 'stdout');
        return 'Final answer after human clarification';
      },
      setPendingClarification: async () => undefined,
      clearPendingClarification: async () => undefined,
    };

    await handleFrontierChatRequest(
      { prompt: 'continue use the existing auth flow' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Clarification Discussion'));
    assert.ok(markdown.includes('Asked architect about token semantics.'));
    assert.ok(markdown.includes('Guidance: Keep refresh tokens unchanged.'));
    assert.ok(markdown.includes('Human response: Use the existing auth flow.'));
    assert.ok(markdown.includes('Final answer after human clarification'));
  });

  it('blocks clarification resume when the workspace is no longer available', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      hasCliRuntime: () => false,
      ensureWorkspaceReady: async () => { throw new Error('The selected workspace is no longer open.'); },
      getPendingClarification: async () => ({
        sessionId: 'engineer-20260309120000-abcd',
        agentName: 'engineer',
        prompt: 'implement the login fix',
      }),
    };

    await handleFrontierChatRequest(
      { prompt: 'continue use the existing auth flow' } as any,
      response as any,
      agentx as any,
    );

    const markdown = response.getMarkdown();
    assert.ok(markdown.includes('Frontier error'));
    assert.ok(markdown.includes('workspace is no longer open'));
  });

  it('shows pending clarification context for bare continue', async () => {
    const response = createMockResponseStream();
    const agentx = {
      checkInitialized: async () => true,
      getPendingClarification: async () => ({
        sessionId: 'engineer-20260309120000-abcd',
        agentName: 'engineer',
        prompt: 'implement the login fix',
        humanPrompt: 'Need your guidance on auth rollout.',
        fromAgent: 'engineer',
        targetAgent: 'architect',
        topic: 'auth rollout',
        status: 'needs-human',
        exchangeCount: 3,
      }),
    };

    await handleFrontierChatRequest(
      { prompt: 'continue' } as any,
      response as any,
      agentx as any,
    );

    assert.ok(response.getMarkdown().includes('Pending clarification for engineer'));
    assert.ok(response.getMarkdown().includes('Need your guidance on auth rollout.'));
    assert.ok(response.getMarkdown().includes('Topic: auth rollout'));
    assert.ok(response.getMarkdown().includes('Status: needs-human'));
  });

  it('uses plain-language replies as clarification responses when one is pending', async () => {
    const response = createMockResponseStream();
    let capturedArgs: string[] = [];
    const agentx = {
      checkInitialized: async () => true,
      getPendingClarification: async () => ({
        sessionId: 'engineer-20260309120000-abcd',
        agentName: 'engineer',
        prompt: 'implement the login fix',
      }),
      runCli: async () => JSON.stringify({ sessionId: 'engineer-20260309120000-abcd', pendingInteraction: null }),
      runCliStreaming: async (
        _subcommand: string,
        cliArgs: string[],
      ) => {
        capturedArgs = cliArgs;
        return 'Resumed with natural-language clarification';
      },
      setPendingClarification: async () => undefined,
      clearPendingClarification: async () => undefined,
    };

    await handleFrontierChatRequest(
      { prompt: 'Use the existing auth flow and do not change token semantics.' } as any,
      response as any,
      agentx as any,
    );

    assert.deepEqual(capturedArgs, [
      '--resume-session', 'engineer-20260309120000-abcd',
      '--clarification-response', 'Use the existing auth flow and do not change token semantics.', '--json',
    ]);
    assert.ok(response.getMarkdown().includes('Resumed with natural-language clarification'));
  });

  it('returns follow-up suggestions when clarification is pending', async () => {
    const agentx = {
      getPendingClarification: async () => ({
        sessionId: 'engineer-20260309120000-abcd',
        agentName: 'engineer',
        prompt: 'implement the login fix',
      }),
    };

    const followups = await getFrontierChatFollowups(agentx as any);
    assert.equal(followups.length, 2);
    assert.equal(followups[0].prompt, 'continue');
    assert.ok(followups[0].label?.includes('engineer'));
    assert.equal(followups[1].prompt, 'clarification status');
  });

  it('returns follow-up suggestions when adapter setup is pending', async () => {
    const agentx = {
      getPendingSetup: async () => ({
        kind: 'llm-adapter',
        step: 'choose-llm-provider',
        prompt: 'switch llm',
      }),
      getPendingClarification: async () => undefined,
    };

    const followups = await getFrontierChatFollowups(agentx as any);
    assert.equal(followups.length, 2);
    assert.equal(followups[0].prompt, 'continue');
    assert.equal(followups[1].prompt, 'cancel setup');
  });
});