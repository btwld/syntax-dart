import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:syntax_flutter/src/window_source.dart';
import 'package:syntax_flutter/syntax_flutter.dart';

final class _Counted<T> extends UnmodifiableListView<T> {
  _Counted(super.source);

  int reads = 0;

  @override
  T operator [](int index) {
    reads++;
    return super[index];
  }
}

void main() {
  const plain = TokenStyle(foreground: 0xFF101010);
  const accent = TokenStyle(foreground: 0xFF00FF00);

  test('change spans cross syntax boundaries and plain gaps', () {
    final segments = windowSegments(
      'abcdefgh',
      10,
      const [StyledRange(8, 12, accent), StyledRange(14, 17, accent)],
      plain,
      const [(start: 1, end: 5), (start: 6, end: 8)],
    );
    expect(segments, const [
      DiffSegment('a', accent),
      DiffSegment('b', accent, changed: true),
      DiffSegment('cd', plain, changed: true),
      DiffSegment('e', accent, changed: true),
      DiffSegment('f', accent),
      DiffSegment('g', accent, changed: true),
      DiffSegment('h', plain, changed: true),
    ]);
  });

  test('late lines skip earlier ranges and scan word changes once', () {
    const prefix = 4096;
    const count = 512;
    final ranges = _Counted(
      List.generate(prefix + count, (i) => StyledRange(i, i + 1, accent)),
    );
    final changes = _Counted(
      List.generate(count ~/ 2, (i) => (start: i * 2, end: i * 2 + 1)),
    );
    final result = windowSegments('x' * count, prefix, ranges, plain, changes);
    expect(result, hasLength(count));
    expect(result.where((s) => s.changed), hasLength(count ~/ 2));
    expect(ranges.reads, lessThan(count + 20));
    expect(changes.reads, lessThan(count * 3));
  });
}
