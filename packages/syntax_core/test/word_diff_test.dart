import 'package:syntax_core/syntax.dart';
import 'package:test/test.dart';

void main() {
  test('layout and word changes follow the same uneven runs', () {
    final file = parsePatch(
      '--- a/a.txt\n+++ b/a.txt\n@@ -1,6 +1,6 @@\n'
      ' head\n-value 1\n-extra removal\n+value 2\n'
      ' middle\n-value 3\n+value 4\n+extra addition\n tail\n',
    ).single;
    final hunk = file.hunks.single;
    expect(hunk.changes, [
      (start: 1, addedStart: 3, end: 4, pairs: 1),
      (start: 5, addedStart: 6, end: 8, pairs: 1),
    ]);
    final unified = DiffLayout([file]).whereType<DiffLineRow>();
    expect(unified.map((r) => r.line), hunk.lines);
    final split = DiffLayout([
      file,
    ], mode: DiffMode.split).whereType<DiffPairRow>();
    expect(split.map((r) => (r.left?.text, r.right?.text)), [
      ('head', 'head'),
      ('value 1', 'value 2'),
      ('extra removal', null),
      ('middle', 'middle'),
      ('value 3', 'value 4'),
      (null, 'extra addition'),
      ('tail', 'tail'),
    ]);
    final words = WordChanges.of(file);
    expect(
      hunk.lines
          .where((line) => words.rangesFor(line).isNotEmpty)
          .map((l) => l.text),
      ['value 1', 'value 2', 'value 3', 'value 4'],
    );
  });

  test('pair comparisons use UTF-16 offsets and ignore line endings', () {
    const before = 'final a b = "🐍";';
    const after = 'final x y = "🐢";';
    final file = diffTexts('$before\r\n', after);
    final lines = file.hunks.single.lines;
    for (final mode in InlineDiffMode.values) {
      final pair = WordChanges.compare(before, after, mode: mode);
      final fileChanges = WordChanges.of(file, mode: mode);
      expect(pair.removed, fileChanges.rangesFor(lines.first));
      expect(pair.added, fileChanges.rangesFor(lines.last));
      if (mode == InlineDiffMode.none) {
        expect(pair.removed, isEmpty);
        expect(pair.added, isEmpty);
      }
    }
    final pair = WordChanges.compare(
      before,
      after,
      mode: InlineDiffMode.character,
    );
    expect(pair.removed.last, (start: 13, end: 15));
    expect(pair.added.last, (start: 13, end: 15));
  });

  test('the maximum line length applies to either side of a pair', () {
    final prefix = 'a' * (WordChanges.defaultMaxLineLength - 2);
    final before = '$prefix=1';
    final after = '$prefix=2';
    expect(WordChanges.compare(before, after).added, isNotEmpty);
    expect(WordChanges.compare('$before;', after).added, isEmpty);
    expect(WordChanges.compare(before, '$after;').removed, isEmpty);
    expect(
      WordChanges.compare(before, '$after;', maxLineLength: 0).removed,
      isNotEmpty,
    );
  });
}
