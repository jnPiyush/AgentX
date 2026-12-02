import * as fs from 'fs';
import * as path from 'path';
import { TaskSnapshot } from './missionControlData';

/** Workflow page: the task's stages, each with the checklist items its bound plan lists for that stage. */
export interface WorkflowTask { readonly text: string; readonly done: boolean; readonly line: number }
export interface WorkflowStage {
 readonly name: string;
 readonly status: string;
 readonly acceptance?: string;
 readonly tasks: readonly WorkflowTask[];
}
export interface Workflow {
 readonly stages: readonly WorkflowStage[];
 readonly planPath?: string;
 readonly plans?: readonly string[];
 /** Checklist items that sit under no stage heading or stage list item. */
 readonly unplaced: readonly WorkflowTask[];
 /** True when the plan has more checklist items than are listed. */
 readonly truncated?: boolean;
 readonly planError?: string;
}

const PLAN_MAX_BYTES = 512 * 1024;
const TASKS_MAX = 400;
const TEXT_MAX = 200;
const LINE_MAX = 2000;
// Linear-time patterns: the rest of the line is trimmed in code, not by backtracking regex tails.
const HEADING = /^ {0,3}(#{1,6})(?:[ \t]+(.*))?$/s;
const LIST_ITEM = /^([ \t]*)(?:[-*+]|\d{1,9}[.)])[ \t]+(.*)$/s;
const CHECKBOX = /^\[([ xX])\][ \t]+/;
// A backtick fence's info string has no backticks, so a line like ```a``` is inline code.
const FENCE = /^[ \t]*(`{3,}(?![^`]*`)|~{3,})/;
// Line breaks as VS Code counts them, so task line numbers match the editor.
const LINE_BREAK = /\r\n|\r|\n/;

const cache = new Map<string, { key: string; workflow: Workflow }>();

function localStageNames(markdown: string): string[] {
 const names = new Set<string>();
 let fence: string | undefined;
 for (const line of markdown.split(LINE_BREAK)) {
  if (line.length > LINE_MAX) {continue;}
  const mark = FENCE.exec(line)?.[1];
  if (fence) {
   if (mark && mark[0] === fence[0] && mark.length >= fence.length) {fence = undefined;}
   continue;
  }
  if (mark) {fence = mark; continue;}
  const heading = HEADING.exec(line);
  if (heading && heading[1].length > 1 && heading[2] && names.size < 64) {
   const name = plain(heading[2]).replace(/^stage\s*:?\s*/i, '').replace(/\s+#+$/, '').slice(0, TEXT_MAX);
   if (name) {names.add(name);}
  }
 }
 return [...names];
}

/** Markdown line text without link targets, code ticks or paired bold markers; identifiers such as __init__ stay. */
function plain(text: string): string {
 return text.replace(/\[([^\]]*)\]\([^)]*\)/g, '$1').replace(/\*\*(\S(?:[^*]*\S)?)\*\*/g, '$1').replace(/`/g, '').trim();
}

/** The stage the text mentions first as a whole word (only at its start when atStart), longest on a tie; hyphens belong to names. */
function stageNamed(text: string, names: readonly string[], atStart: boolean): string | undefined {
 const lower = plain(text).toLowerCase().replace(/^stage\s*:?\s*/, '');
 let best: { name: string; at: number } | undefined;
 for (const name of names) {
  const escaped = name.toLowerCase().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const match = new RegExp(`${atStart ? '^' : '(^|[^a-z0-9-])'}${escaped}($|[^a-z0-9-])`).exec(lower);
  const at = match ? match.index + (atStart ? 0 : match[1].length) : -1;
  if (at >= 0 && (!best || at < best.at || (at === best.at && name.length > best.name.length))) {best = { name, at };}
 }
 return best?.name;
}

/**
 * Checklist items (`- [ ]`, `- [x]`) by stage: an item belongs to the nearest enclosing plain list item that starts with
 * a stage name, else to the nearest heading that names a stage; fenced code and lines over 2,000 characters are skipped.
 */
export function parsePlanTasks(markdown: string, names: readonly string[]): { byStage: Map<string, WorkflowTask[]>; unplaced: WorkflowTask[]; truncated: boolean } {
 const byStage = new Map(names.map((name): [string, WorkflowTask[]] => [name, []]));
 const unplaced: WorkflowTask[] = [];
 const headings: { level: number; stage?: string }[] = [];
 let listStage: { indent: number; stage: string } | undefined;
 let fence: string | undefined;
 let count = 0;
 let truncated = false;
 markdown.split(LINE_BREAK).forEach((line, index) => {
  if (line.length > LINE_MAX) {return;}
  const fenceMark = FENCE.exec(line)?.[1];
  if (fence) {
   if (fenceMark && fenceMark[0] === fence[0] && fenceMark.length >= fence.length) {fence = undefined;}
   return;
  }
  if (fenceMark) {
   fence = fenceMark;
   return;
  }
  const heading = HEADING.exec(line);
  if (heading) {
   const level = heading[1].length;
   while (headings.length && headings[headings.length - 1].level >= level) {headings.pop();}
   headings.push({ level, stage: stageNamed(heading[2] ?? '', names, false) ?? headings[headings.length - 1]?.stage });
   listStage = undefined;
   return;
  }
  const item = LIST_ITEM.exec(line);
  const rest = item?.[2].trimEnd();
  if (!item || !rest) {return;}
  const indent = item[1].replace(/\t/g, '    ').length;
  if (listStage && indent <= listStage.indent) {listStage = undefined;}
  const box = CHECKBOX.exec(rest);
  if (!box) {
   const named = stageNamed(rest, names, true);
   if (named) {listStage = { indent, stage: named };}
   return;
  }
  if (count >= TASKS_MAX) {
   truncated = true;
   return;
  }
  count += 1;
  const stage = listStage?.stage ?? headings[headings.length - 1]?.stage;
  const text = plain(rest.slice(box[0].length)).slice(0, TEXT_MAX);
  (stage ? byStage.get(stage) ?? unplaced : unplaced).push({ text, done: box[1] !== ' ', line: index + 1 });
 });
 return { byStage, unplaced, truncated };
}

/** The plan file inside the workspace (after resolving links), or an error naming why it cannot be used. */
function planFile(root: string, relative: string): string {
 const file = fs.realpathSync(path.resolve(root, relative));
 const inside = path.relative(fs.realpathSync(root), file);
 if (!inside || inside.split(path.sep)[0] === '..' || path.isAbsolute(inside)) {throw new Error('it is outside the workspace');}
 return file;
}

/** Stages of the task with the tasks its plan lists; the stages still show when the plan cannot be read. */
export function readWorkflow(root: string, task: Pick<TaskSnapshot, 'stages' | 'planPath'>): Workflow {
 const stagesOnly = (planError?: string): Workflow => ({ stages: task.stages.map((stage) => ({ ...stage, tasks: [] })), unplaced: [], planError });
 if (!task.planPath) {return stagesOnly();}
 try {
  const file = planFile(root, task.planPath);
  const fd = fs.openSync(file, 'r');
  try {
   const stat = fs.fstatSync(fd);
   if (stat.size > PLAN_MAX_BYTES) {return stagesOnly(`The plan is larger than ${PLAN_MAX_BYTES / 1024} KB, so its tasks are not listed.`);}
   const key = JSON.stringify([stat.mtimeMs, stat.size, task.stages]);
   const cached = cache.get(file);
   if (cached?.key === key) {return cached.workflow;}
    const markdown = fs.readFileSync(fd, 'utf8');
    const inferred = task.stages.length === 0;
    const stageRecords = inferred ? localStageNames(markdown).map((name) => ({ name, status: 'planned' })) : task.stages;
    const { byStage, unplaced, truncated } = parsePlanTasks(markdown, stageRecords.map((stage) => stage.name));
    let active = false;
    const stages = stageRecords.map((stage) => {
     const tasks = byStage.get(stage.name) ?? [];
     const status = !inferred ? stage.status : tasks.length && tasks.every((item) => item.done) ? 'done'
      : !active && tasks.length ? (active = true, 'active') : 'planned';
     return { ...stage, status, tasks };
    }).filter((stage) => !inferred || stage.tasks.length > 0);
    const workflow = { stages, unplaced, truncated };
   cache.set(file, { key, workflow });
   return workflow;
  } finally {
   fs.closeSync(fd);
  }
 } catch (error) {
  return stagesOnly(`The plan's tasks cannot be read: ${error instanceof Error ? error.message : String(error)}`);
 }
}

export function readLocalWorkflow(root: string, preferredPath?: string): Workflow | undefined {
 let candidates: { relative: string; modified: number }[];
 try {
  const directory = planFile(root, path.join('docs', 'execution', 'plans'));
  candidates = fs.readdirSync(directory).filter((name) => /^EXEC-PLAN.*\.md$/i.test(name)).flatMap((name) => {
   const relative = path.join('docs', 'execution', 'plans', name);
   try {
    const stat = fs.statSync(planFile(root, relative));
    return stat.isFile() && stat.size <= PLAN_MAX_BYTES ? [{ relative, modified: stat.mtimeMs }] : [];
   } catch {
    return [];
   }
  });
 } catch {
    candidates = [];
 }
 candidates.sort((left, right) => left.relative.localeCompare(right.relative));
 const plans: string[] = [];
 const workflows = new Map<string, Workflow>();
 for (const candidate of candidates) {
  const workflow = readWorkflow(root, { stages: [], planPath: candidate.relative });
    if (!workflow.planError && (workflow.unplaced.length || workflow.stages.some((stage) => stage.tasks.length))) {
     plans.push(candidate.relative);
     workflows.set(candidate.relative, workflow);
  }
 }
 if (preferredPath) {
    const bound = readWorkflow(root, { stages: [], planPath: preferredPath });
    if (!plans.includes(preferredPath)) {plans.unshift(preferredPath);}
    return { ...bound, planPath: preferredPath, plans };
 }
 if (plans.length === 1) {return { ...workflows.get(plans[0])!, planPath: plans[0], plans };}
 return plans.length ? { stages: [], unplaced: [], plans } : undefined;
}
