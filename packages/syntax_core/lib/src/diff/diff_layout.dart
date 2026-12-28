import 'dart:collection';
import 'dart:math' as math;

import 'file_diff.dart';

/// How a diff view arranges changed lines.
enum DiffMode {
  /// Removed and added lines one after the other, like `git diff`.
  unified,

  /// The old file on the left and the new file on the right.
  split,
}

/// Change markers independent of line background colors.
enum DiffIndicators {
  /// Plus and minus symbols.
  classic,

  /// Colored vertical bars.
  bars,

  /// No change marker.
  none;

  /// What a line of [kind] shows in its gutter: `+` or `−`, a bar, or a
  /// space for an unchanged line and for [none].
  String marker(DiffLineKind kind) => switch ((this, kind)) {
    (none, _) || (_, DiffLineKind.context) => ' ',
    (bars, _) => '┃',
    (_, DiffLineKind.added) => '+',
    (_, DiffLineKind.removed) => '−',
  };
}

/// Built-in presentation of context gaps and section metadata.
enum HunkSeparatorStyle {
  /// Context count with a comfortably spaced separator.
  lineInfo,

  /// Compact context count and controls.
  compact,

  /// Complete patch coordinates and section metadata.
  metadata,

  /// A minimal gap indicator.
  minimal;

  /// The text a hunk's separator shows: [DiffHunk.header], or only its
  /// section in [compact] when the hunk has one.
  String header(DiffHunk hunk) =>
      this == compact && hunk.section.isNotEmpty ? hunk.section : hunk.header;
}

/// The unchanged lines before hunk `hunk` of file `file`, or after the
/// file's last hunk when `hunk` equals its hunk count.
typedef DiffGapId = ({int file, int hunk});

/// Why a file shows a notice instead of lines. Renderers choose the
/// wording.
enum DiffNotice {
  /// A binary file, which has no lines to show.
  binary,

  /// Renamed with identical content.
  renamedWithoutChanges,

  /// Copied with identical content.
  copiedWithoutChanges,

  /// Added or deleted while empty.
  emptyFile,

  /// A patch that changes something other than content, such as the mode.
  noContentChanges,

  /// Two identical texts.
  noChanges,
}

/// One row of a diff view, as laid out by [layoutDiff].
sealed class DiffRow {
  const DiffRow(this.file);

  /// The index of the row's file in the list given to [layoutDiff].
  final int file;
}

/// A file's header: its path, status and change counts. Only files with a
/// path get one.
final class DiffFileHeaderRow extends DiffRow {
  /// The header of file [file].
  const DiffFileHeaderRow(super.file, {required this.collapsed});

  /// Whether the file's lines are hidden.
  final bool collapsed;

  @override
  String toString() => 'DiffFileHeaderRow($file, collapsed: $collapsed)';
}

/// Shown in place of a file's lines.
final class DiffNoticeRow extends DiffRow {
  /// A [notice] in place of the lines of file [file].
  const DiffNoticeRow(super.file, this.notice);

  /// Why the file has no lines to show.
  final DiffNotice notice;

  @override
  String toString() => 'DiffNoticeRow($file, ${notice.name})';
}

/// The `@@` line that starts a hunk.
final class DiffHunkHeaderRow extends DiffRow {
  /// The header that starts [hunk].
  const DiffHunkHeaderRow(super.file, this.hunk, {this.collapsed = false});

  /// The hunk this header starts; its [DiffHunk.header] is the text.
  final DiffHunk hunk;

  /// Whether this section's source lines are hidden.
  final bool collapsed;

  @override
  String toString() => 'DiffHunkHeaderRow($file, ${hunk.header})';
}

/// Unchanged lines that are not shown, which a view can offer to expand.
final class DiffGapRow extends DiffRow {
  /// [count] hidden unchanged lines, identified by [id].
  DiffGapRow(this.id, this.count) : super(id.file);

  /// Add this to `expanded` in [layoutDiff] to show the lines.
  final DiffGapId id;

  /// How many lines expanding the gap would show.
  final int count;

  @override
  String toString() => 'DiffGapRow($id, $count)';
}

/// One line in [DiffMode.unified].
final class DiffLineRow extends DiffRow {
  /// [line] in the unified layout.
  const DiffLineRow(super.file, this.line);

  /// The line, with its old and new numbers.
  final DiffLine line;

  @override
  String toString() => 'DiffLineRow($file, $line)';
}

/// One row in [DiffMode.split]. A context line is on both sides; a removed
/// line without an added partner, or the reverse, leaves one side empty.
final class DiffPairRow extends DiffRow {
  /// [left] and [right] side by side.
  const DiffPairRow(super.file, this.left, this.right);

  /// The old side: a removed or context line, or `null` when empty.
  final DiffLine? left;

  /// The new side: an added or context line, or `null` when empty.
  final DiffLine? right;

  @override
  String toString() => 'DiffPairRow($file, $left | $right)';
}

/// Lays out [files] as the rows a diff view shows, top to bottom.
///
/// Each file with a path starts with a [DiffFileHeaderRow], and files
/// whose index is in [collapsed] stop there. A file without a path has no
/// header to expand it again, so it is never collapsed. A file without
/// hunks gets a [DiffNoticeRow]. When a file has its full texts, as from
/// `diffTexts`, the unchanged lines around hunks become [DiffGapRow]s, or
/// context lines when their [DiffGapId] is in [expanded]. The hunk header
/// after an expanded gap is left out, since the code then runs on without
/// a break.
///
/// [collapsed] and [expanded] refer to files by index, so start them
/// afresh when [files] changes. The result is empty only when [files] is.
DiffLayout layoutDiff(
  List<FileDiff> files, {
  DiffMode mode = DiffMode.unified,
  Set<int> collapsed = const {},
  Set<DiffGapId> expanded = const {},
}) => DiffLayout(files, mode: mode, collapsed: collapsed, expanded: expanded);

/// Number of context lines revealed from the beginning and end of a gap.
typedef GapExpansion = ({int before, int after});

final class _RowBlock {
  _RowBlock(
    this.start,
    this.count,
    this.row, {
    this.oldStart,
    this.newStart,
    this.oldCount = 0,
    this.newCount = 0,
  });
  final int start, count, oldCount, newCount;
  final int? oldStart, newStart;
  final DiffRow Function(int) row;
}

/// Random-access layout storing runs instead of one object per visible line.
/// Constructing and expanding a large context region costs one block, while
/// accessing an individual row takes logarithmic time.
final class DiffLayout extends ListBase<DiffRow> {
  /// Indexes logical diff rows without allocating a list of every row.
  DiffLayout(
    List<FileDiff> files, {
    this.mode = DiffMode.unified,
    Set<int> collapsed = const {},
    Set<DiffGapId> expanded = const {},
    Map<DiffGapId, GapExpansion> expansions = const {},
    int contextThreshold = 0,
    bool expandAll = false,
    Set<DiffGapId> collapsedHunks = const {},
    bool showHunkHeaders = false,
  }) {
    RangeError.checkNotNegative(contextThreshold, 'contextThreshold');
    for (var f = 0; f < files.length; f++) {
      final file = files[f];
      _fileBlocks.add(_blocks.length);
      final closed = file.path.isNotEmpty && collapsed.contains(f);
      if (file.path.isNotEmpty) _one(DiffFileHeaderRow(f, collapsed: closed));
      if (closed) continue;
      if (file.isBinary) {
        _one(DiffNoticeRow(f, DiffNotice.binary));
        continue;
      }
      if (file.hunks.isEmpty) {
        _one(DiffNoticeRow(f, _noticeFor(file)));
        continue;
      }
      final unterminated = _unterminatedLine(file);
      for (var h = 0; h <= file.hunks.length; h++) {
        final id = (file: f, hunk: h);
        final full = expandAll || expanded.contains(id);
        final gapHidden = _gap(
          file,
          id,
          full,
          expansions[id],
          contextThreshold,
          unterminated,
        );
        if (h == file.hunks.length) break;
        final folded = collapsedHunks.contains(id);
        if (folded ||
            showHunkHeaders ||
            gapHidden ||
            (!full && expansions[id] == null)) {
          _hunkHeaders[(f, file.hunks[h].newStart)] = _length;
          _one(DiffHunkHeaderRow(f, file.hunks[h], collapsed: folded));
        }
        if (!folded) _hunk(f, file.hunks[h]);
      }
    }
    _fileBlocks.add(_blocks.length);
  }

  /// Unified or side-by-side presentation of changed source lines.
  final DiffMode mode;
  final List<_RowBlock> _blocks = [];

  /// The index in [_blocks] of each file's first block, then the block count.
  final List<int> _fileBlocks = [];
  final Map<(int, int), int> _hunkHeaders = {};
  int _length = 0;

  /// Number of compact row runs retained by this layout.
  int get blockCount => _blocks.length;
  @override
  int get length => _length;
  @override
  set length(int value) => throw UnsupportedError('DiffLayout is immutable');
  @override
  void operator []=(int index, DiffRow value) =>
      throw UnsupportedError('DiffLayout is immutable');
  @override
  DiffRow operator [](int index) {
    RangeError.checkValidIndex(index, this);
    var low = 0, high = _blocks.length;
    while (low + 1 < high) {
      final mid = (low + high) ~/ 2;
      if (_blocks[mid].start <= index) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final block = _blocks[low];
    return block.row(index - block.start);
  }

  void _one(DiffRow row) => _add(1, (_) => row);
  void _add(
    int count,
    DiffRow Function(int) row, {
    int? oldStart,
    int? newStart,
    int oldCount = 0,
    int newCount = 0,
  }) {
    if (count <= 0) return;
    _blocks.add(
      _RowBlock(
        _length,
        count,
        row,
        oldStart: oldStart,
        newStart: newStart,
        oldCount: oldCount,
        newCount: newCount,
      ),
    );
    _length += count;
  }

  /// Finds a visible one-based source line, or null if it is hidden.
  int? rowForLine(int file, int number, {bool oldSide = false}) {
    assert(() {
      _debugRowForLineCalls++;
      return true;
    }());
    if (file < 0 || file + 1 >= _fileBlocks.length) return null;
    for (var i = _fileBlocks[file]; i < _fileBlocks[file + 1]; i++) {
      final block = _blocks[i];
      final start = oldSide ? block.oldStart : block.newStart;
      final count = oldSide ? block.oldCount : block.newCount;
      if (start != null && number >= start && number < start + count) {
        return block.start + number - start;
      }
    }
    return null;
  }

  /// Coordinate lookups performed while assertions are enabled.
  ///
  /// Diagnostic counter for detecting redundant scans during row rendering.
  /// Remains zero when assertions are disabled.
  int get debugRowForLineCalls => _debugRowForLineCalls;
  int _debugRowForLineCalls = 0;

  /// Finds the header row for a zero-based file index.
  int? rowForFile(int file) {
    if (file < 0 || file + 1 >= _fileBlocks.length) return null;
    final first = _fileBlocks[file];
    return first < _fileBlocks[file + 1] ? _blocks[first].start : null;
  }

  /// Finds a visible section header by its file index and new-side start line.
  int? rowForSection(int file, int newStart) => _hunkHeaders[(file, newStart)];

  bool _gap(
    FileDiff file,
    DiffGapId id,
    bool full,
    GapExpansion? expansion,
    int threshold,
    int? unterminated,
  ) {
    final lines = file.newLines;
    if (lines == null) return true;
    final (:first, :last, oldShift: shift) = file.gapBounds(id.hunk);
    final count = math.max(0, last - first + 1);
    final before = full || count <= threshold
        ? count
        : (expansion?.before ?? 0).clamp(0, count);
    final after = (expansion?.after ?? 0).clamp(0, count - before);
    void context(int start, int amount) {
      _add(
        amount,
        (index) {
          final n = start + index;
          final line = DiffLine(
            DiffLineKind.context,
            lines[n - 1],
            oldNumber: n + shift,
            newNumber: n,
            // The terminator stays the default: finding it means reading
            // the source up to this line. `SourceLineEndings` does that for
            // the lines a caller copies.
            noNewlineAtEnd: n == unterminated,
          );
          return mode == DiffMode.unified
              ? DiffLineRow(id.file, line)
              : DiffPairRow(id.file, line, line);
        },
        oldStart: start + shift,
        newStart: start,
        oldCount: amount,
        newCount: amount,
      );
    }

    context(first, before);
    if (before + after < count) _one(DiffGapRow(id, count - before - after));
    context(last - after + 1, after);
    return before + after < count;
  }

  void _hunk(int file, DiffHunk hunk) {
    final lines = hunk.lines;
    // Unified rows and split context each have one source line per row.
    void rows(int start, int end) {
      if (start == end) return;
      final first = lines[start];
      final count = end - start;
      _add(
        count,
        (j) => mode == DiffMode.unified
            ? DiffLineRow(file, lines[start + j])
            : DiffPairRow(file, lines[start + j], lines[start + j]),
        oldStart: first.oldNumber,
        newStart: first.newNumber,
        oldCount: first.kind != DiffLineKind.added ? count : 0,
        newCount: first.kind != DiffLineKind.removed ? count : 0,
      );
    }

    var next = 0;
    for (final (:start, :addedStart, :end, pairs: _) in hunk.changes) {
      rows(next, start);
      if (mode == DiffMode.unified) {
        rows(start, addedStart);
        rows(addedStart, end);
      } else {
        final removed = addedStart - start, added = end - addedStart;
        _add(
          math.max(removed, added),
          (j) => DiffPairRow(
            file,
            j < removed ? lines[start + j] : null,
            j < added ? lines[addedStart + j] : null,
          ),
          oldStart: removed > 0 ? lines[start].oldNumber : null,
          newStart: added > 0 ? lines[addedStart].newNumber : null,
          oldCount: removed,
          newCount: added,
        );
      }
      next = end;
    }
    rows(next, lines.length);
  }
}

DiffNotice _noticeFor(FileDiff file) => switch (file.kind) {
  FileDiffKind.renamed => DiffNotice.renamedWithoutChanges,
  FileDiffKind.copied => DiffNotice.copiedWithoutChanges,
  FileDiffKind.added || FileDiffKind.deleted => DiffNotice.emptyFile,
  FileDiffKind.modified when file.newLines == null =>
    DiffNotice.noContentChanges,
  FileDiffKind.modified => DiffNotice.noChanges,
};

/// The number of the last new line when the full new text is known and
/// ends without a line break.
int? _unterminatedLine(FileDiff file) {
  final text = file.newText, lines = file.newLines;
  if (text == null || lines == null || text.isEmpty) return null;
  final last = text.codeUnitAt(text.length - 1);
  return last == 10 || last == 13 ? null : lines.length;
}
