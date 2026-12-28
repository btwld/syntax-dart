import 'dart:collection';

import 'package:syntax_core/langs/dart.dart';
import 'package:syntax_core/syntax.dart';
import 'package:syntax_core/themes/github_dark.dart';
import 'package:test/test.dart';

String _numbered(int count, {String ending = '\n'}) =>
    [for (var i = 1; i <= count; i++) 'line $i$ending'].join();

void main() {
  group('FileDiff coordinates', () {
    // Line 5 changes and line 15 is deleted, with no context around either.
    final lines = [for (var i = 1; i <= 20; i++) 'line $i'];
    final edited = [...lines]
      ..[4] = 'changed'
      ..removeAt(14);
    final file = diffTexts(
      '${lines.join('\n')}\n',
      '${edited.join('\n')}\n',
      path: 'a.txt',
      contextLines: 0,
    );

    test('a hunk without lines on one side ends on the line before it', () {
      final [changed, deleted] = file.hunks;
      expect((changed.oldEnd, changed.newEnd), (5, 5));
      expect((deleted.oldStart, deleted.oldCount, deleted.oldEnd), (15, 1, 15));
      expect((deleted.newStart, deleted.newCount, deleted.newEnd), (14, 0, 14));
    });

    test('hunkIndexForLine finds the covering hunk on each side', () {
      expect(file.hunkIndexForLine(5), 0);
      expect(file.hunkIndexForLine(5, oldSide: true), 0);
      expect(file.hunkIndexForLine(15, oldSide: true), 1);
      // The deletion covers no new line, not even the one before it.
      expect(file.hunkIndexForLine(14), -1);
      expect(file.hunkIndexForLine(15), -1);
      expect(file.hunkIndexForLine(4), -1);
      expect(file.hunkIndexForLine(0), -1);
    });

    test('hunkIndexForLine keeps the first of overlapping hunks', () {
      const hunk = DiffHunk(
        oldStart: 3,
        oldCount: 4,
        newStart: 3,
        newCount: 4,
        lines: [],
      );
      const overlapping = FileDiff(
        oldPath: 'a',
        newPath: 'a',
        kind: FileDiffKind.modified,
        hunks: [hunk, hunk],
      );
      expect(overlapping.hunkIndexForLine(4), 0);
      expect(overlapping.hunkIndexForLine(7), -1);
    });

    test('gapBounds matches the rows an expanded layout shows', () {
      expect(file.gapBounds(0), (first: 1, last: 4, oldShift: 0));
      expect(file.gapBounds(1), (first: 6, last: 14, oldShift: 0));
      // After a pure deletion the gap starts on the line after the one the
      // hunk names, and old numbers run one ahead.
      expect(file.gapBounds(2), (first: 15, last: 19, oldShift: 1));
      expect(() => file.gapBounds(3), throwsRangeError);

      final layout = DiffLayout([file], expandAll: true);
      for (var gap = 0; gap <= file.hunks.length; gap++) {
        final (:first, :last, :oldShift) = file.gapBounds(gap);
        for (final n in [first, last]) {
          final row = layout[layout.rowForLine(0, n)!] as DiffLineRow;
          expect(row.line.kind, DiffLineKind.context);
          expect(row.line.newNumber, n);
          expect(row.line.oldNumber, n + oldShift);
          expect(row.line.text, file.newLines![n - 1]);
        }
      }
    });

    test('a partial patch has no lines after its last hunk', () {
      final partial = parsePatch(
        'diff --git a/a.txt b/a.txt\n'
        '--- a/a.txt\n'
        '+++ b/a.txt\n'
        '@@ -5 +5 @@\n'
        '-line 5\n'
        '+changed\n',
      ).single;
      expect(partial.gapBounds(0), (first: 1, last: 4, oldShift: 0));
      expect(partial.gapBounds(1), (first: 6, last: 5, oldShift: 0));
    });

    test('lineNumberDigits sizes a gutter for every line of both sides', () {
      expect(file.lineNumberDigits, 2);
      expect(diffTexts('', 'a\n').lineNumberDigits, 1);
      expect(diffTexts(_numbered(100), _numbered(99)).lineNumberDigits, 3);
    });
  });

  group('expanded context', () {
    test('marks a last line without a line break, as its hunk would', () {
      final old = '${_numbered(7, ending: '\r\n')}last';
      final file = diffTexts(
        old,
        old.replaceFirst('line 1\r\n', 'first\r\n'),
        contextLines: 1,
      );
      final context = [
        for (final row in DiffLayout([file], expandAll: true))
          if (row case DiffLineRow(
            :final line,
          ) when line.kind == DiffLineKind.context)
            line,
      ];
      expect(context.map((line) => line.newNumber), [2, 3, 4, 5, 6, 7, 8]);
      expect(context.take(6).any((line) => line.noNewlineAtEnd), isFalse);
      expect(context.last.text, 'last');
      expect(context.last.noNewlineAtEnd, isTrue);

      for (final ending in ['\n', '\r', '\r\n']) {
        final terminated = diffTexts('a\nb\nc$ending', 'A\nb\nc$ending');
        final last = DiffLayout([terminated], expandAll: true).last;
        expect((last as DiffLineRow).line.noNewlineAtEnd, isFalse);
      }
    });

    test('reads no source line to lay out or look up rows', () {
      final lines = [for (var i = 0; i < 20000; i++) 'l$i'];
      final source = lines.join('\n');
      final file = diffTexts(source, '$source\nadded', contextLines: 0);
      final counted = _CountedLines(file.newLines!);
      final layout = DiffLayout([
        file.copyWith(newLines: counted),
      ], expandAll: true);
      expect(layout.rowForLine(0, 19990), isNotNull);
      expect(counted.reads, 0);
      expect((layout[19990] as DiffLineRow).line.text, 'l19990');
      expect(counted.reads, 1);
    });

    test('lines without the full text keep the defaults', () {
      const file = FileDiff(
        oldPath: 'a',
        newPath: 'a',
        kind: FileDiffKind.modified,
        oldLines: ['a', 'b', 'c'],
        newLines: ['a', 'B', 'c'],
        hunks: [
          DiffHunk(
            oldStart: 2,
            oldCount: 1,
            newStart: 2,
            newCount: 1,
            lines: [
              DiffLine(DiffLineKind.removed, 'b', oldNumber: 2),
              DiffLine(DiffLineKind.added, 'B', newNumber: 2),
            ],
          ),
        ],
      );
      final last = DiffLayout([file], expandAll: true).last as DiffLineRow;
      expect(last.line.text, 'c');
      expect(last.line.noNewlineAtEnd, isFalse);
      expect(last.line.sourceLineEnding, '\n');
    });
  });

  group('DiffLayout lookups', () {
    final files = [
      for (var f = 0; f < 4; f++)
        diffTexts(
          _numbered(30),
          _numbered(30).replaceFirst('line ${10 + f}\n', 'changed\n'),
          path: 'file$f.txt',
        ),
    ];

    test('rowForFile and rowForLine stay within their own file', () {
      final layout = DiffLayout(files, collapsed: {1});
      for (var f = 0; f < files.length; f++) {
        final header = layout.rowForFile(f)!;
        expect(layout[header], isA<DiffFileHeaderRow>());
        expect(layout[header].file, f);
        final row = layout.rowForLine(f, 10 + f);
        if (f == 1) {
          expect(row, isNull);
        } else {
          expect(layout[row!].file, f);
          expect((layout[row] as DiffLineRow).line.text, 'changed');
        }
        // The old side of the same change is the row before it.
        expect(
          layout.rowForLine(f, 10 + f, oldSide: true),
          f == 1 ? isNull : layout.rowForLine(f, 10 + f)! - 1,
        );
      }
      expect(layout.rowForFile(-1), isNull);
      expect(layout.rowForFile(files.length), isNull);
      expect(layout.rowForLine(files.length, 1), isNull);
      expect(layout.rowForLine(0, 1), isNull, reason: 'in a collapsed gap');
    });
  });

  group('themeTokens', () {
    final highlighter = Highlighter(languages: [dartLanguage]);

    test('merges touching tokens of one style into one substring', () {
      const line = '  final answer = 42; // forty-two, the answer';
      final raw = highlighter.tokenize(line, language: 'dart').single;
      final themed = themeTokens(line, raw, githubDarkTheme);
      expect(themed.map((token) => token.text).join(), line);
      var offset = 0;
      for (var i = 0; i < themed.length; i++) {
        expect(themed[i].offset, offset);
        offset += themed[i].text.length;
        if (i > 0) expect(themed[i].style, isNot(themed[i - 1].style));
      }
      expect(themed.length, lessThan(raw.length));
      expect(themed.last.text, '// forty-two, the answer');
    });

    test('keeps tokens apart when they do not touch', () {
      const line = 'var a = 1;';
      final raw = highlighter.tokenize(line, language: 'dart').single;
      final scopes = raw.first.scopes;
      final themed = themeTokens(line, [
        Token(0, 3, scopes),
        Token(4, 5, scopes),
      ], githubDarkTheme);
      expect(
        [for (final t in themed) (t.offset, t.text)],
        [(0, 'var'), (4, 'a')],
      );
    });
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
