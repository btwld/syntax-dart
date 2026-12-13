import 'dart:collection';
import 'dart:math' as math;

import 'package:syntax_core/syntax.dart';

/// A view's line index over one immutable source snapshot.
class WindowSource {
  /// Indexes LF-delimited line starts without copying line bodies.
  WindowSource(String code)
    : _code = code,
      _lines = null,
      codeUnits = code.length {
    var start = 0;
    while (true) {
      final lf = code.indexOf('\n', start);
      final end = lf < 0 ? code.length : lf;
      _addLine(start, _displayEnd(start, end) - start);
      if (lf < 0) break;
      start = lf + 1;
    }
  }

  /// Indexes existing diff lines without eagerly joining offscreen source.
  WindowSource.lines(List<String> lines) : _lines = lines {
    var offset = 0;
    for (final line in lines) {
      _addLine(offset, line.length - (line.endsWith('\r') ? 1 : 0));
      offset += line.length + 1;
    }
    if (_offsets.isEmpty) _offsets.add(0);
    codeUnits = offset == 0 ? 0 : offset - 1;
  }

  String? _code;
  final List<String>? _lines;

  /// Exact source used by window requests, joined only when work is needed.
  String get code => _code ??= _lines!.join('\n');

  /// Input size, available without materializing a joined source.
  late final int codeUnits;

  final _offsets = <int>[];
  int _longestLine = 0, _longestLength = 0;

  void _addLine(int offset, int length) {
    if (length > _longestLength) {
      _longestLine = _offsets.length;
      _longestLength = length;
    }
    _offsets.add(offset);
  }

  /// UTF-16 start offset of each logical line.
  late final List<int> offsets = UnmodifiableListView(_offsets);

  /// Number of logical lines including the one after a final LF.
  int get length => _offsets.length;

  /// First longest display line and its width hint in UTF-16 units.
  ({int line, int length}) get longest =>
      (line: _longestLine, length: _longestLength);

  int _rawEnd(int line) =>
      line + 1 == length ? codeUnits : _offsets[line + 1] - 1;

  int _displayEnd(int start, int end) =>
      end > start && code.codeUnitAt(end - 1) == 13 ? end - 1 : end;

  /// Exclusive UTF-16 end, excluding the CR hidden by the renderer.
  int displayEnd(int line) => _displayEnd(_offsets[line], _rawEnd(line));

  /// Materializes only the requested display line.
  String text(int line) => code.substring(_offsets[line], displayEnd(line));

  /// Native selection reads raw lines, retaining the CR of a CRLF break.
  late final List<String> rawLines = UnmodifiableListView(
    Iterable.generate(
      length,
      (line) => code.substring(_offsets[line], _rawEnd(line)),
    ),
  );

  /// Number of lines per virtualized request. Small views request all lines.
  static const windowSize = 64;

  /// Half-open bounds shared by scheduling and retained output.
  (int, int) bounds(int line, {int size = windowSize}) {
    final start = line ~/ size * size;
    return (start, math.min(start + size, length));
  }
}

/// Visits styled runs in [start, end), filling gaps with the plain style.
/// Window ranges are ordered and non-overlapping, so skip earlier lines
/// with a binary search and visit only the ranges that touch this line.
void visitWindowStyles(
  int start,
  int end,
  List<StyledRange> ranges,
  TokenStyle plain,
  void Function(int start, int end, TokenStyle style) visit,
) {
  if (start == end) return;
  var low = 0;
  var high = ranges.length;
  while (low < high) {
    final mid = (low + high) ~/ 2;
    if (ranges[mid].end <= start) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  var position = start;
  for (var i = low; i < ranges.length; i++) {
    final range = ranges[i];
    if (range.start >= end) break;
    if (range.start > position) {
      visit(position, range.start, plain);
      position = range.start;
    }
    final stop = math.min(end, range.end);
    if (stop > position) {
      visit(position, stop, range.style);
      position = stop;
    }
  }
  if (position < end) visit(position, end, plain);
}

/// Splits a line into syntax and changed-word segments, preserving plain gaps.
List<DiffSegment> windowSegments(
  String text,
  int offset,
  List<StyledRange>? ranges,
  TokenStyle plain, [
  List<CharRange> changes = const [],
]) {
  if (text.isEmpty) return const [];
  final builder = DiffSegmentBuilder(changes);
  visitWindowStyles(
    offset,
    offset + text.length,
    ranges ?? const [],
    plain,
    (start, end, style) =>
        builder.add(text, style, start: start - offset, end: end - offset),
  );
  return builder.segments;
}
