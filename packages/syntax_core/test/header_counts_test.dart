import 'dart:collection';

import 'package:syntax_core/syntax.dart';
import 'package:test/test.dart';

final class _Lines extends UnmodifiableListView<DiffLine> {
  _Lines(super.source);

  int reads = 0;

  @override
  DiffLine operator [](int index) {
    reads++;
    return super[index];
  }
}

class _Labels extends DiffLabels {
  @override
  String fileHeader(FileDiff file) => '+${file.additions} −${file.deletions}';
}

void main() {
  test('header counters, bar and labels share one pass per file', () {
    final lines = _Lines([
      const DiffLine(DiffLineKind.context, 'same', oldNumber: 1, newNumber: 1),
      const DiffLine(DiffLineKind.removed, 'old', oldNumber: 2),
      for (var i = 2; i < 1000; i++)
        DiffLine(DiffLineKind.added, 'line $i', newNumber: i),
    ]);
    final file = FileDiff(
      oldPath: 'a',
      newPath: 'a',
      kind: FileDiffKind.modified,
      hunks: [
        // Partial patches can report inaccurate hunk sizes.
        DiffHunk(
          oldStart: 1,
          oldCount: 9,
          newStart: 1,
          newCount: 9,
          lines: lines,
        ),
      ],
    );
    expect(lines.reads, 0);
    expect((file.additions, file.deletions), (998, 1));
    expect(file.changeBlocks(), (added: 4, removed: 1));
    expect(
      const DiffLabels().fileHeader(file),
      'Modified, a, 998 additions, 1 deletion',
    );
    expect(_Labels().fileHeader(file), '+998 −1');
    expect(lines.reads, 1000);

    // Even the same ID and revision can describe a different snapshot.
    final replacement = file.copyWith(hunks: const []);
    expect(replacement.changeBlocks(), (added: 0, removed: 0));
    expect((replacement.deletions, replacement.additions), (0, 0));
    expect(file.additions, 998);
    expect(lines.reads, 1000);
  });
}
