import { useEffect, useRef, useState } from 'react';
import { Mic } from './icons.jsx';

const Recognition = typeof window !== 'undefined' ? window.SpeechRecognition || window.webkitSpeechRecognition : undefined;

const ERRORS = {
  'not-allowed': 'Microphone access is blocked. Allow it in your browser\'s site settings to use voice.',
  'service-not-allowed': 'Voice input isn\'t allowed in this browser.',
  'no-speech': "I didn't hear anything. Try again.",
  'audio-capture': 'No microphone was found.',
  network: 'Voice input needs an internet connection.',
};

// Voice to text through the browser's built-in speech recognition. Hidden where the browser lacks it (for example Firefox).
// onTranscript(text, isFinal) is called as words come in; onError(message) when something stops it.
export default function MicButton({ onTranscript, onError, onListening, disabled }) {
  const [listening, setListening] = useState(false);
  const recRef = useRef(null);
  const callbacks = useRef({});
  callbacks.current = { onTranscript, onError, onListening };

  const set = (value) => {
    setListening(value);
    callbacks.current.onListening?.(value);
  };

  useEffect(() => () => recRef.current?.abort(), []);
  useEffect(() => {
    if (disabled) recRef.current?.abort();
  }, [disabled]);

  if (!Recognition) return null;

  const start = () => {
    const rec = new Recognition();
    rec.lang = navigator.language || 'en-US';
    rec.interimResults = true;
    rec.continuous = false;
    rec.onresult = (event) => {
      let text = '';
      let final = true;
      for (const result of event.results) {
        text += result[0].transcript;
        if (!result.isFinal) final = false;
      }
      callbacks.current.onTranscript?.(text, final);
    };
    rec.onerror = (event) => {
      if (event.error === 'aborted') return;
      callbacks.current.onError?.(ERRORS[event.error] || 'Voice input stopped working. Try typing instead.');
    };
    rec.onend = () => {
      if (recRef.current === rec) recRef.current = null;
      set(false);
    };
    recRef.current = rec;
    try {
      rec.start();
      set(true);
    } catch {
      recRef.current = null;
      set(false);
    }
  };

  const toggle = () => {
    if (listening) recRef.current?.stop();
    else {
      callbacks.current.onError?.('');
      start();
    }
  };

  return (
    <button
      type="button"
      className={`mic${listening ? ' mic-on' : ''}`}
      aria-pressed={listening}
      aria-label={listening ? 'Stop listening' : 'Speak your search'}
      onClick={toggle}
      disabled={disabled}
    >
      <Mic />
    </button>
  );
}
