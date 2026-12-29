import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syntax_flutter/src/code_rows.dart';

/// The lines [CodeBlock]s show, by line index, as their spans.
Map<int, TextSpan> shownLines(WidgetTester tester) {
  final lines = <int, TextSpan>{};
  for (final block in tester.widgetList<CodeBlock>(find.byType(CodeBlock))) {
    var line = block.index * linesPerBlock;
    for (final child in block.span.children!.cast<TextSpan>()) {
      if (child.text == '\n' && child.style == null) {
        line++;
      } else {
        lines[line] = child;
      }
    }
  }
  return lines;
}

Finder block(int index) =>
    find.byWidgetPredicate((w) => w is CodeBlock && w.index == index);

/// The paragraph with a block's code; the gutter's comes first.
Finder codeOf(int index) =>
    find.descendant(of: block(index), matching: find.byType(RichText)).last;

/// Records text copied to the clipboard.
String? Function() recordClipboard(WidgetTester tester) {
  String? copied;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return () => copied;
}

/// Copies the selection as the keyboard shortcut does, which keeps it.
Future<void> copy(WidgetTester tester) async {
  Actions.invoke(
    tester.element(
      find.byWidgetPredicate(
        (w) => w is SelectionContainer && w.delegate is CodeSelectionDelegate,
      ),
    ),
    CopySelectionTextIntent.copy,
  );
  await tester.pump();
}
