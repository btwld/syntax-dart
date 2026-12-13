import 'dart:math' as math;

import 'file_diff.dart';
import 'myers.dart';

/// A half-open range of UTF-16 offsets within a line.
typedef CharRange = ({int start, int end});

/// UTF-16 ranges relative to the removed and added lines of a single pair.
typedef WordChangeRanges = ({List<CharRange> removed, List<CharRange> added});

/// Granularity of bounded inline change highlighting.
enum InlineDiffMode {
  /// Compare individual word and punctuation tokens.
  word,

  /// Merge adjacent changed word regions.
  mergedWords,

  /// Highlight one region from the first to the last difference.
  changedSpan,

  /// Compare Unicode characters.
  character,

  /// Disable inline emphasis while keeping line changes.
  none,
}

/// The changed words within edited lines, for highlighting what changed
/// inside a line rather than only which lines changed.
///
/// Within each block of removed lines followed by added lines, the n-th
/// removed line is paired with the n-th added line, like GitHub does.
/// Pairs that share too little are treated as rewritten lines and get no
/// word ranges.
final class WordChanges {
  WordChanges._(this._ranges);

  final Map<DiffLine, List<CharRange>> _ranges;

  /// The changed ranges in [line], or an empty list.
  List<CharRange> rangesFor(DiffLine line) => _ranges[line] ?? const [];

  /// Default limit in UTF-16 code units per line for inline comparisons.
  static const defaultMaxLineLength = 10000;

  /// Compares one removed line with one added line, without line endings.
  ///
  /// Both lists are empty if emphasis is disabled, the lines share too little
  /// text, or either exceeds [maxLineLength]. Set the limit to 0 to disable it.
  static WordChangeRanges compare(
    String before,
    String after, {
    InlineDiffMode mode = InlineDiffMode.mergedWords,
    int maxLineLength = defaultMaxLineLength,
  }) {
    if (mode == InlineDiffMode.none ||
        (maxLineLength > 0 &&
            (before.length > maxLineLength || after.length > maxLineLength)) ||
        before == after) {
      return const (removed: [], added: []);
    }
    return _compare(before, after, mode);
  }

  /// Computes word changes for every hunk in [diff].
  factory WordChanges.of(
    FileDiff diff, {
    InlineDiffMode mode = InlineDiffMode.mergedWords,
    int maxLineLength = defaultMaxLineLength,
  }) {
    if (mode == InlineDiffMode.none) return WordChanges._(const {});
    final ranges = Map<DiffLine, List<CharRange>>.identity();
    for (final hunk in diff.hunks) {
      final lines = hunk.lines;
      for (final (:start, :addedStart, :pairs, end: _) in hunk.changes) {
        for (var p = 0; p < pairs; p++) {
          final removed = lines[start + p];
          final added = lines[addedStart + p];
          final changes = compare(
            removed.text,
            added.text,
            mode: mode,
            maxLineLength: maxLineLength,
          );
          if (changes.removed.isNotEmpty) ranges[removed] = changes.removed;
          if (changes.added.isNotEmpty) ranges[added] = changes.added;
        }
      }
    }
    return WordChanges._(ranges);
  }
}

final RegExp _word = RegExp(r'[\p{L}\p{N}_]+|\s+|.', unicode: true);

/// Below this share of unchanged non-space text, a pair counts as
/// rewritten and gets no word ranges.
const _minSimilarity = 0.5;

WordChangeRanges _compare(String a, String b, InlineDiffMode mode) {
  final pattern = mode == InlineDiffMode.character
      ? RegExp(r'[\s\S]', unicode: true)
      : _word;
  final aTokens = pattern.allMatches(a).toList();
  final bTokens = pattern.allMatches(b).toList();
  final ids = <String, int>{};
  int id(Match m) => ids.putIfAbsent(m.group(0)!, () => ids.length);
  final edits = myersDiff(
    [for (final t in aTokens) id(t)],
    [for (final t in bTokens) id(t)],
    maxEdits: 200,
  );

  var shared = 0;
  final oldChanged = <CharRange>[];
  final newChanged = <CharRange>[];
  for (final e in edits) {
    switch (e.kind) {
      case EditKind.equal:
        shared += _visibleLength(aTokens[e.oldIndex].group(0)!);
      case EditKind.delete:
        final t = aTokens[e.oldIndex];
        oldChanged.add((start: t.start, end: t.end));
      case EditKind.insert:
        final t = bTokens[e.newIndex];
        newChanged.add((start: t.start, end: t.end));
    }
  }

  final longest = math.max(_visibleLength(a), _visibleLength(b));
  if (longest == 0 || shared / longest < _minSimilarity) {
    return const (removed: [], added: []);
  }
  List<CharRange> finish(List<CharRange> ranges, String text) {
    if (ranges.isEmpty) return const [];
    if (mode == InlineDiffMode.changedSpan) {
      return [(start: ranges.first.start, end: ranges.last.end)];
    }
    return mode == InlineDiffMode.mergedWords ? _merge(ranges, text) : ranges;
  }

  return (removed: finish(oldChanged, a), added: finish(newChanged, b));
}

final RegExp _space = RegExp(r'\s');

int _visibleLength(String s) => s.replaceAll(_space, '').length;

/// Joins ranges that touch or are separated only by whitespace.
List<CharRange> _merge(List<CharRange> ranges, String line) {
  final merged = <CharRange>[];
  for (final r in ranges) {
    if (merged.isNotEmpty &&
        line.substring(merged.last.end, r.start).trim().isEmpty) {
      merged.last = (start: merged.last.start, end: r.end);
    } else {
      merged.add(r);
    }
  }
  return merged;
}
