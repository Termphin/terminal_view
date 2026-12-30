import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:terminal_view/terminal_view.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> sent;

  Future<void> open(WidgetTester tester) async {
    sent = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TerminalView(
            Terminal(onOutput: sent.add),
            autofocus: true,
            deleteDetection: true,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TerminalView));
    await tester.pump(const Duration(seconds: 1));
  }

  void arrives(String text, {TextRange composing = TextRange.empty}) =>
      binding.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '  $text',
          selection: TextSelection.collapsed(offset: 2 + text.length),
          composing: composing,
        ),
      );

  testWidgets('Enter waits for the letters pressed before it', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, isEmpty);

    arrives('l');
    expect(sent.join(), 'l');
    arrives('ls');
    expect(sent.join(), 'ls\r');
  });

  testWidgets('letters after Enter stay after it, even in one update', (
    tester,
  ) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    arrives('abc');
    expect(sent.join(), 'a\x7fb\rc');
  });

  testWidgets('nothing on its way, nothing waits', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    arrives('a');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent.join(), 'a\r');
  });

  testWidgets('a letter that never comes does not keep Enter', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(sent.join(), '\r');
  });

  testWidgets('an input method that starts composing ends the wait', (
    tester,
  ) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    arrives('n', composing: const TextRange(start: 2, end: 3));
    expect(sent, hasLength(1));
  });

  testWidgets('Ctrl+C does not wait', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(sent.join(), '\x03');
  });
}
