import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

class SpeechInsert {
  SpeechInsert(this.text, this.caret);
  final String text;
  final int caret;
}

/// Puts what was heard where the cursor was (replacing any selected text), adds a space where needed,
/// and never goes past maxLength (0 means no limit).
SpeechInsert insertSpeech(String value, int start, int end, String heard, {int maxLength = 0}) {
  final text = heard.trim();
  if (text.isEmpty) return SpeechInsert(value, start);
  final before = value.substring(0, start);
  final after = value.substring(end);
  final lead = before.isNotEmpty && !RegExp(r'\s$').hasMatch(before) ? ' ' : '';
  final trail = after.isNotEmpty && !RegExp(r'^\s').hasMatch(after) ? ' ' : '';
  var inserted = lead + text;
  if (maxLength > 0) {
    final room = math.max(0, maxLength - before.length - trail.length - after.length);
    if (inserted.length > room) inserted = inserted.substring(0, room);
  }
  final used = inserted.isEmpty ? '' : trail;
  return SpeechInsert(before + inserted + used + after, before.length + inserted.length);
}

/// One speech recognizer shared by every text field; only one field listens at a time.
class _Engine {
  static final SpeechToText stt = SpeechToText();
  static bool _ready = false;
  static _VoiceTextFieldState? active;

  static Future<bool> ensure() async {
    if (_ready) return true;
    try {
      _ready = await stt.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') active?._ended();
        },
        onError: (error) => active?._failed(error.errorMsg),
      );
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }
}

/// A text field with a mic button: tap it and speak, and the words are typed in for you.
class VoiceTextField extends StatefulWidget {
  const VoiceTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.maxLength,
    this.minLines,
    this.maxLines = 1,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.textInputAction,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final int? maxLength;
  final int? minLines;
  final int maxLines;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final TextInputAction? textInputAction;

  @override
  State<VoiceTextField> createState() => _VoiceTextFieldState();
}

class _VoiceTextFieldState extends State<VoiceTextField> {
  bool _listening = false;
  String _base = '';
  int _start = 0;
  int _end = 0;

  Future<void> _toggle() async {
    if (_listening) {
      await _Engine.stt.stop();
      _ended();
      return;
    }
    final ok = await _Engine.ensure();
    if (!mounted) return;
    if (!ok) {
      _say('Voice input isn\'t available. Check that the microphone is allowed for this app.');
      return;
    }
    _Engine.active?._ended();
    final c = widget.controller;
    final sel = c.selection;
    _base = c.text;
    _start = sel.isValid ? sel.start : _base.length;
    _end = sel.isValid ? sel.end : _start;
    if (_start > _end) {
      final t = _start;
      _start = _end;
      _end = t;
    }
    _Engine.active = this;
    setState(() => _listening = true);
    await _Engine.stt.listen(onResult: (result) {
      if (!mounted) return;
      final next = insertSpeech(_base, _start, _end, result.recognizedWords, maxLength: widget.maxLength ?? 0);
      widget.controller.value = TextEditingValue(
        text: next.text,
        selection: TextSelection.collapsed(offset: next.caret),
      );
      widget.onChanged?.call(next.text);
    });
  }

  void _ended() {
    if (_listening && mounted) setState(() => _listening = false);
  }

  void _failed(String message) {
    _ended();
    if (!mounted) return;
    _say(message == 'error_no_match' || message == 'error_speech_timeout'
        ? 'I didn\'t hear anything. Try again.'
        : 'Voice input stopped working. You can still type.');
  }

  void _say(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    if (_Engine.active == this) {
      _Engine.active = null;
      _Engine.stt.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextFormField(
      controller: widget.controller,
      maxLength: widget.maxLength,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      autofocus: widget.autofocus,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      textInputAction: widget.textInputAction,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        counterText: '',
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          icon: Icon(_listening ? Icons.mic : Icons.mic_none),
          color: _listening ? scheme.error : null,
          tooltip: _listening ? 'Stop listening' : 'Speak instead of typing',
          onPressed: _toggle,
        ),
      ),
    );
  }
}
