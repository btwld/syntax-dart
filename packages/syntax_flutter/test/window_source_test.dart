import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syntax_core/themes/github_dark.dart';
import 'package:syntax_flutter/src/code_rows.dart';
import 'package:syntax_flutter/src/window_source.dart';
import 'package:syntax_flutter/syntax_flutter.dart';

void main() {
  const accent = TokenStyle(foreground: 0xFF00FF00);

  test('one index preserves UTF-16 offsets, mixed endings and a final CR', () {
    const code = 'a\r\n😀\n\r\nb\r';
    final controller = CodeViewController(sourceId: 'file', code: code);
    addTearDown(controller.dispose);
    final source = controller.source;
    expect(source.offsets, [0, 3, 6, 8]);
    expect(source.longest, (line: 1, length: 2));
    expect(List.generate(source.length, source.text), ['a', '😀', '', 'b']);
    expect(source.rawLines, code.split('\n'));
    expect(() => source.offsets[0] = 1, throwsUnsupportedError);
    controller.selectLines(2, 0);
    expect(controller.selectedText, 'a\r\n😀\n');
    controller.selectLines(1, 3);
    expect(controller.selectedText, '😀\n\r\nb\r');
    controller.setCode(code, revision: 1);
    expect(controller.source, same(source));
    expect(controller.selectedText, isNull);
    controller.setCode('x\r\n', revision: 1);
    expect(controller.source.offsets, [0, 3]);
    expect(controller.source.text(1), '');
    expect(source.code, code);
  });

  test('window bounds cover the requested line and clip the final window', () {
    final source = WindowSource('x\n' * 128);
    expect(source.bounds(0), (0, 64));
    expect(source.bounds(63), (0, 64));
    expect(source.bounds(64), (64, 128));
    expect(source.bounds(128), (128, 129));
    expect(source.bounds(64, size: source.length), (0, 129));
    expect(WindowSource('').bounds(0), (0, 1));
  });

  testWidgets(
    'controlled view shares the raw index and paints only line text',
    (tester) async {
      final controller = CodeViewController(
        sourceId: 'file',
        code: 'one\r\na😀b\r\n',
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: HighlightedCode.controlled(
            controller: controller,
            language: 'text',
            theme: githubDarkTheme,
            highlighter: Highlighter(),
            executor:
                (
                  request, {
                  required highlighter,
                  required theme,
                  required cancellation,
                }) async => HighlightWindowResult(
                  request: request,
                  grammarRevision: highlighter.revision,
                  theme: theme,
                  ranges: const [StyledRange(6, 8, accent)],
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final delegate = tester
          .widgetList<SelectionContainer>(find.byType(SelectionContainer))
          .map((widget) => widget.delegate)
          .whereType<CodeSelectionDelegate>()
          .single;
      expect(delegate.lines, same(controller.source.rawLines));
      final blocks = tester.widgetList<CodeBlock>(find.byType(CodeBlock));
      final row = blocks.firstWhere((b) => b.index == 1);
      final line = row.span.children!.single as TextSpan;
      expect(line.toPlainText(), 'a😀b');
      final runs = line.children!.cast<TextSpan>();
      expect(runs.map((run) => run.text), ['a', '😀', 'b']);
      expect(runs[1].style?.color?.toARGB32(), accent.foreground);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.selectLines(2, 0);
      expect(controller.selectedText, controller.code);
      expect(tester.takeException(), isNull);
    },
  );
}
