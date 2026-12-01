// Pure helpers for voice dictation into text fields (no DOM access, so they can be unit tested).

const BLOCKED_AUTOCOMPLETE = /^(one-time-code|email|tel|username|url|cc-|.*password)/;

// True for plain text boxes and text areas. Skips passwords, emails, phone numbers, dates, numbers, read-only
// or disabled fields, and anything marked data-no-voice (for example a field that has its own mic).
export function isDictatable(el) {
  if (!el || typeof el.tagName !== 'string') return false;
  const tag = el.tagName.toUpperCase();
  if (tag !== 'TEXTAREA' && tag !== 'INPUT') return false;
  if (el.disabled || el.readOnly) return false;
  if (el.dataset && el.dataset.noVoice !== undefined) return false;
  if (tag === 'INPUT') {
    const type = String(el.type || 'text').toLowerCase();
    if (type !== 'text' && type !== 'search') return false;
    if (BLOCKED_AUTOCOMPLETE.test(String(el.autocomplete || '').toLowerCase())) return false;
  }
  return true;
}

// Puts what was heard where the cursor was (replacing any selected text), adding a space where one is needed
// and never going past the field's maxLength (pass 0 or a negative number for no limit).
export function insertSpeech(value = '', start = value.length, end = start, heard = '', maxLength = 0) {
  const text = String(heard).trim();
  const before = value.slice(0, start);
  const after = value.slice(end);
  if (!text) return { value, caret: start };
  const lead = before && !/\s$/.test(before) ? ' ' : '';
  const trail = after && !/^\s/.test(after) ? ' ' : '';
  let inserted = lead + text;
  if (maxLength > 0) {
    const room = Math.max(0, maxLength - before.length - trail.length - after.length);
    inserted = inserted.slice(0, room);
  }
  const used = inserted ? trail : '';
  return { value: before + inserted + used + after, caret: before.length + inserted.length };
}
