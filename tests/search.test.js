import test from 'node:test';
import assert from 'node:assert/strict';
import { guessFilters, joinSpeech, keywords, planSearch, runSearch, RESULT_LIMIT } from '../src/assistant/search.js';

const issues = [
  { id: 'i1', title: 'Winter coat drive', description: 'Coats for kids', status: 'in_progress' },
  { id: 'i2', title: 'Garden cleanup', description: '', status: 'open' },
];
const tasks = [
  { id: 't1', issueId: 'i1', title: 'Arrange pickup truck', description: 'Need a driver', status: 'todo', assigneeId: null, dueDate: '2026-12-20' },
  { id: 't2', issueId: 'i1', title: 'Sort coats by size', description: '', status: 'doing', assigneeId: 'me', dueDate: '2026-12-10' },
  { id: 't3', issueId: 'i2', title: 'Clear winter debris', description: '', status: 'done', assigneeId: 'other', dueDate: null },
  { id: 't4', issueId: 'gone', title: 'Orphan task', description: '', status: 'todo', assigneeId: null, dueDate: null },
];
const members = [{ id: 'me', name: 'Maria Alvarez', email: 'maria@example.com', phone: '(555) 301-1000' }, { id: 'other', name: 'Tom Brennan', email: 'tom@example.com', phone: '' }];
const nameOf = (id) => members.find((m) => m.id === id)?.name || 'a former member';
const ctx = { uid: 'me', tasks, issues, members, nameOf };
const ids = (list) => list.map((x) => x.id);

test('keywords drop filler words', () => {
  assert.deepEqual(keywords('What tasks need a driver?'), ['driver']);
  assert.deepEqual(keywords('Show me my tasks'), []);
});

test('guessFilters reads simple intent', () => {
  assert.equal(guessFilters('what needs a volunteer?').scope, 'needs_someone');
  assert.equal(guessFilters('show my tasks').scope, 'mine');
  assert.equal(guessFilters('tasks I am doing').status, 'doing');
  assert.deepEqual(guessFilters('garden'), { scope: 'all', status: null });
});

test('needs_someone excludes held and done tasks, and tasks whose issue is gone', () => {
  const r = runSearch(ctx, { scope: 'needs_someone' });
  assert.deepEqual(ids(r.tasks), ['t1']);
});

test('mine and status filters', () => {
  assert.deepEqual(ids(runSearch(ctx, { scope: 'mine' }).tasks), ['t2']);
  assert.deepEqual(ids(runSearch(ctx, { status: 'done' }).tasks), ['t3']);
});

test('text matches title, description and issue title; every word must match', () => {
  assert.deepEqual(ids(runSearch(ctx, { query: 'driver' }).tasks), ['t1']);
  assert.deepEqual(ids(runSearch(ctx, { query: 'winter' }).tasks), ['t2', 't1', 't3']);
  assert.deepEqual(ids(runSearch(ctx, { query: 'winter debris' }).tasks), ['t3']);
});

test('tasks sort by status then soonest due date', () => {
  const r = runSearch(ctx, {});
  assert.deepEqual(ids(r.tasks), ['t2', 't1', 't3']);
});

test('issues and members are searched only for plain keyword searches', () => {
  const plain = runSearch(ctx, { query: 'garden' });
  assert.deepEqual(ids(plain.issues), ['i2']);
  const maria = runSearch(ctx, { query: 'maria' });
  assert.deepEqual(ids(maria.members), ['me']);
  const mine = runSearch(ctx, { query: 'garden', scope: 'mine' });
  assert.equal(mine.issues.length, 0);
});

test('holder text: you, a name, or no one', () => {
  const r = runSearch(ctx, {});
  const by = Object.fromEntries(r.tasks.map((t) => [t.id, t.heldBy]));
  assert.deepEqual(by, { t1: 'no one', t2: 'you', t3: 'Tom Brennan' });
});

test('results are capped but the total is kept', () => {
  const many = Array.from({ length: RESULT_LIMIT + 5 }, (_, i) => ({ id: `x${i}`, issueId: 'i1', title: `Task ${i}`, description: '', status: 'todo', assigneeId: null, dueDate: null }));
  const r = runSearch({ ...ctx, tasks: many }, {});
  assert.equal(r.tasks.length, RESULT_LIMIT);
  assert.equal(r.taskTotal, RESULT_LIMIT + 5);
});

test('planSearch accepts only find_tasks and survives bad arguments', () => {
  const plan = planSearch({ toolCalls: [{ name: 'find_tasks', arguments: '{"query":" truck ","scope":"needs_someone","status":"todo"}' }] });
  assert.deepEqual(plan, { kind: 'find', query: 'truck', scope: 'needs_someone', status: 'todo' });
  assert.deepEqual(planSearch({ toolCalls: [{ name: 'find_tasks', arguments: '{oops' }] }), { kind: 'find', query: '', scope: 'all', status: null });
  assert.deepEqual(planSearch({ toolCalls: [{ name: 'find_tasks', arguments: '{"scope":"everyone","status":"nope"}' }] }), { kind: 'find', query: '', scope: 'all', status: null });
  assert.equal(planSearch({ toolCalls: [{ name: 'take_task', arguments: '{"task_id":"t1"}' }] }).kind, 'text');
  assert.deepEqual(planSearch({ content: ' Hello! ', toolCalls: [] }), { kind: 'text', text: 'Hello!' });
});

test('joinSpeech appends what was heard to what was typed', () => {
  assert.equal(joinSpeech('', 'hello'), 'hello');
  assert.equal(joinSpeech('find ', 'trucks'), 'find trucks');
  assert.equal(joinSpeech('typed', ''), 'typed');
});
