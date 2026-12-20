import { CliRead, LocalWorkSummary, LoopSnapshot, NextAction, TaskSnapshot, computeNextAction, hasApprovedReview } from './missionControlData';
import { GraphModel } from './missionControlGraph';
import { PacksModel } from './missionControlPacks';
import { TelemetryModel } from './missionControlTelemetry';
import { Workflow } from './missionControlWorkflow';

/** The JSON model the Mission Control webview renders (schema 1); built on the host, never in the webview. */
export type Availability = 'ready' | 'untrusted' | 'no-runtime' | 'no-workspace';
export type Tone = 'error' | 'warn' | 'info';
export type Page = 'overview' | 'workflow' | 'telemetry' | 'visuals' | 'library' | 'setup';
export const PAGES: readonly Page[] = ['overview', 'workflow', 'telemetry', 'visuals', 'library', 'setup'];

export interface Need { readonly tone: Tone; readonly title: string; readonly detail: string; readonly page?: Page }
export interface JourneyStep { readonly id: string; readonly label: string; readonly state: 'done' | 'current' | 'blocked' | 'todo'; readonly hint: string }
export interface SetupFact { readonly label: string; readonly value: string; readonly tone?: Tone }
export interface WorkIssue {
 readonly number: number; readonly title: string; readonly status?: string; readonly state?: string;
 readonly key?: string; readonly source?: 'local' | 'provider'; readonly body?: string;
 readonly parent?: number; readonly children?: readonly number[];
}
export interface LibraryItem { readonly name: string; readonly group: string; readonly description?: string; readonly path: string }
export interface Library { readonly skills: readonly LibraryItem[]; readonly templates: readonly LibraryItem[] }
export interface Pending { readonly agentName?: string; readonly kind?: string }

/** Data read only for the dashboard pages that use it (see ReadOptions). */
export interface PageData {
 readonly workflow?: Workflow;
 readonly library?: Library;
 readonly telemetry?: TelemetryModel;
 readonly graph?: GraphModel;
 readonly packs?: PacksModel;
}

export interface MissionControlInput extends PageData {
 readonly availability: Availability;
 readonly workspace?: { readonly name: string; readonly root: string };
 readonly task?: CliRead<TaskSnapshot | undefined>;
 readonly loop?: CliRead<LoopSnapshot>;
 readonly pending?: Pending;
 readonly issues: readonly WorkIssue[];
 readonly issuesLoading?: boolean;
 readonly setup: readonly SetupFact[];
 readonly now: Date;
}

export interface MissionControlModel extends PageData {
 readonly schema: 1;
 readonly generatedAt: string;
 readonly availability: Availability;
 readonly workspace?: { readonly name: string; readonly root: string };
 readonly status: { readonly key: 'idle' | 'working' | 'attention' | 'blocked'; readonly label: string };
 readonly task?: CliRead<TaskSnapshot | undefined>;
 readonly loop?: CliRead<LoopSnapshot>;
 readonly journey: readonly JourneyStep[];
 readonly next: NextAction;
 readonly needs: readonly Need[];
 readonly work: { readonly pending?: Pending; readonly issues: readonly WorkIssue[]; readonly issuesLoading?: boolean };
 readonly setup: readonly SetupFact[];
}

type Step = [id: string, label: string, state: JourneyStep['state'], hint: string];

const UNAVAILABLE_STATUS: Record<Exclude<Availability, 'ready'>, string> = {
 untrusted: 'Restricted', 'no-runtime': 'Not set up', 'no-workspace': 'No folder',
};

function isSettled(status: string): boolean {
 return status === 'done' || status === 'skipped';
}

function buildSteps(task: TaskSnapshot, loop: CliRead<LoopSnapshot> | undefined): Step[] {
 const total = task.stages.length;
 const settled = task.stages.filter((stage) => isSettled(stage.status)).length;
 const accepted = task.stages.filter((stage) => stage.acceptance === 'accepted' || stage.status === 'skipped').length;
 const active = task.stages.find((stage) => stage.status === 'active');
 const state = loop?.ok ? loop.value : undefined;
 const iteration = state?.active ? `; loop iteration ${state.iteration} of minimum ${state.minIterations}` : '';
 const plan: Step = task.planStatus === 'current' ? ['plan', 'Plan', 'done', `Plan approved${task.planRevision !== undefined ? ` (revision ${task.planRevision})` : ''}`]
  : task.planStatus === 'changed' ? ['plan', 'Plan', 'blocked', 'The plan changed after approval: re-approve it, then reconcile']
   : task.planStatus === 'unavailable' ? ['plan', 'Plan', 'blocked', 'The plan file cannot be read']
    : ['plan', 'Plan', 'todo', 'No plan is bound to this task yet'];
 const reviewed = !!state && (state.status === 'complete' || hasApprovedReview(state));
 const rejected = !!state?.lastReview && state.reviewIsLatest && state.lastReview.verdict !== 'approved';
 return [
  ['task', 'Task', 'done', `Task recorded (revision ${task.revision})`],
  plan,
  ['build', 'Build', total > 0 && settled === total ? 'done' : 'todo',
   `${active ? `Stage ${active.name} is active` : total ? 'Stages are waiting' : 'No stages recorded'} (${settled} of ${total} done)${iteration}`],
  ['review', 'Review', reviewed ? 'done' : rejected ? 'blocked' : 'todo',
   reviewed ? 'Approved with zero high and medium findings' : rejected ? 'Changes requested: fix the findings, then review again' : 'Needs an independent review'],
  ['complete', 'Complete', state?.status === 'complete' ? 'done' : 'todo', state?.status === 'complete' ? 'Quality loop completed' : 'Complete the loop after an approved review'],
  ['signoff', 'Sign-off', total > 0 && accepted === total ? 'done' : 'todo', `${accepted} of ${total} stages signed off`],
 ];
}

/** Six steps from task to sign-off; the first unfinished step is "current" unless an earlier step is blocked. */
export function buildJourney(task: CliRead<TaskSnapshot | undefined> | undefined, loop: CliRead<LoopSnapshot> | undefined, work?: LocalWorkSummary): JourneyStep[] {
 const rest: Step[] = [['plan', 'Plan', 'todo', 'Bind a plan'], ['build', 'Build', 'todo', 'Build the stages in a quality loop'],
  ['review', 'Review', 'todo', 'Get an independent review'], ['complete', 'Complete', 'todo', 'Complete the loop'], ['signoff', 'Sign-off', 'todo', 'Sign off each stage']];
 const steps: Step[] = !task ? [] : !task.ok ? [['task', 'Task', 'blocked', 'Task records could not be read'], ...rest]
  : !task.value ? buildLocalSteps(loop, work) : buildSteps(task.value, loop);
 const blocked = steps.findIndex((step) => step[2] === 'blocked');
 const current = steps.findIndex((step) => step[2] !== 'done');
 return steps.map(([id, label, state, hint], index) => ({
  id, label, hint,
  state: blocked >= 0 ? (index < blocked ? state : index === blocked ? 'blocked' : 'todo') : index === current ? 'current' : state,
 }));
}

function buildLocalSteps(loop: CliRead<LoopSnapshot> | undefined, work?: LocalWorkSummary): Step[] {
 const state = loop?.ok ? loop.value : undefined;
 const complete = state?.status === 'complete';
 const started = !!state?.active || complete;
 const planned = !!work?.plan || started;
 const built = complete || !!work?.plan && work.plan.done === work.plan.total && !work.plan.truncated;
 const reviewed = complete || !!state && hasApprovedReview(state);
 const rejected = !!state?.active && state.reviewIsLatest && !!state.lastReview && !reviewed;
 return [
  ['task', 'Request', planned || !!work?.issueCount ? 'done' : 'todo', work?.issueCount ? `${work.issueCount} open issue(s)` : started ? 'Work is tracked by the quality loop' : 'Describe the work in chat'],
  ['plan', 'Plan', planned ? 'done' : 'todo', work?.plan ? 'Local execution plan found; approval is not inferred' : started ? 'Continue the work already in the quality loop' : 'Agree on a plan in chat'],
  ['build', 'Build', built ? 'done' : 'todo', work?.plan ? `${work.plan.done} of ${work.plan.total}${work.plan.truncated ? '+' : ''} plan items done` : 'Continue the work in chat'],
  ['review', 'Review', reviewed ? 'done' : rejected ? 'blocked' : 'todo', reviewed ? 'Approved with zero high and medium findings' : rejected ? 'Address the review findings in chat' : 'Get an independent review in chat'],
  ['complete', 'Complete', complete ? 'done' : loop && !loop.ok ? 'blocked' : 'todo', loop && !loop.ok ? 'Loop status could not be read' : 'Complete the quality loop after approval'],
  ['signoff', 'Sign-off', 'todo', 'Confirm sign-off in chat'],
 ];
}

/** Things that need the user, most urgent first. */
export function buildNeeds(input: MissionControlInput): Need[] {
 const needs: Need[] = [];
 const { task, loop, pending } = input;
 if (task && !task.ok) {needs.push({ tone: 'error', title: 'Mission Control cannot read the tasks', detail: task.short, page: 'setup' });}
 if (loop && !loop.ok) {needs.push({ tone: 'error', title: 'Mission Control cannot read the quality loop', detail: loop.short, page: 'overview' });}
 const value = task?.ok ? task.value : undefined;
 if (value?.planStatus === 'changed') {
  needs.push({ tone: 'warn', title: 'The plan changed since it was approved', page: 'workflow',
   detail: `${value.planPath ?? 'The plan'} differs from revision ${value.planRevision ?? '?'}. Re-approve it, then reconcile.` });
 } else if (value?.planStatus === 'unavailable') {
  needs.push({ tone: 'warn', title: 'The plan file cannot be read', detail: value.planPath ?? '', page: 'workflow' });
 }
 if (pending) {
  needs.push({ tone: 'warn', title: `${pending.kind === 'plan' ? 'Plan approval' : 'Clarification'} pending${pending.agentName ? ` (${pending.agentName})` : ''}`,
   detail: 'Answer it in chat so the agent can continue.', page: 'workflow' });
 }
 const state = loop?.ok ? loop.value : undefined;
 if (state?.active && state.lastReview && state.reviewIsLatest && state.lastReview.verdict !== 'approved') {
  needs.push({ tone: 'warn', title: 'The last review requested changes', page: 'overview',
   detail: `${state.lastReview.high} high and ${state.lastReview.medium} medium findings to fix before the next review.` });
 } else if (state?.active && state.iteration >= state.minIterations && !hasApprovedReview(state)) {
  needs.push({ tone: 'info', title: 'An independent review is due', detail: 'The loop met its minimum; record the reviewer verdict.', page: 'overview' });
 }
 return needs;
}

export function buildMissionControlModel(input: MissionControlInput): MissionControlModel {
 const ready = input.availability === 'ready' && !!input.task && !!input.loop;
 const planTasks = input.workflow ? [...input.workflow.unplaced, ...input.workflow.stages.flatMap((stage) => stage.tasks)] : [];
 const work: LocalWorkSummary = { issueCount: input.issues.filter((issue) => issue.state?.toLowerCase() !== 'closed').length, plan: planTasks.length ? {
  total: planTasks.length, done: planTasks.filter((task) => task.done).length, truncated: input.workflow?.truncated,
 } : undefined };
 const needs = ready ? buildNeeds(input) : input.pending ? buildNeeds({ ...input, task: undefined, loop: undefined }) : [];
 const loopActive = !!input.loop?.ok && input.loop.value.active;
 const status = input.availability !== 'ready' ? { key: 'idle' as const, label: UNAVAILABLE_STATUS[input.availability] }
  : !ready ? { key: 'idle' as const, label: 'Loading' }
  : needs.some((need) => need.tone === 'error') ? { key: 'blocked' as const, label: 'Blocked' }
   : needs.some((need) => need.tone === 'warn') ? { key: 'attention' as const, label: 'Needs you' }
    : loopActive ? { key: 'working' as const, label: 'Working' } : { key: 'idle' as const, label: 'Idle' };
 return {
  schema: 1,
  generatedAt: input.now.toISOString(),
  availability: input.availability,
  workspace: input.workspace,
  status,
  task: ready ? input.task : undefined,
  loop: ready ? input.loop : undefined,
  journey: ready ? buildJourney(input.task, input.loop, work) : [],
  next: ready && input.task && input.loop ? computeNextAction(input.task, input.loop, work) : { label: 'No action needed', why: 'Task and loop data are not available here.' },
  needs,
  work: { pending: input.pending, issues: input.issues, issuesLoading: input.issuesLoading },
  setup: input.setup,
  workflow: ready || input.availability === 'no-runtime' ? input.workflow : undefined,
  library: input.library,
  telemetry: input.telemetry,
  graph: input.graph,
  packs: input.packs,
 };
}
