import { useCallback, useEffect, useRef, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { auth } from '../firebase.js';
import { COMMUNITY_NAME } from '../firebase.config.js';
import { useAuth } from '../lib/auth.jsx';
import { useData, useOnline } from '../lib/data.jsx';
import { formatDue } from '../lib/dates.js';
import { Modal } from '../components/ui.jsx';
import { CHAT_ENDPOINT } from './config.js';
import { ChatError, streamChat } from './client.js';
import { buildSystemPrompt } from './prompt.js';
import { SEARCH_RULES, guessFilters, joinSpeech, planSearch, runSearch } from './search.js';
import { chatError } from './messages.js';
import { taskPath } from './tools.js';
import MicButton from './MicButton.jsx';
import { Chevron, SearchIcon, Sparkle } from './icons.jsx';
import './assistant.css';

const SUGGESTIONS = ['What needs a volunteer?', 'Show my tasks', 'Tasks I am doing'];

// One search box for the whole app. The AI reads a plain-language request and picks the filters; the app then
// looks through the data it already has. Nothing here changes any data.
export default function Search() {
  const { user, member } = useAuth();
  const { members, issues, tasks, nameOf } = useData();
  const online = useOnline();
  const { pathname } = useLocation();
  const page = pathname.replace(/\/(tasks\/.*|edit|new)$/, '');

  const [open, setOpen] = useState(false);
  const [draft, setDraft] = useState('');
  const [listening, setListening] = useState(false);
  const [micError, setMicError] = useState('');
  const [busy, setBusy] = useState(false);
  const [outcome, setOutcome] = useState(null); // { text, results, note, ai }

  const dataRef = useRef(null);
  dataRef.current = { uid: user.uid, meName: member.name, members, issues, tasks, nameOf };
  const abortRef = useRef(null);
  const requestRef = useRef(0);
  const fabRef = useRef(null);
  const baseRef = useRef('');

  useEffect(() => () => abortRef.current?.abort(), []);

  const search = useCallback(async (raw) => {
    const text = raw.trim();
    if (!text) return;
    abortRef.current?.abort();
    const controller = new AbortController();
    abortRef.current = controller;
    const id = ++requestRef.current;
    setBusy(true);
    setOutcome(null);

    const ctx = dataRef.current;
    const fallback = (note) => ({ text, results: runSearch(ctx, { query: text, ...guessFilters(text) }), note, ai: false });
    let next;
    try {
      if (!navigator.onLine) throw new ChatError('app/offline');
      const system = `${buildSystemPrompt({ communityName: COMMUNITY_NAME, ...ctx })}\n${SEARCH_RULES}`;
      const token = await auth.currentUser.getIdToken();
      const reply = await streamChat({
        endpoint: CHAT_ENDPOINT,
        token,
        messages: [{ role: 'system', content: system }, { role: 'user', content: text }],
        signal: controller.signal,
        onText: () => {},
      });
      const plan = planSearch(reply);
      next = plan.kind === 'find'
        ? { text, results: runSearch(ctx, plan), note: '', ai: true }
        : { text, results: null, note: plan.text || "I couldn't turn that into a search. Try different words.", ai: true };
    } catch (e) {
      if (e.code === 'chat/stopped') return;
      console.error(e);
      next = fallback(`${chatError(e)} Showing keyword matches instead.`);
    }
    if (id !== requestRef.current) return;
    setOutcome(next);
    setBusy(false);
  }, []);

  const submit = (e) => {
    e?.preventDefault();
    if (busy || listening) return;
    search(draft);
  };

  const close = () => {
    abortRef.current?.abort();
    setBusy(false);
    setOpen(false);
    requestAnimationFrame(() => fabRef.current?.focus());
  };

  const clear = () => {
    abortRef.current?.abort();
    requestRef.current++;
    setBusy(false);
    setOutcome(null);
    setDraft('');
  };

  const onListening = (value) => {
    if (value) baseRef.current = draft;
    setListening(value);
  };
  const onTranscript = (heard) => setDraft(joinSpeech(baseRef.current, heard));

  const results = outcome?.results;
  const total = results ? results.taskTotal + results.issueTotal + results.memberTotal : 0;
  const closeOnNavigate = () => setOpen(false);

  return (
    <>
      <button
        key={page}
        ref={fabRef}
        type="button"
        className="chat-fab"
        aria-haspopup="dialog"
        aria-label="Search"
        onClick={() => setOpen(true)}
      >
        <SearchIcon />
      </button>

      {open && (
        <Modal title="Search" variant="panel" closeLabel="Close" onClose={close}>
          <div className="assistant">
            <form className="search-bar" role="search" onSubmit={submit}>
              <label htmlFor="search-input" className="sr-only">Search tasks, issues and members</label>
              <input
                id="search-input"
                ref={(el) => el?.setAttribute('autofocus', '')}
                className="composer-input search-input"
                type="search"
                data-no-voice
                enterKeyHint="search"
                autoComplete="off"
                placeholder={listening ? 'Listening…' : 'Search or ask, like “what needs a driver?”'}
                value={draft}
                maxLength={300}
                onChange={(e) => setDraft(e.target.value)}
              />
              <MicButton onTranscript={onTranscript} onListening={onListening} onError={setMicError} disabled={busy} />
              <button type="submit" className="send" disabled={!draft.trim() || busy || listening} aria-label="Search">
                <SearchIcon width="18" height="18" />
              </button>
            </form>
            {micError && <p className="composer-note search-note" role="alert">{micError}</p>}
            {!online && <p className="composer-note search-note" role="status">You're offline. Searching works again once you're back online.</p>}

            <div className="assistant-log" aria-live="polite" aria-busy={busy}>
              {!outcome && !busy && (
                <div className="assistant-empty enter">
                  <span className="assistant-spark"><Sparkle width="34" height="34" /></span>
                  <h2 className="headline-sm">Search everything.</h2>
                  <p className="sub">Type or say what you're looking for. Ask in your own words and the assistant finds matching tasks, issues and members.</p>
                  <div className="chips">
                    {SUGGESTIONS.map((s) => (
                      <button key={s} type="button" className="chip" disabled={!online || busy} onClick={() => { setDraft(s); search(s); }}>{s}</button>
                    ))}
                  </div>
                </div>
              )}

              {busy && (
                <div className="typing" role="status" aria-label="Searching">
                  <span /><span /><span />
                </div>
              )}

              {outcome && !busy && (
                <div className="results">
                  <div className="results-head">
                    <p className="results-title">
                      {outcome.ai && <Sparkle width="16" height="16" />}
                      {results ? `${total} result${total === 1 ? '' : 's'} for “${outcome.text}”` : `“${outcome.text}”`}
                    </p>
                    <button type="button" className="textlink small" onClick={clear}>Clear</button>
                  </div>
                  {outcome.note && <p className="results-note" role={results ? 'status' : undefined}>{outcome.note}</p>}
                  {results && <Filters results={results} />}
                  {results && total === 0 && <p className="results-note">No matches. Try different words.</p>}

                  {results?.tasks.length > 0 && (
                    <Section title="Tasks" shown={results.tasks.length} total={results.taskTotal}>
                      {results.tasks.map((t) => (
                        <li key={t.id}>
                          <Link className="result-row" to={taskPath(t)} onClick={closeOnNavigate}>
                            <span className="result-main">
                              <span className="result-title">{t.title}</span>
                              <span className="result-sub">{t.issue} · {t.statusLabel} · {t.heldBy === 'no one' ? 'needs someone' : `held by ${t.heldBy}`}{t.dueDate ? ` · ${formatDue(t.dueDate)}` : ''}</span>
                            </span>
                            <Chevron />
                          </Link>
                        </li>
                      ))}
                    </Section>
                  )}
                  {results?.issues.length > 0 && (
                    <Section title="Issues" shown={results.issues.length} total={results.issueTotal}>
                      {results.issues.map((i) => (
                        <li key={i.id}>
                          <Link className="result-row" to={`/issues/${i.id}`} onClick={closeOnNavigate}>
                            <span className="result-main">
                              <span className="result-title">{i.title}</span>
                              <span className="result-sub">{i.statusLabel}</span>
                            </span>
                            <Chevron />
                          </Link>
                        </li>
                      ))}
                    </Section>
                  )}
                  {results?.members.length > 0 && (
                    <Section title="Members" shown={results.members.length} total={results.memberTotal}>
                      {results.members.map((m) => (
                        <li key={m.id}>
                          <Link className="result-row" to={`/members/${m.id}`} onClick={closeOnNavigate}>
                            <span className="result-main">
                              <span className="result-title">{m.name}</span>
                              {m.email && <span className="result-sub">{m.email}</span>}
                            </span>
                            <Chevron />
                          </Link>
                        </li>
                      ))}
                    </Section>
                  )}
                </div>
              )}
            </div>
          </div>
        </Modal>
      )}
    </>
  );
}

function Filters({ results }) {
  const parts = [];
  if (results.terms.length) parts.push(`matching “${results.terms.join(' ')}”`);
  if (results.scope === 'needs_someone') parts.push('needing someone');
  if (results.scope === 'mine') parts.push('yours');
  if (results.status) parts.push(`marked ${results.status === 'todo' ? 'to do' : results.status}`);
  if (!parts.length) return null;
  return <p className="results-note">Looked for tasks {parts.join(', ')}.</p>;
}

function Section({ title, shown, total, children }) {
  return (
    <section className="result-section">
      <h3 className="result-heading">{title}</h3>
      <ul className="result-list">{children}</ul>
      {total > shown && <p className="results-note">Showing {shown} of {total}.</p>}
    </section>
  );
}
