import test from 'node:test';
import assert from 'node:assert/strict';
import { insertSpeech, isDictatable } from '../src/lib/dictation.js';

const input = (over = {}) => ({ tagName: 'INPUT', type: 'text', autocomplete: '', disabled: false, readOnly: false, dataset: {}, ...over });

test('plain text boxes and text areas can be dictated into', () => {
  assert.equal(isDictatable(input()), true);
  assert.equal(isDictatable(input({ type: 'search' })), true);
  assert.equal(isDictatable({ tagName: 'TEXTAREA', dataset: {} }), true);
  assert.equal(isDictatable(input({ autocomplete: 'name' })), true);
});

test('passwords, emails, phones, dates, numbers and other types are skipped', () => {
  for (const type of ['password', 'email', 'tel', 'date', 'number', 'url', 'file', 'checkbox', 'radio', 'color']) {
    assert.equal(isDictatable(input({ type })), false, type);
  }
  assert.equal(isDictatable(input({ autocomplete: 'email' })), false);
  assert.equal(isDictatable(input({ autocomplete: 'one-time-code' })), false);
});

test('disabled, read-only, opted-out and non-field elements are skipped', () => {
  assert.equal(isDictatable(input({ disabled: true })), false);
  assert.equal(isDictatable(input({ readOnly: true })), false);
  assert.equal(isDictatable(input({ dataset: { noVoice: '' } })), false);
  assert.equal(isDictatable({ tagName: 'SELECT', dataset: {} }), false);
  assert.equal(isDictatable({ tagName: 'DIV', dataset: {} }), false);
  assert.equal(isDictatable(null), false);
});

test('speech goes at the cursor with spaces where needed', () => {
  assert.deepEqual(insertSpeech('', 0, 0, 'hello there'), { value: 'hello there', caret: 11 });
  assert.deepEqual(insertSpeech('Fix the', 7, 7, 'roof'), { value: 'Fix the roof', caret: 12 });
  assert.deepEqual(insertSpeech('Fix the ', 8, 8, 'roof'), { value: 'Fix the roof', caret: 12 });
  assert.deepEqual(insertSpeech('Fix roof', 4, 4, 'the'), { value: 'Fix the roof', caret: 7 });
});

test('selected text is replaced and empty speech changes nothing', () => {
  assert.deepEqual(insertSpeech('Fix the old roof', 8, 11, 'new'), { value: 'Fix the new roof', caret: 11 });
  assert.deepEqual(insertSpeech('abc', 1, 1, '   '), { value: 'abc', caret: 1 });
});

test('maxLength is respected', () => {
  const r = insertSpeech('Hi', 2, 2, 'there my friend', 10);
  assert.equal(r.value.length, 10);
  assert.equal(r.value, 'Hi there m');
  assert.equal(insertSpeech('1234567890', 10, 10, 'more', 10).value, '1234567890');
  assert.equal(insertSpeech('ab cd', 2, 2, 'xx', 5).value, 'ab cd');
});
