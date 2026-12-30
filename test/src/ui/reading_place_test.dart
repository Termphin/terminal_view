import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:terminal_view/terminal_view.dart';

void main() {
  late Terminal terminal;
  late ScrollController scroll;
  late ValueNotifier<(Size, double)> look;
  final viewKey = GlobalKey<TerminalViewState>();

  setUp(() {
    terminal = Terminal(maxLines: 2000);
    scroll = ScrollController();
    look = ValueNotifier((const Size(400, 600), 14));
  });

  tearDown(() {
    scroll.dispose();
    look.dispose();
  });

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder(
            valueListenable: look,
            builder: (context, value, _) => SizedBox.fromSize(
              size: value.$1,
              child: TerminalView(
                terminal,
                key: viewKey,
                scrollController: scroll,
                textStyle: TerminalStyle(fontSize: value.$2),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 400; i++) {
      terminal.write('line $i ${i.isEven ? 'word ' * 12 : ''}\r\n');
      if (i % 5 == 0) terminal.write('\r\n');
    }
    await tester.pump();
  }

  double lineHeight() => viewKey.currentState!.renderTerminal.lineHeight;

  String topText() {
    final row = (scroll.offset / lineHeight() + 0.01).floor();
    return terminal.buffer.lines[row].toString();
  }

  Future<void> scrollTo(WidgetTester tester, String start) async {
    final lines = terminal.buffer.lines;
    final row = [
      for (var i = 0; i < lines.length; i++)
        if (lines[i].toString().startsWith(start)) i,
    ].first;
    scroll.jumpTo(row * lineHeight());
    await tester.pump();
    expect(topText(), startsWith(start));
  }

  Future<void> change(WidgetTester tester, {Size? size, double? font}) async {
    look.value = (size ?? look.value.$1, font ?? look.value.$2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
  }

  testWidgets('a new font size keeps the text being read at the top', (
    tester,
  ) async {
    await mount(tester);
    await scrollTo(tester, 'line 101 ');

    for (final font in [18.0, 24.0, 11.0, 14.0]) {
      await change(tester, font: font);
      expect(topText(), startsWith('line 101 '), reason: 'at $font');
    }
  });

  testWidgets('a new width keeps it too, though the lines wrap anew', (
    tester,
  ) async {
    await mount(tester);
    await scrollTo(tester, 'line 201 ');

    for (final width in [250.0, 700.0, 400.0]) {
      await change(tester, size: Size(width, 600));
      expect(topText(), startsWith('line 201 '), reason: 'at $width');
    }
  });

  testWidgets('a view at the end stays at the end', (tester) async {
    await mount(tester);

    await change(tester, font: 22);

    expect(scroll.offset, closeTo(scroll.position.maxScrollExtent, 0.01));
  });

  testWidgets('a view pulled past the top is left to spring back', (
    tester,
  ) async {
    await mount(tester);
    scroll.jumpTo(0);
    await tester.pump();
    scroll.position.correctPixels(-40);

    terminal.write('more\r\n');
    await tester.pump();

    expect(scroll.offset, lessThan(0));
  });
}
