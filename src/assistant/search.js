// Pure search helpers for the assistant's search box (no Firebase or React, so they can be unit tested).
// The AI step turns a plain-language request into filters; these functions apply the filters to the data
// the app has already loaded. When the AI isn't available, guessFilters() gives a rough local fallback.
import { filterIssues, filterMembers } from '../lib/filter.js';

export const RESULT_LIMIT = 25;
export const TASK_STATUS = { todo: 'To do', doing: 'Doing', done: 'Done' };
const ISSUE_STATUS = { open: 'Open', in_progress: 'In progress', resolved: 'Resolved' };

// Words that describe the request rather than what is being looked for.
const STOP = new Set((
  'a an the of for to and or in on at is are was were be what which who whom whose show me find list get give ' +
  'my mine our i we you please can could would do does did have has any all some still that this with about ' +
  'tasks task issues issue members member people person need needs needed needing someone anyone anybody ' +
  'volunteer volunteers help helper open unassigned unclaimed nobody status doing done todo'
).split(' '));

export const words = (text = '') => String(text).toLowerCase().split(/[^a-z0-9']+/).filter(Boolean);
export const keywords = (text = '') => words(text).filter((w) => !STOP.has(w));

// Rough intent detection used when the AI can't be reached.
export function guessFilters(text = '') {
  const t = String(text).toLowerCase();
  let scope = 'all';
  if (/\b(my|mine|i'm|i am|assigned to me)\b/.test(t)) scope = 'mine';
  if (/\b(need|needs|needing)\b.*\b(volunteer|volunteers|someone|anyone|help|person|people)\b|\b(unassigned|unclaimed|nobody|no one|up for grabs|open tasks?)\b/.test(t)) scope = 'needs_someone';
  let status = null;
  if (/\b(done|finished|completed)\b/.test(t)) status = 'done';
  else if (/\b(doing|in progress|started|working on)\b/.test(t)) status = 'doing';
  else if (/\b(to ?do|not started|haven'?t started)\b/.test(t)) status = 'todo';
  return { scope, status };
}

const isScope = (v) => v === 'needs_someone' || v === 'mine' || v === 'all';

// Safely reads the model's tool call. Only find_tasks is honored; this box never changes anything.
export function planSearch({ content = '', toolCalls = [] } = {}) {
  const call = toolCalls.find((c) => c.name === 'find_tasks');
  if (!call) return { kind: 'text', text: String(content).trim() };
  let args = {};
  try {
    const parsed = JSON.parse(call.arguments || '{}');
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) args = parsed;
  } catch {
    // Bad JSON from the model: treat it as no filters.
  }
  return {
    kind: 'find',
    query: typeof args.query === 'string' ? args.query.trim() : '',
    scope: isScope(args.scope) ? args.scope : 'all',
    status: TASK_STATUS[args.status] ? args.status : null,
  };
}

const STATUS_ORDER = { doing: 0, todo: 1, done: 2 };
function byUrgency(a, b) {
  if (a.status !== b.status) return STATUS_ORDER[a.status] - STATUS_ORDER[b.status];
  if (a.dueDate !== b.dueDate) {
    if (!a.dueDate) return 1;
    if (!b.dueDate) return -1;
    return a.dueDate < b.dueDate ? -1 : 1;
  }
  return a.title.localeCompare(b.title);
}

// ctx: { uid, tasks, issues, members, nameOf }. filters: { query, scope, status }.
export function runSearch(ctx, { query = '', scope = 'all', status = null } = {}) {
  const terms = keywords(query);
  const issueById = new Map(ctx.issues.map((i) => [i.id, i]));
  const holder = (task) => (task.assigneeId === ctx.uid ? 'you' : task.assigneeId ? ctx.nameOf(task.assigneeId) : 'no one');

  const matched = [];
  for (const task of ctx.tasks) {
    const issue = issueById.get(task.issueId);
    if (!issue) continue; // left behind by a deleted issue; nobody can open it
    if (scope === 'needs_someone' && (task.assigneeId || task.status === 'done')) continue;
    if (scope === 'mine' && task.assigneeId !== ctx.uid) continue;
    if (status && task.status !== status) continue;
    const text = `${task.title} ${task.description || ''} ${issue.title}`.toLowerCase();
    if (!terms.every((w) => text.includes(w))) continue;
    matched.push({
      id: task.id,
      issueId: task.issueId,
      title: task.title,
      issue: issue.title,
      status: task.status,
      statusLabel: TASK_STATUS[task.status] || task.status,
      heldBy: holder(task),
      dueDate: task.dueDate || null,
    });
  }
  matched.sort(byUrgency);

  // Issues and members only make sense for a plain "find this word" search, not "my tasks" style requests.
  const wide = scope === 'all' && !status && terms.length > 0;
  const issues = wide ? filterIssues(ctx.issues, { view: 'all', search: terms.join(' ') }) : [];
  const people = wide ? filterMembers(ctx.members, terms.join(' ')) : [];

  return {
    terms,
    scope,
    status,
    tasks: matched.slice(0, RESULT_LIMIT),
    taskTotal: matched.length,
    issues: issues.slice(0, RESULT_LIMIT).map((i) => ({ id: i.id, title: i.title, statusLabel: ISSUE_STATUS[i.status] || i.status })),
    issueTotal: issues.length,
    members: people.slice(0, RESULT_LIMIT).map((m) => ({ id: m.id, name: m.name, email: m.email || '' })),
    memberTotal: people.length,
  };
}

// Instructions added after the app's normal prompt. They override its "assistant" role for this box.
export const SEARCH_RULES = [
  '',
  'SEARCH MODE (this overrides everything above about taking actions).',
  'You are only a search box. Do not propose or call take_task, set_my_task_status or add_comment.',
  'Turn the member\'s request into exactly one find_tasks call and write no other text.',
  '- query: one or two words that actually appear in task or issue titles or descriptions in the community data (use the data to pick the closest real word, e.g. "truck" for a request about drivers). Leave it out if the request is only about who holds tasks or their status.',
  '- scope: needs_someone for what needs a volunteer, mine for the member\'s own tasks, otherwise all.',
  '- status: only if the member asked for tasks that are to do, doing or done.',
  'If the request is not a search (for example, a greeting), answer in one short sentence and do not call a tool.',
].join('\n');

// Appends what was heard to what was already typed.
export const joinSpeech = (base = '', heard = '') => {
  const a = String(base).trimEnd();
  const b = String(heard).trim();
  return a && b ? `${a} ${b}` : a || b;
};
