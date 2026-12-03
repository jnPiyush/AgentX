/** Mission Control CLI reads: parse `frontier task` and `frontier loop status` JSON and pick exactly one next step. */

export interface TaskStage {
 readonly name: string;
 readonly status: string;
 readonly acceptance?: string;
}

/** The parts of `frontier task show -Id <id> -Json` that Mission Control shows. */
export interface TaskSnapshot {
 readonly id: string;
 readonly title: string;
 readonly revision: number;
 readonly planPath?: string;
 readonly planRevision?: number;
 readonly planStatus: string;
 readonly stages: readonly TaskStage[];
}

export interface LoopReview {
 readonly verdict: string;
 readonly high: number;
 readonly medium: number;
}

export interface LoopIteration {
 readonly iteration: number;
 readonly summary: string;
 readonly outcome?: string;
 readonly at?: string;
 readonly review?: LoopReview;
}

/** The parts of `frontier loop status --json` that Mission Control shows; status 'none' means no loop. */
export interface LoopSnapshot {
 readonly active: boolean;
 readonly status: string;
 readonly iteration: number;
 readonly minIterations: number;
 readonly maxIterations: number;
 readonly lastReview?: LoopReview;
 readonly reviewIsLatest: boolean;
 readonly history: readonly LoopIteration[];
}

export interface CliFailure {
 readonly ok: false;
 readonly short: string;
 readonly full: string;
}

export type CliRead<T> = { readonly ok: true; readonly value: T } | CliFailure;

export interface NextAction {
 readonly label: string;
 readonly command?: string;
 readonly action?: 'workbench.action.chat.open';
 readonly why: string;
}

export interface LocalWorkSummary {
 readonly issueCount: number;
 readonly plan?: { readonly total: number; readonly done: number; readonly truncated?: boolean };
}

type JsonObject = Record<string, unknown>;

const SHORT_REASON_MAX = 60;
const HISTORY_MAX = 50;
const TASK_ID = /^[a-z0-9][a-z0-9-]{2,63}$/;

function isObject(value: unknown): value is JsonObject {
 return !!value && typeof value === 'object' && !Array.isArray(value);
}

function toCount(value: unknown): number {
 return typeof value === 'number' && Number.isFinite(value) ? value : 0;
}

function truncate(text: string, max: number): string {
 return text.length > max ? `${text.slice(0, max - 3)}...` : text;
}

function parseObject(output: string, command: string): JsonObject {
 let value: unknown;
 try {
  value = JSON.parse(output.replace(/^\uFEFF/, '').trim());
 } catch {
  throw new Error(`${command} returned unreadable JSON`);
 }
 if (!isObject(value)) {
  throw new Error(`${command} returned unexpected JSON`);
 }
 return value;
}

function toReview(value: unknown): LoopReview | undefined {
 return isObject(value) && typeof value.verdict === 'string'
  ? { verdict: value.verdict, high: toCount(value.high), medium: toCount(value.medium) }
  : undefined;
}

/** Id of the most recently updated open task in `task list -Json` output; undefined when none is open. */
export function pickOpenTaskId(output: string): string | undefined {
 const list = parseObject(output, 'task list');
 if (list.ok !== true || !Array.isArray(list.tasks)) {
  throw new Error('task list returned unexpected JSON');
 }
 const open = list.tasks
  .filter(isObject)
  .filter((task) => task.open === true && typeof task.id === 'string' && TASK_ID.test(task.id))
  .sort((left, right) => String(right.updatedAt ?? '').localeCompare(String(left.updatedAt ?? '')));
 return open.length > 0 ? String(open[0].id) : undefined;
}

export function parseTaskShow(output: string): TaskSnapshot {
 const result = parseObject(output, 'task show');
 const task = result.task;
 if (result.ok !== true || !isObject(task) || typeof task.id !== 'string' || typeof task.title !== 'string'
  || typeof task.revision !== 'number' || !Array.isArray(task.stages) || typeof result.planStatus !== 'string') {
  throw new Error('task show returned unexpected JSON');
 }
 const plan = isObject(task.plan) ? task.plan : undefined;
 return {
  id: task.id,
  title: task.title,
  revision: task.revision,
  planPath: typeof plan?.path === 'string' ? plan.path : undefined,
  planRevision: typeof plan?.revision === 'number' ? plan.revision : undefined,
  planStatus: result.planStatus,
  stages: task.stages.filter(isObject).map((stage) => ({
   name: String(stage.name ?? '?'),
   status: String(stage.status ?? 'unknown'),
   acceptance: isObject(stage.acceptance) && typeof stage.acceptance.state === 'string' ? stage.acceptance.state : undefined,
  })),
 };
}

export function parseLoopStatus(output: string): LoopSnapshot {
 const state = parseObject(output, 'loop status');
 if (typeof state.active !== 'boolean') {
  throw new Error('loop status returned unexpected JSON');
 }
 const entries = Array.isArray(state.history) ? state.history.filter(isObject) : [];
 const history: LoopIteration[] = entries.map((entry) => ({
  iteration: toCount(entry.iteration),
  summary: typeof entry.summary === 'string' ? entry.summary : '',
  outcome: typeof entry.outcome === 'string' ? entry.outcome : undefined,
  at: typeof entry.timestamp === 'string' ? entry.timestamp : undefined,
  review: toReview(entry.review),
 }));
 const lastIndex = history.map((entry) => entry.review !== undefined).lastIndexOf(true);
 return {
  active: state.active,
  status: typeof state.status === 'string' ? state.status : state.active ? 'active' : 'none',
  iteration: toCount(state.iteration),
  minIterations: toCount(state.minIterations),
  maxIterations: toCount(state.maxIterations),
  lastReview: lastIndex >= 0 ? history[lastIndex].review : undefined,
  reviewIsLatest: lastIndex >= 0 && lastIndex === history.length - 1,
  history: history.slice(-HISTORY_MAX),
 };
}

/** Short reason for display (<= 60 characters) and the full reason for the tooltip. */
export function describeCliError(command: string, error: unknown): CliFailure {
 const message = (error instanceof Error ? error.message : String(error)).trim() || 'unknown error';
 const exit = /exit code (-?\d+|null)/.exec(message);
 const short = /timed out/i.test(message) ? `${command} timed out`
  : exit ? `${command} exited with code ${exit[1]}`
  : message.split('\n')[0];
 return { ok: false, short: truncate(short, SHORT_REASON_MAX), full: `frontier ${command} failed: ${message}` };
}

/** True when the latest iteration carries an approved review with zero high and medium findings. */
export function hasApprovedReview(loop: LoopSnapshot): boolean {
 const review = loop.reviewIsLatest ? loop.lastReview : undefined;
 return !!review && review.verdict === 'approved' && review.high === 0 && review.medium === 0;
}

/** Exactly one next step, derived from the task and loop reads; it is shown, never run. */
export function computeNextAction(task: CliRead<TaskSnapshot | undefined>, loop: CliRead<LoopSnapshot>, work?: LocalWorkSummary): NextAction {
 if (!task.ok) {
  return { label: 'Diagnose the CLI', command: 'frontier diagnose', why: 'Task records could not be read; the diagnosis names the cause.' };
 }
 if (!task.value) {
  if (!loop.ok) {
   return { label: 'Diagnose the CLI', command: 'frontier diagnose', why: 'Loop status could not be read; the diagnosis names the cause.' };
  }
  const state = loop.value;
  const why = state.status === 'complete' ? 'The quality loop is complete. Continue in chat for sign-off.'
   : state.active && state.iteration >= state.minIterations && hasApprovedReview(state) ? 'The latest review is approved. Continue in chat to complete the quality loop.'
    : state.active && state.iteration >= state.minIterations ? 'An independent review is needed. Continue in chat to review the work.'
     : state.active ? `Continue the work in chat; quality loop iteration ${state.iteration} is below the minimum of ${state.minIterations}.`
      : work?.plan && work.plan.done === work.plan.total && !work.plan.truncated ? 'The execution plan checklist is done. Continue in chat for an independent review.'
      : work?.plan ? `Continue the execution plan in chat (${work.plan.done} of ${work.plan.total}${work.plan.truncated ? '+' : ''} items done).`
       : work?.issueCount ? `Continue in chat to plan the work for ${work.issueCount} open issue(s).`
        : 'Describe the work in chat to get started.';
  return {
   label: 'Open chat',
   action: 'workbench.action.chat.open',
   why,
  };
 }
 if (task.value.planStatus === 'changed') {
  return {
   label: 'Reconcile the plan',
   command: `frontier task reconcile -Id ${task.value.id} -ExpectedRevision ${task.value.revision}`,
   why: 'The plan changed after approval; once it is re-approved, reconcile so stage acceptance matches it.',
  };
 }
 if (!loop.ok) {
  return { label: 'Diagnose the CLI', command: 'frontier diagnose', why: 'Loop status could not be read; the diagnosis names the cause.' };
 }
 const state = loop.value;
 if (!state.active) {
  return { label: 'No action needed', why: 'The task and quality loop need no step right now.' };
 }
 if (state.iteration < state.minIterations) {
  return {
   label: 'Record a loop iteration',
   command: 'frontier loop iterate -s <summary> -e <evidence>',
   why: `Iteration ${state.iteration} is below the minimum of ${state.minIterations}.`,
  };
 }
 if (!hasApprovedReview(state)) {
  return {
   label: 'Record a review iteration',
   command: 'frontier loop iterate -s <summary> -e <evidence> --verdict <approved|changes-requested> --reviewer <id> --high <n> --medium <n>',
   why: 'The latest iteration has no approved review with zero high and medium findings.',
  };
 }
 return {
  label: 'Complete the loop',
  command: 'frontier loop complete -s <summary> -e <evidence>',
  why: `Iteration ${state.iteration} meets the minimum of ${state.minIterations} and carries an approved review.`,
 };
}
