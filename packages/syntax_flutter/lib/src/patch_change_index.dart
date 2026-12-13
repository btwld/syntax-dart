import 'package:syntax_core/syntax.dart';

/// Change-block boundaries indexed once per immutable hunk.
/// Pair lookup uses source numbers and binary search, never a hunk-line scan.
class PatchChangeIndex {
  /// Retains only boundaries of paired change blocks in [hunk].
  PatchChangeIndex(DiffHunk hunk) : _lines = hunk.lines {
    for (final (:start, :addedStart, :pairs, end: _) in hunk.changes) {
      if (pairs == 0) continue;
      final old = _lines[start].oldNumber, newer = _lines[addedStart].newNumber;
      if (old != null && newer != null) {
        _blocks.add(_ChangeBlock(start, addedStart, pairs, old, newer));
      }
    }
  }

  final List<DiffLine> _lines;
  final _blocks = <_ChangeBlock>[];

  /// Returns this changed line's original pair, or null for unpaired lines.
  /// Reads only the two selected lines after O(log change-blocks) lookup.
  (DiffLine, DiffLine)? pairFor(DiffLine line) {
    if (line.kind == DiffLineKind.context) return null;
    final old = line.kind == DiffLineKind.removed;
    final number = old ? line.oldNumber : line.newNumber;
    if (number == null) return null;
    var low = 0, high = _blocks.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      final block = _blocks[mid];
      final start = old ? block.oldNumber : block.newNumber;
      if (start <= number) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low == 0) return null;
    final block = _blocks[low - 1];
    final offset = number - (old ? block.oldNumber : block.newNumber);
    if (offset >= block.pairs) return null;
    final before = _lines[block.removed + offset];
    final after = _lines[block.added + offset];
    // Caller-supplied hunks can overlap. Numbers alone do not identify a row.
    return identical(line, old ? before : after) ? (before, after) : null;
  }
}

final class _ChangeBlock {
  _ChangeBlock(
    this.removed,
    this.added,
    this.pairs,
    this.oldNumber,
    this.newNumber,
  );
  final int removed, added, pairs, oldNumber, newNumber;
}
