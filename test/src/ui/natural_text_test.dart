import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:terminal_view/terminal_view.dart';

/// The line of a program that reads keys, as far as typing needs one: text,
/// Backspace, the left and right arrows, and Enter.
class _Line {
  final sent = <String>[];
  final entered = <String>[];
  var _text = <String>[];
  var _cursor = 0;

  String get text => _text.join();
  String get beforeCursor => _text.take(_cursor).join();

  void read(String output) {
    sent.add(output);
    switch (output) {
      case '\x7f':
        if (_cursor > 0) _text.removeAt(--_cursor);
      case '\x1b[D':
        _cursor = max(0, _cursor - 1);
      case '\x1b[C':
        _cursor = min(_text.length, _cursor + 1);
      case '\r':
        entered.add(text);
        _text = [];
        _cursor = 0;
      default:
        final typed = output.characters.toList();
        _text.insertAll(_cursor, typed);
        _cursor += typed.length;
    }
  }
}

/// A keyboard with suggestions, corrections and swipes at a program that
/// reads keys: whatever it does to the text it holds, the program's line
/// reads the same.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final viewKey = GlobalKey<TerminalViewState>();

  Widget app(Terminal terminal, {bool natural = true}) => MaterialApp(
    home: Scaffold(
      body: TerminalView(
        terminal,
        key: viewKey,
        autofocus: true,
        deleteDetection: true,
        naturalText: natural,
      ),
    ),
  );

  Future<_Line> open(WidgetTester tester) async {
    final line = _Line();
    await tester.pumpWidget(app(Terminal(onOutput: line.read)));
    await tester.tap(find.byType(TerminalView));
    await tester.pump(const Duration(seconds: 1));
    return line;
  }

  /// The keyboard's text after the two spaces that detect a delete.
  void keyboard(String text, {int? cursor, (int, int)? composing}) {
    binding.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '  $text',
        selection: TextSelection.collapsed(offset: 2 + (cursor ?? text.length)),
        composing: composing == null
            ? TextRange.empty
            : TextRange(start: 2 + composing.$1, end: 2 + composing.$2),
      ),
    );
  }

  Map<String, dynamic> config() => binding.testTextInput.setClientArgs!;

  testWidgets('asks for the keyboard of a text field, and only then', (
    tester,
  ) async {
    final terminal = Terminal();
    await tester.pumpWidget(app(terminal, natural: false));
    await tester.tap(find.byType(TerminalView));
    await tester.pump(const Duration(seconds: 1));
    expect(config()['autocorrect'], isFalse);
    expect(config()['enableSuggestions'], isFalse);
    expect(config()['enableIMEPersonalizedLearning'], isFalse);

    binding.testTextInput.log.clear();
    await tester.pumpWidget(app(terminal));
    expect(config()['autocorrect'], isTrue);
    expect(config()['enableSuggestions'], isTrue);
    expect(config()['enableIMEPersonalizedLearning'], isTrue);
    expect(
      binding.testTextInput.log.map((call) => call.method),
      isNot(contains('TextInput.hide')),
    );
    expect(binding.testTextInput.isVisible, isTrue);

    await tester.pumpWidget(app(terminal, natural: false));
    expect(config()['autocorrect'], isFalse);
  });

  testWidgets('sends letters while the word is still composed', (tester) async {
    final line = await open(tester);
    binding.testTextInput.log.clear();
    keyboard('h', composing: (0, 1));
    keyboard('he', composing: (0, 2));
    keyboard('hey', composing: (0, 3));
    keyboard('hey');
    expect(line.sent, ['h', 'e', 'y']);
    expect(binding.testTextInput.log, isEmpty);
  });

  testWidgets('a correction erases only what differs', (tester) async {
    final line = await open(tester);
    keyboard('fix teh', composing: (4, 7));
    line.sent.clear();
    keyboard('fix the ');
    expect(line.text, 'fix the ');
    expect(line.sent, ['\x7f', '\x7f', 'he ']);
  });

  testWidgets('a swiped word, then another taken instead of it', (
    tester,
  ) async {
    final line = await open(tester);
    keyboard('check', composing: (0, 5));
    keyboard('check these', composing: (6, 11));
    keyboard('check three', composing: (6, 11));
    expect(line.text, 'check three');
  });

  testWidgets('Backspace, in the text and past its start', (tester) async {
    final line = await open(tester);
    line.read('old');
    keyboard('a👍🏽');
    keyboard('a');
    keyboard('');
    expect(line.text, 'old');
    binding.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: ' ',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    expect(line.text, 'ol');
    expect(binding.testTextInput.editingState!['text'], '  ');
    keyboard('d');
    expect(line.text, 'old');
  });

  testWidgets('a cursor moved on the keyboard moves in the program', (
    tester,
  ) async {
    final line = await open(tester);
    keyboard('hello world');
    keyboard('hello world', cursor: 2);
    expect(line.beforeCursor, 'he');
    keyboard('helllo world', cursor: 3);
    expect(line.text, 'helllo world');
    expect(line.beforeCursor, 'hel');
    keyboard('helllo world');
    expect(line.beforeCursor, 'helllo world');
  });

  testWidgets('Enter sends the line and starts over', (tester) async {
    final line = await open(tester);
    keyboard('yes', composing: (0, 3));
    await binding.testTextInput.receiveAction(TextInputAction.newline);
    expect(line.entered, ['yes']);
    expect(binding.testTextInput.editingState!['text'], '  ');
    keyboard('no', composing: (0, 2));
    expect(line.text, 'no');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Enter reported twice, as an action and as text, is one', (
    tester,
  ) async {
    final line = await open(tester);
    keyboard('teh');
    await binding.testTextInput.receiveAction(TextInputAction.newline);
    keyboard('teh\n');
    expect(line.entered, ['teh']);
    expect(line.text, '');
    await tester.pump(const Duration(seconds: 1));
    keyboard('a');
    expect(line.text, 'a');
  });

  testWidgets('a correction and Enter in one update', (tester) async {
    final line = await open(tester);
    keyboard('teh');
    keyboard('the\n');
    expect(line.entered, ['the']);
    keyboard('ok');
    expect(line.text, 'ok');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('typing faster than the platform hears of the new line', (
    tester,
  ) async {
    final line = await open(tester);
    keyboard('one', composing: (0, 3));
    viewKey.currentState!.forgetTypedText();
    keyboard('one');
    expect(line.text, 'one');
    keyboard('one t');
    keyboard('one tw');
    expect(line.text, 'one tw');
    keyboard('o');
    expect(line.text, 'one two');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the same letter answered twice in a row is sent twice', (
    tester,
  ) async {
    final line = await open(tester);
    keyboard('y', composing: (0, 1));
    await binding.testTextInput.receiveAction(TextInputAction.newline);
    await tester.pump(const Duration(milliseconds: 120));
    keyboard('y', composing: (0, 1));
    await binding.testTextInput.receiveAction(TextInputAction.newline);
    expect(line.entered, ['y', 'y']);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('forgets the text after a key of a hardware keyboard', (
    tester,
  ) async {
    final line = await open(tester);
    keyboard('hello');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(binding.testTextInput.editingState!['text'], '  ');
    await tester.pump(const Duration(seconds: 1));
    keyboard('x');
    expect(line.text, 'hellxo');
  });

  testWidgets('forgetting while a letter is being sent waits for its end', (
    tester,
  ) async {
    final line = _Line();
    await tester.pumpWidget(
      app(
        Terminal(
          onOutput: (data) {
            expect(viewKey.currentState!.isSendingTypedText, isTrue);
            line.read(data);
            viewKey.currentState!.forgetTypedText();
          },
        ),
      ),
    );
    await tester.tap(find.byType(TerminalView));
    await tester.pump(const Duration(seconds: 1));
    keyboard('c');
    expect(line.text, 'c');
    expect(viewKey.currentState!.isSendingTypedText, isFalse);
    expect(binding.testTextInput.editingState!['text'], '  ');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('any change of the text is the same change of the line', (
    tester,
  ) async {
    final line = await open(tester);
    final random = Random(5);
    const pieces = [
      'a',
      'b',
      'aa',
      'ab ',
      ' ',
      'żó',
      '👍🏽',
      '🇵🇱',
      'é',
      '日本',
    ];
    var text = '';
    var cursor = 0;
    for (var i = 0; i < 4000; i++) {
      final all = text.characters.toList();
      final from = random.nextInt(all.length + 1);
      final to = min(all.length, from + random.nextInt(4));
      final piece = random.nextInt(3) == 0
          ? ''
          : pieces[random.nextInt(pieces.length)];
      if (random.nextInt(5) == 0) {
        cursor = all.take(from).join().length;
      } else {
        final head = '${all.take(from).join()}$piece';
        text = '$head${all.skip(to).join()}';
        cursor = random.nextInt(3) == 0 ? text.length : head.length;
      }
      if (text.length > 40) {
        text = '';
        cursor = 0;
      }
      keyboard(text, cursor: cursor);
      expect(line.text, text, reason: 'step $i');
      expect(line.beforeCursor, text.substring(0, cursor), reason: 'step $i');
    }
  });
}
