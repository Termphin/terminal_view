import 'package:test/test.dart';
import 'package:terminal_view/src/terminal.dart';

String all(Terminal t) {
  final lines = <String>[];
  for (var i = 0; i < t.buffer.lines.length; i++) {
    final line = t.buffer.lines[i];
    if (line.isWrapped && lines.isNotEmpty) {
      lines[lines.length - 1] = lines.last + line.toString();
    } else {
      lines.add(line.toString());
    }
  }
  return lines.map((l) => l.trimRight()).where((l) => l.isNotEmpty).join('\n');
}

void main() {
  final paragraph = List.generate(
    30,
    (i) => 'line $i ${'word ' * (i % 7 + 3)}',
  ).join('\r\n');

  test('a width change keeps every line, with the cursor at the bottom', () {
    final t = Terminal(maxLines: 1000);
    t.resize(40, 20);
    t.write('$paragraph\r\n');
    final before = all(t);
    for (final w in [30, 52, 25, 40]) {
      t.resize(w, 20);
    }
    expect(all(t), before);
  });

  test('a shorter screen keeps the lines under a cursor near the bottom, '
      'as when a keyboard opens over an input box', () {
    final t = Terminal(maxLines: 1000);
    t.resize(40, 20);
    t.write('$paragraph\r\n');
    t.write('\x1b[15;1H');
    final before = all(t);
    t.resize(40, 10);
    t.resize(40, 20);
    expect(all(t), before);
  });

  test('a width change keeps every line, with the cursor up high', () {
    final t = Terminal(maxLines: 1000);
    t.resize(40, 20);
    t.write('$paragraph\r\n');
    t.write('\x1b[5;1H');
    final before = all(t);
    t.resize(30, 20);
    t.resize(40, 20);
    expect(all(t), before);
  });

  test('a screen too short for everything under the cursor keeps the cursor '
      'on it', () {
    final t = Terminal(maxLines: 1000);
    t.resize(40, 20);
    t.write('$paragraph\r\n');
    t.write('\x1b[2;1H');
    t.resize(40, 5);
    expect(t.buffer.cursorY, inInclusiveRange(0, 4));
  });

  group('a live frame redrawn after a resize, as Claude Code does it', () {
    final content = [for (var i = 0; i < 40; i++) 'line $i', 'status', ''];

    /// Redraws the last [rows] rows of [content] from the top of the screen,
    /// the way Claude Code repaints after a resize: back down to the end of
    /// its frame, every row erased, then its last screenful from the top,
    /// and the cursor parked two rows up on its input box.
    void redraw(Terminal t, int rows) {
      final buffer = StringBuffer('\x1b[2B\x1b[H');
      for (var i = 0; i < rows; i++) {
        buffer.write('\x1b[2K\x1b[1B');
      }
      buffer
        ..write('\x1b[H')
        ..write(content.sublist(content.length - rows).join('\r\n'))
        ..write('\x1b[2A');
      t.write(buffer.toString());
    }

    Terminal drawn() {
      final t = Terminal(maxLines: 1000);
      t.resize(40, 20);
      t.write(content.join('\r\n'));
      t.write('\x1b[2A');
      return t;
    }

    List<String> lines(Terminal t) => all(t).split('\n');

    final expected = content.where((line) => line.isNotEmpty).toList();

    test('a shorter screen keeps the empty row the frame ends with', () {
      final t = drawn();
      t.resize(40, 10);
      redraw(t, 10);
      expect(lines(t), expected);
    });

    test('growing back brings the scrollback down under the redraw', () {
      final t = drawn();
      for (final rows in [10, 20, 13, 20, 10, 20]) {
        t.resize(40, rows);
        redraw(t, rows);
      }
      expect(lines(t), expected);
    });

    test('a narrower screen keeps track of the empty row the frame ends '
        'with, though the lines above it rewrapped', () {
      final t = Terminal(maxLines: 1000);
      t.resize(40, 20);
      t.write(
        [
          for (var i = 0; i < 10; i++) 'long line $i ${'x' * 24}',
          for (var i = 0; i < 6; i++) 'line $i',
          'status',
          '',
        ].join('\r\n'),
      );
      t.write('\x1b[2A');
      t.resize(30, 20);
      t.resize(30, 10);
      final buffer = t.buffer;
      expect(buffer.lines[buffer.lines.length - 1].toString().trim(), '');
      expect(buffer.lines[buffer.lines.length - 2].toString().trim(), 'status');
    });

    test('a shorter screen still drops the rows nothing reached, under a '
        'prompt at the top after clear', () {
      final t = Terminal(maxLines: 1000);
      t.resize(40, 20);
      t.write('\x1b[2J\x1b[H\$ ');
      t.resize(40, 10);
      expect(t.buffer.lines.length, 10);
      expect(t.buffer.cursorY, 0);
      expect(t.buffer.lines[0].toString().trimRight(), '\$');
    });
  });
}
