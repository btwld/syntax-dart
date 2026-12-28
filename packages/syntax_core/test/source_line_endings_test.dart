import 'dart:collection';

import 'package:syntax_core/syntax.dart';
import 'package:test/test.dart';

void main() {
  test('reads only the requested lines and keeps a cursor', () {
    final lines = _CountedLines(List.filled(1000000, 'alpha'));
    final endings = SourceLineEndings('alpha\r\n' * 1000000, lines);
    expect(lines.reads, 0);
    expect(endings.endingAt(1), '\r\n');
    expect(lines.reads, 1);
    expect(endings.endingAt(2), '\r\n');
    expect(lines.reads, 2);
    expect(endings.endingAt(2), '\r\n');
    expect(lines.reads, 2);
    expect(endings.endingAt(1), '\r\n');
    expect(lines.reads, 3);
  });

  test('preserves mixed terminators and backward queries', () {
    final endings = SourceLineEndings('a\r\nb\nc\rd', ['a', 'b', 'c', 'd']);
    expect(endings.endingAt(3), '\r');
    expect(endings.endingAt(1), '\r\n');
    expect(endings.endingAt(2), '\n');
    expect(endings.endingAt(4), '\n');
  });

  test('an earlier line restarts from a checkpoint, not from the top', () {
    final texts = [for (var i = 0; i < 5000; i++) 'line $i'];
    final lines = _CountedLines(texts);
    final source = [
      for (var i = 0; i < texts.length; i++)
        '${texts[i]}${i.isEven ? '\r\n' : '\n'}',
    ].join();
    final endings = SourceLineEndings(source, lines);
    expect(endings.endingAt(5000), '\n');
    final before = lines.reads;
    expect(endings.endingAt(4999), '\r\n');
    expect(endings.endingAt(4000), '\n');
    expect(endings.endingAt(3001), '\r\n');
    // Three backward queries, each within one checkpoint stride.
    expect(lines.reads - before, lessThan(3 * 257));

    // A jump forward into a part already read does not walk the lines
    // between either.
    expect(endings.endingAt(1), '\r\n');
    final beforeJump = lines.reads;
    expect(endings.endingAt(4500), '\n');
    expect(lines.reads - beforeJump, lessThan(257));
  });
}

final class _CountedLines extends ListBase<String> {
  _CountedLines(this._lines);
  final List<String> _lines;
  int reads = 0;

  @override
  int get length => _lines.length;
  @override
  set length(int value) => throw UnsupportedError('immutable');
  @override
  String operator [](int index) {
    reads++;
    return _lines[index];
  }

  @override
  void operator []=(int index, String value) =>
      throw UnsupportedError('immutable');
}
