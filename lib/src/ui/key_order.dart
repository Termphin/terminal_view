import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps keys in the order they were pressed when some of them come back as
/// text.
///
/// A letter on a hardware keyboard takes two trips: the key event, which the
/// terminal leaves alone, then the text the platform's input method makes of
/// it. Enter is done on the first trip. While the app is busy both wait in
/// line, and Enter pressed after a word would run the line before the last
/// letters of the word are in it.
///
/// So a key that acts on the line waits here for the letters pressed before
/// it, for as long as letters can still be on their way.
class KeyOrder {
  KeyOrder({required this.onText, required this.onKey});

  final void Function(String text) onText;

  final void Function(KeyEvent event) onKey;

  /// How long a letter may take. One that never comes, a dead key for
  /// example, holds the next Enter up for no longer than twice this.
  static const patience = Duration(milliseconds: 200);

  static final _waiting = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.backspace,
    LogicalKeyboardKey.delete,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
  };

  /// Null for a letter still on its way. Never starts with a key.
  final _line = <KeyEvent?>[];
  Timer? _timer;

  /// Notes that [event], which the terminal did not take, comes back as text.
  void expectTextOf(KeyEvent event) {
    if (event is KeyUpEvent) return;
    final character = event.character;
    if (character == null || character.isEmpty) return;
    final code = character.codeUnitAt(0);
    if (code < 0x20 || code == 0x7f) return;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed) return;
    if (keyboard.isControlPressed && !keyboard.isAltPressed) return;
    _line.add(null);
    _wait();
  }

  /// Whether [event] was put in line behind letters. It then reaches [onKey]
  /// by itself. A key held with a modifier does not wait: by its turn the
  /// modifier may be up.
  bool hold(KeyEvent event) {
    if (_line.isEmpty || event is KeyUpEvent) return false;
    if (!_waiting.contains(event.logicalKey)) return false;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return false;
    }
    _line.add(event);
    return true;
  }

  /// Passes [text] on, and each waiting key once the letters before it are in.
  void text(String text) {
    if (_line.isEmpty) {
      onText(text);
      return;
    }
    var typed = '';
    for (final character in text.characters) {
      typed += character;
      if (_line.isEmpty) continue;
      _line.removeAt(0);
      if (_line.isEmpty || _line.first == null) continue;
      onText(typed);
      typed = '';
      _runKeys();
    }
    if (typed.isNotEmpty) onText(typed);
    _line.isEmpty ? _timer?.cancel() : _wait();
  }

  /// Stops waiting: an input method took the letters to compose with, or they
  /// are not coming. What was held goes out now.
  void release() {
    _timer?.cancel();
    final held = _line.nonNulls.toList();
    _line.clear();
    held.forEach(onKey);
  }

  /// Forgets everything, for when the keyboard went elsewhere.
  void clear() {
    _timer?.cancel();
    _line.clear();
  }

  void _runKeys() {
    while (_line.isNotEmpty && _line.first != null) {
      onKey(_line.removeAt(0)!);
    }
  }

  /// The second wait is for an app that was stuck through the first: the
  /// letters it missed meanwhile are delivered only after this timer.
  void _wait() {
    _timer?.cancel();
    _timer = Timer(patience, () => _timer = Timer(patience, release));
  }
}
