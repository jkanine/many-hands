import { useEffect } from 'react';
import { insertSpeech, isDictatable } from '../lib/dictation.js';
import './voice.css';

const Recognition = typeof window !== 'undefined' ? window.SpeechRecognition || window.webkitSpeechRecognition : undefined;

const SIZE = 36;
const PAD = 8;
const MIC_SVG =
  '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
  '<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0"/><path d="M12 18v3"/></svg>';

const ERRORS = {
  'not-allowed': "Microphone access is blocked. Allow it in your browser's site settings.",
  'service-not-allowed': "Voice input isn't allowed in this browser.",
  'no-speech': "I didn't hear anything. Try again.",
  'audio-capture': 'No microphone was found.',
  network: 'Voice input needs an internet connection.',
};

// Adds a small mic button to whichever text box or text area has focus, anywhere in the app. Speech is typed into
// the field as if the person had typed it, so every form's own validation and saving work unchanged.
// Fields can opt out with the data-no-voice attribute. Nothing is added in browsers without speech recognition.
export default function VoiceDictation() {
  useEffect(() => {
    if (!Recognition) return undefined;

    let field = null;
    let btn = null;
    let rec = null;
    let observer = null;
    let savedPadding = '';

    const setListening = (on) => {
      if (!btn) return;
      btn.setAttribute('aria-pressed', String(on));
      btn.setAttribute('aria-label', on ? 'Stop dictating' : 'Dictate into this field');
    };
    const showError = (message) => {
      if (!btn) return;
      if (message) btn.setAttribute('data-error', message);
      else btn.removeAttribute('data-error');
    };

    // Sets a field's value the way typing would, so React's onChange runs.
    const write = (el, value, caret) => {
      const proto = el instanceof HTMLTextAreaElement ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
      Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, value);
      el.dispatchEvent(new Event('input', { bubbles: true }));
      try {
        el.setSelectionRange(caret, caret);
      } catch {
        // Some input types have no selection; the text is still in place.
      }
    };

    const place = () => {
      if (!field || !btn) return;
      if (!field.isConnected) {
        detach();
        return;
      }
      const f = field.getBoundingClientRect();
      const op = btn.offsetParent;
      let originX = -window.scrollX;
      let originY = -window.scrollY;
      if (op && op !== document.body && op !== document.documentElement) {
        const r = op.getBoundingClientRect();
        originX = r.left + op.clientLeft - op.scrollLeft;
        originY = r.top + op.clientTop - op.scrollTop;
      }
      const tall = field.tagName === 'TEXTAREA';
      btn.style.left = `${f.right - originX - SIZE - PAD}px`;
      btn.style.top = `${f.top - originY + (tall ? PAD : (f.height - SIZE) / 2)}px`;
    };

    const stop = () => {
      if (rec) {
        const r = rec;
        rec = null;
        r.onend = null;
        r.onerror = null;
        r.onresult = null;
        r.abort();
      }
      setListening(false);
    };

    function detach() {
      stop();
      observer?.disconnect();
      observer = null;
      if (field) field.style.paddingRight = savedPadding;
      btn?.remove();
      field = null;
      btn = null;
    }

    const start = () => {
      if (!field) return;
      const el = field;
      const span = {
        value: el.value,
        start: el.selectionStart ?? el.value.length,
        end: el.selectionEnd ?? el.value.length,
      };
      const r = new Recognition();
      rec = r;
      r.lang = navigator.language || 'en-US';
      r.interimResults = true;
      r.continuous = !window.matchMedia('(pointer: coarse)').matches;
      r.onresult = (event) => {
        let heard = '';
        for (const result of event.results) heard += result[0].transcript;
        const next = insertSpeech(span.value, span.start, span.end, heard, el.maxLength);
        write(el, next.value, next.caret);
      };
      r.onerror = (event) => {
        if (event.error === 'aborted') return;
        showError(ERRORS[event.error] || 'Voice input stopped working. Try typing instead.');
      };
      r.onend = () => {
        if (rec === r) rec = null;
        setListening(false);
      };
      try {
        r.start();
        setListening(true);
      } catch {
        rec = null;
        setListening(false);
      }
    };

    const attach = (el) => {
      if (el === field) return;
      detach();
      field = el;
      savedPadding = el.style.paddingRight;
      el.style.paddingRight = `${SIZE + PAD * 2}px`;
      btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'voice-mic';
      btn.innerHTML = MIC_SVG;
      btn.setAttribute('aria-pressed', 'false');
      btn.setAttribute('aria-label', 'Dictate into this field');
      // Keep the cursor in the text box when the mic is clicked.
      btn.addEventListener('mousedown', (e) => e.preventDefault());
      btn.addEventListener('click', () => {
        if (rec) {
          rec.stop();
        } else {
          showError('');
          start();
        }
      });
      el.parentElement.append(btn);
      place();
      new ResizeObserver(place).observe(el);
      // Drop the mic if the field is removed from the page while it is showing.
      observer = new MutationObserver(() => {
        if (field && !field.isConnected) detach();
      });
      observer.observe(document.body, { childList: true, subtree: true });
    };

    const onFocusIn = (e) => {
      if (e.target === btn) return;
      if (isDictatable(e.target) && e.target.parentElement) attach(e.target);
      else detach();
    };

    document.addEventListener('focusin', onFocusIn);
    window.addEventListener('resize', place);
    document.addEventListener('scroll', place, true);
    document.addEventListener('animationend', place, true);
    document.addEventListener('transitionend', place, true);
    document.addEventListener('input', place, true);
    return () => {
      document.removeEventListener('focusin', onFocusIn);
      window.removeEventListener('resize', place);
      document.removeEventListener('scroll', place, true);
      document.removeEventListener('animationend', place, true);
      document.removeEventListener('transitionend', place, true);
      document.removeEventListener('input', place, true);
      detach();
    };
  }, []);

  return null;
}
