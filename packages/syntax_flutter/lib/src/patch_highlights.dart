import 'package:flutter/widgets.dart';
import 'package:syntax_core/syntax.dart';

import 'highlight_scheduler.dart';
import 'mounted_window_highlights.dart';
import 'patch_change_index.dart';
import 'window_source.dart';

/// View-owned, bounded source indexes and visible-line word comparisons.
class PatchWindowHighlights {
  /// Uses a scheduler shared by every file and side in the view.
  PatchWindowHighlights(this.scheduler);

  /// Serializes source windows and bounds their retained results.
  final HighlightWindowScheduler scheduler;
  final _sources = MountedResourceCache<WindowSource>(
    maxCodeUnits: 1024 * 1024,
    codeUnits: (source) => source.codeUnits,
  );
  final _words = <_WordPair, WordChangeRanges>{};
  int _wordUnits = 0;
  late final _output = MountedWindowHighlights(() => scheduler);
  var _changeIndexes = Expando<PatchChangeIndex>();

  /// Retains output requested by mounted rows, including unbounded layouts.
  Widget retain(
    Widget Function() builder, {
    List<MountedResourceCache<Object>> also = const [],
  }) => _output.retain(builder, also: [_sources, ...also]);

  final _identities = Expando<int>();
  int _nextIdentity = 0;

  /// Keeps accepted colors independent of the scheduler's source cache.
  void accept(HighlightWindowResult result) => _output.accept(result);

  /// Drops derived indexes and word changes when the source changes.
  void clear() {
    _sources.clear();
    _words.clear();
    _wordUnits = 0;
    _output.clear();
    _changeIndexes = Expando();
    scheduler.clear();
  }

  /// Requests syntax for this row and compares only its changed-word pair.
  List<DiffSegment> segments(
    FileDiff file,
    DiffLine line,
    Highlighter highlighter,
    SyntaxTheme theme,
    String? language,
    InlineDiffMode mode,
  ) {
    final old = line.kind == DiffLineKind.removed;
    final number = old ? line.oldNumber : line.newNumber;
    final full = old ? file.oldLines : file.newLines;
    final compareWords =
        mode != InlineDiffMode.none && line.kind != DiffLineKind.context;
    final hunkIndex = number != null && (full == null || compareWords)
        ? file.hunkIndexForLine(number, oldSide: old)
        : -1;
    final hunk = hunkIndex < 0 ? null : file.hunks[hunkIndex];
    final sourceHunk = full == null ? hunkIndex : -1;
    final snapshot = _identities[file] ??= _nextIdentity++;
    final key = (snapshot, old, sourceHunk);
    final source = _sources.resourceFor(
      key,
      () => WindowSource.lines(
        full ??
            [
              for (final l in hunk?.lines ?? const <DiffLine>[])
                if (old
                    ? l.kind != DiffLineKind.added
                    : l.kind != DiffLineKind.removed)
                  l.text,
            ],
      ),
    )!;
    final first = full != null ? 1 : (old ? hunk?.oldStart : hunk?.newStart);
    final index = number == null || first == null ? -1 : number - first;
    final effectiveLanguage =
        language ??
        file.language ??
        highlighter.languageForPath(file.path)?.name ??
        '';
    final id = '${file.id}:$snapshot:$sourceHunk:$old';
    final valid = index >= 0 && index < source.length;
    return windowSegments(
      line.text,
      valid ? source.offsets[index] : 0,
      valid
          ? _output.rangesFor(
              source,
              index,
              id,
              file.revision,
              effectiveLanguage,
            )
          : null,
      TokenStyle(foreground: theme.foreground),
      compareWords && hunk != null ? _changes(hunk, line, mode) : const [],
    );
  }

  List<CharRange> _changes(DiffHunk hunk, DiffLine line, InlineDiffMode mode) {
    final index = _changeIndexes[hunk] ??= PatchChangeIndex(hunk);
    final pair = index.pairFor(line);
    if (pair == null) return const [];
    final (before, after) = pair;
    // Keep oversized strings out of the cache, even its key hashing.
    if (before.text.length > WordChanges.defaultMaxLineLength ||
        after.text.length > WordChanges.defaultMaxLineLength) {
      return const [];
    }
    final key = (before: before.text, after: after.text, mode: mode);
    final cached = _words.remove(key);
    if (cached == null) _wordUnits += key.before.length + key.after.length;
    final words =
        cached ?? WordChanges.compare(key.before, key.after, mode: mode);
    _words[key] = words;
    while (_words.length > 256 || _wordUnits > 1024 * 1024) {
      final oldest = _words.keys.first;
      _words.remove(oldest);
      _wordUnits -= oldest.before.length + oldest.after.length;
    }
    return line.kind == DiffLineKind.removed ? words.removed : words.added;
  }
}

// Pair-relative ranges can be reused across files and line numbers.
typedef _WordPair = ({String before, String after, InlineDiffMode mode});
