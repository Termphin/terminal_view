import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'key_order.dart';

class CustomTextEdit extends StatefulWidget {
  CustomTextEdit({
    super.key,
    required this.child,
    required this.onInsert,
    required this.onDelete,
    this.onMoveCaret,
    required this.onComposing,
    required this.onAction,
    required this.onKeyEvent,
    required this.focusNode,
    this.autofocus = false,
    this.readOnly = false,
    // this.initEditingState = TextEditingValue.empty,
    this.inputType = TextInputType.text,
    this.inputAction = TextInputAction.newline,
    this.keyboardAppearance = Brightness.light,
    this.deleteDetection = false,
    this.naturalText = false,
  });

  final Widget child;

  final void Function(String) onInsert;

  final void Function() onDelete;

  /// The keyboard moved the cursor in the text it holds by this many
  /// characters, to the left when negative. Only with [naturalText].
  final void Function(int)? onMoveCaret;

  final void Function(String?) onComposing;

  final void Function(TextInputAction) onAction;

  final KeyEventResult Function(FocusNode, KeyEvent) onKeyEvent;

  final FocusNode focusNode;

  final bool autofocus;

  final bool readOnly;

  final TextInputType inputType;

  final TextInputAction inputAction;

  final Brightness keyboardAppearance;

  final bool deleteDetection;

  /// Whether the keyboard writes prose: it suggests, corrects, takes swipes
  /// and learns, as in any text field. What it changes in the words already
  /// sent is sent as the keys that make the same change; see
  /// [CustomTextEditState._mirrorText].
  final bool naturalText;

  @override
  CustomTextEditState createState() => CustomTextEditState();
}

class CustomTextEditState extends State<CustomTextEdit> with TextInputClient {
  TextInputConnection? _connection;

  late final _order = KeyOrder(
    onText: (text) => widget.onInsert(text),
    onKey: (event) => widget.onKeyEvent(widget.focusNode, event),
  );

  @override
  void initState() {
    widget.focusNode.addListener(_onFocusChange);
    super.initState();
  }

  @override
  void didUpdateWidget(CustomTextEdit oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChange);
      widget.focusNode.addListener(_onFocusChange);
    }

    if (!_shouldCreateInputConnection) {
      _closeInputConnectionIfNeeded();
    } else {
      if (oldWidget.readOnly && widget.focusNode.hasFocus) {
        _openInputConnection();
      } else if (oldWidget.naturalText != widget.naturalText &&
          hasInputConnection) {
        _attach();
      }
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    _closeInputConnectionIfNeeded();
    _clearLate();
    _order.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: _onKeyEvent,
      child: widget.child,
    );
  }

  bool get hasInputConnection => _connection != null && _connection!.attached;

  void requestKeyboard() {
    if (widget.focusNode.hasFocus) {
      _openInputConnection();
    } else {
      widget.focusNode.requestFocus();
    }
  }

  void closeKeyboard() {
    if (hasInputConnection) {
      _connection?.close();
    }
  }

  void setEditingState(TextEditingValue value) {
    _sentText = null;
    _currentEditingState = value;
    _connection?.setEditingState(value);
  }

  void setEditableRect(Rect rect, Rect caretRect) {
    if (!hasInputConnection) {
      return;
    }

    _connection?.setEditableSizeAndTransform(
      rect.size,
      Matrix4.translationValues(0, 0, 0),
    );

    _connection?.setCaretRect(caretRect);
  }

  void _onFocusChange() {
    _openOrCloseInputConnectionIfNeeded();
  }

  KeyEventResult _onKeyEvent(FocusNode focusNode, KeyEvent event) {
    if (widget.naturalText) {
      final result = widget.onKeyEvent(focusNode, event);
      if (result == KeyEventResult.handled && event is! KeyUpEvent) {
        forgetText();
      }
      return result;
    }
    if (_currentEditingState.composing.isCollapsed) {
      if (_order.hold(event)) return KeyEventResult.handled;
      final result = widget.onKeyEvent(focusNode, event);
      if (result == KeyEventResult.ignored && hasInputConnection) {
        _order.expectTextOf(event);
      }
      return result;
    }

    return KeyEventResult.skipRemainingHandlers;
  }

  void _openOrCloseInputConnectionIfNeeded() {
    if (widget.focusNode.hasFocus && widget.focusNode.consumeKeyboardToken()) {
      _openInputConnection();
    } else if (!widget.focusNode.hasFocus) {
      _closeInputConnectionIfNeeded();
    }
  }

  bool get _shouldCreateInputConnection => kIsWeb || !widget.readOnly;

  void _openInputConnection() {
    if (!_shouldCreateInputConnection) {
      return;
    }

    if (hasInputConnection) {
      _connection!.show();
    } else {
      _attach();
    }
  }

  /// Opens a connection in the current mode. In place of one that is already
  /// open it leaves the keyboard on screen, where closing that one first
  /// would drop it and bring it back.
  void _attach() {
    final natural = widget.naturalText;
    final config = TextInputConfiguration(
      viewId: View.of(context).viewId,
      inputType: widget.inputType,
      inputAction: widget.inputAction,
      keyboardAppearance: widget.keyboardAppearance,
      autocorrect: natural,
      enableSuggestions: natural,
      enableIMEPersonalizedLearning: natural,
      smartDashesType: natural ? SmartDashesType.disabled : null,
      smartQuotesType: natural ? SmartQuotesType.disabled : null,
    );
    _sentText = null;
    _clearLate();
    if (!_currentEditingState.composing.isCollapsed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onComposing(null);
      });
    }
    _currentEditingState = _initEditingState;
    _caret = _initEditingState.text.length;
    _connection = TextInput.attach(this, config)
      ..show()
      ..setEditingState(_initEditingState);
  }

  void _closeInputConnectionIfNeeded() {
    if (_connection != null && _connection!.attached) {
      _connection!.close();
      _connection = null;
    }
    _order.clear();
    _sentText = null;
  }

  TextEditingValue get _initEditingState => widget.deleteDetection
      ? const TextEditingValue(
          text: '  ',
          selection: TextSelection.collapsed(offset: 2),
        )
      : const TextEditingValue(
          text: '',
          selection: TextSelection.collapsed(offset: 0),
        );

  late var _currentEditingState = _initEditingState.copyWith();

  @override
  TextEditingValue? get currentTextEditingValue {
    return _currentEditingState;
  }

  @override
  AutofillScope? get currentAutofillScope {
    return null;
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    if (widget.naturalText) {
      _mirrorText(value);
      return;
    }
    _currentEditingState = value;

    // Get input after composing is done
    if (!_currentEditingState.composing.isCollapsed) {
      final text = _currentEditingState.text;
      final composingText = _currentEditingState.composing.textInside(text);
      widget.onComposing(composingText);
      _order.release();
      return;
    }

    widget.onComposing(null);

    final text = _currentEditingState.text;
    final initText = _initEditingState.text;
    if (text == initText) {
      _sentText = null;
      return;
    }

    final sent = _sentText;
    if (sent != null && text.length > sent.length && text.startsWith(sent)) {
      _order.text(text.substring(sent.length));
    } else if (text.length < initText.length) {
      widget.onDelete();
    } else {
      final textDelta = text.substring(initText.length);
      if (textDelta.isNotEmpty) {
        _order.text(textDelta);
      }
    }

    // Reset editing state if composing is done
    if (_currentEditingState.composing.isCollapsed) {
      _sentText = text.length > initText.length ? text : null;
      _connection!.setEditingState(_initEditingState);
    } else {
      _sentText = null;
    }
  }

  /// The text of the last insert whose input was sent, while the reset that
  /// followed it may not have reached the platform yet.
  ///
  /// The reset is asynchronous: a key typed before the platform applies it
  /// arrives on top of the old text, and diffing that against the reset
  /// state would send the earlier keys again. An update that extends this
  /// text therefore only sends what it adds. One that does not - the same
  /// text again, or anything else - came after the reset landed, since the
  /// platform reports a change only when the text changed.
  ///
  /// Only set when the text is longer than [_initEditingState] (an insert),
  /// never after a delete: with delete detection enabled, a delete shortens
  /// the buffer to a prefix of [_initEditingState], so keeping it here would
  /// treat both the echoed reset state and the next insert as extending it
  /// with a stray space.
  String? _sentText;

  /// Whether the terminal is being sent what the keyboard typed, rather than
  /// something from elsewhere - a toolbar key, a paste.
  bool get isTyping => _typing;
  bool _typing = false;

  /// Where the terminal's cursor is in the text the keyboard holds.
  int _caret = 0;

  /// The text dropped by [forgetText], for as long as an update made before
  /// the platform heard of it may still arrive.
  TextEditingValue? _late;
  Timer? _lateTimer;
  bool _forgetAfterTyping = false;

  void _clearLate() {
    _lateTimer?.cancel();
    _late = null;
  }

  /// Starts the keyboard on an empty text, in [CustomTextEdit.naturalText].
  ///
  /// For when something else changed the line - an arrow, a paste, Enter:
  /// what the keyboard holds is no longer what stands before the cursor, and
  /// a correction to it would erase the wrong characters.
  void forgetText() {
    if (!widget.naturalText) return;
    if (_typing) {
      _forgetAfterTyping = true;
      return;
    }
    if (_currentEditingState == _initEditingState) return;
    _dropText(_currentEditingState);
  }

  void _dropText(TextEditingValue dropped) {
    _clearLate();
    if (dropped.text.length > _initEditingState.text.length) {
      _late = dropped;
      _lateTimer = Timer(const Duration(milliseconds: 250), _clearLate);
    }
    _currentEditingState = _initEditingState;
    _caret = _initEditingState.text.length;
    if (hasInputConnection) _connection!.setEditingState(_initEditingState);
  }

  /// Makes the line in the terminal read what the keyboard's text now reads.
  ///
  /// Letters are sent as they are typed, while the keyboard still composes
  /// the word, and its text is left alone rather than reset, or it would
  /// have nothing to correct. A word it then replaces is erased and typed
  /// again from the first character that differs, and a cursor it moves is
  /// moved with the arrows.
  void _mirrorText(TextEditingValue value) {
    final late = _late;
    if (late != null && _isLate(value, late)) {
      _type(() => _edit(late, late.text.length, value));
      _dropText(value);
      return;
    }
    final before = _currentEditingState;
    _currentEditingState = value;
    _type(() => _caret = _edit(before, _caret, value));
    if (!value.text.startsWith(_initEditingState.text)) forgetText();
  }

  /// Whether [value] changes the [dropped] text rather than the empty one
  /// that replaced it: more typed after it, its last character erased, or
  /// the same text no longer composed.
  bool _isLate(TextEditingValue value, TextEditingValue dropped) {
    final text = value.text;
    if (text == dropped.text) {
      return !dropped.composing.isCollapsed && value.composing.isCollapsed;
    }
    if (text.startsWith(dropped.text)) return true;
    return text.length > _initEditingState.text.length + 1 &&
        text == dropped.text.characters.skipLast(1).string;
  }

  void _type(void Function() send) {
    _typing = true;
    try {
      send();
    } finally {
      _typing = false;
    }
    if (_forgetAfterTyping) {
      _forgetAfterTyping = false;
      forgetText();
    }
  }

  /// Sends the keys that turn [before], with the cursor at [caret], into
  /// [after]. Returns where they leave the cursor.
  ///
  /// The change is taken to end at the new cursor, where typing always
  /// leaves it, so a letter doubled in the middle of a word goes in where it
  /// was typed. A change at the end needs no arrows at all. Characters are
  /// counted as they are seen: one backspace takes a whole emoji.
  int _edit(TextEditingValue before, int caret, TextEditingValue after) {
    final start = _initEditingState.text.length;
    final selection = after.selection;
    if (before.text == after.text) {
      if (!selection.isValid || !selection.isCollapsed) return caret;
      return _moveCaret(after.text, caret, selection.baseOffset);
    }
    final target = selection.isValid && selection.isCollapsed
        ? selection.baseOffset
        : after.text.length;
    final old = before.text.characters.toList();
    final now = after.text.characters.toList();
    final kept = after.text.substring(target).characters.length;
    var tail = 0;
    while (tail < kept &&
        tail < old.length &&
        old[old.length - 1 - tail] == now[now.length - 1 - tail]) {
      tail++;
    }
    var head = 0;
    while (head < old.length - tail &&
        head < now.length - tail &&
        old[head] == now[head]) {
      head++;
    }
    final end = old.take(old.length - tail).join().length;
    final erased = old.length - tail - head;
    final guard = head < start ? start - head : 0;
    _moveCaret(before.text, caret, end);
    final real = erased - guard;
    final deletes = real > 0 ? real : (erased > 0 ? 1 : 0);
    for (var i = 0; i < deletes; i++) {
      widget.onDelete();
    }
    final typed = now.sublist(head, now.length - tail).join();
    _insert(typed);
    final reached = now.take(now.length - tail).join().length;
    return _moveCaret(after.text, reached, target);
  }

  /// Text with the return key at its end is that key pressed after the text:
  /// iOS types it into the field, in one update with a correction.
  void _insert(String text) {
    if (text.isEmpty) return;
    if (text.indexOf('\n') != text.length - 1) {
      widget.onInsert(text);
      return;
    }
    final line = text.substring(0, text.length - 1);
    if (line.isNotEmpty) widget.onInsert(line);
    widget.onInsert('\n');
    _forgetAfterTyping = true;
  }

  /// Moves the terminal's cursor over [text], never into the characters
  /// that only detect a delete.
  int _moveCaret(String text, int from, int to) {
    final start = _initEditingState.text.length;
    int inside(int offset) => offset < start
        ? (start < text.length ? start : text.length)
        : (offset > text.length ? text.length : offset);
    final a = inside(from);
    final b = inside(to);
    if (a == b) return b;
    final steps = text.substring(a < b ? a : b, a < b ? b : a).characters;
    widget.onMoveCaret?.call(a < b ? steps.length : -steps.length);
    return b;
  }

  @override
  void performAction(TextInputAction action) {
    if (!widget.naturalText) {
      widget.onAction(action);
      return;
    }
    _type(() => widget.onAction(action));
    forgetText();
  }

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {}

  @override
  void showAutocorrectionPromptRect(int start, int end) {}

  @override
  void connectionClosed() {}

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  @override
  void insertTextPlaceholder(Size size) {}

  @override
  void removeTextPlaceholder() {}

  @override
  void showToolbar() {}
}
