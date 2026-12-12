import 'dart:math' as math;

import 'package:syntax_core/syntax.dart';

import 'highlight_scheduler.dart';

/// A view's line index over one immutable source snapshot.
class WindowSource {
  /// Indexes LF-delimited line starts without copying line bodies.
  WindowSource(String code)
    : _code = code,
      _lines = null,
      codeUnits = code.length {
    offsets.add(0);
    for (var i = code.indexOf('\n'); i >= 0; i = code.indexOf('\n', i + 1)) {
      offsets.add(i + 1);
    }
  }

  /// Indexes existing diff lines without eagerly joining offscreen source.
  WindowSource.lines(List<String> lines) : _lines = lines {
    var offset = 0;
    for (final line in lines) {
      offsets.add(offset);
      offset += line.length + 1;
    }
    if (offsets.isEmpty) offsets.add(0);
    codeUnits = offset == 0 ? 0 : offset - 1;
  }

  String? _code;
  final List<String>? _lines;

  /// Exact source used by window requests, joined only when work is needed.
  String get code => _code ??= _lines!.join('\n');

  /// Input size, available without materializing a joined source.
  late final int codeUnits;

  /// UTF-16 start offset of each logical line.
  final offsets = <int>[];

  /// Fixed small windows keep results bounded while sharing nearby work.
  List<StyledRange>? ranges(
    int line,
    String id,
    int revision,
    String language,
    HighlightWindowScheduler scheduler, {
    int windowSize = 64,
  }) {
    final start = line ~/ windowSize * windowSize;
    return scheduler.rangesFor(
      HighlightWindowRequest(
        fileId: id,
        revision: revision,
        code: code,
        language: language,
        startLine: start,
        endLine: math.min(start + windowSize, offsets.length),
      ),
    );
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
