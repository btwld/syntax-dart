import 'dart:developer';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syntax_flutter/src/diff_text_selection.dart';

/// Helpers shared by the patch view tests.

/// Hosts [child] in a 600 px wide box without Material.
Widget app(Widget child, {double height = 260}) => WidgetsApp(
  color: const Color(0xff000000),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 600, height: height, child: child),
    ),
  ),
);

Offset caret(WidgetTester tester, String text, int column) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.text(text, findRichText: true),
  );
  return paragraph.localToGlobal(
    paragraph.getOffsetForCaret(TextPosition(offset: column), Rect.zero) +
        const Offset(0, 7),
  );
}

Future<void> select(
  WidgetTester tester,
  String first,
  int from,
  String last,
  int to,
) async {
  final gesture = await tester.startGesture(
    caret(tester, first, from),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await gesture.moveTo(caret(tester, last, to));
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

DiffTextSelection selection(WidgetTester tester) => tester
    .widget<DiffSelectableCell>(find.byType(DiffSelectableCell).first)
    .selection;

Future<void> copy(WidgetTester tester, String expected) async {
  String? copied;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    },
  );
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  expect(copied, expected);
}

Offset gutter(
  WidgetTester tester,
  String text, {
  bool old = false,
  bool split = false,
}) {
  final at = caret(tester, text, 0);
  return Offset(at.dx - (old && !split ? 65 : 35), at.dy);
}

/// Waits until the VM has collected garbage at least once.
Future<void> collectGarbage() async {
  final barrier = reachabilityBarrier;
  final storage = <List<int>>[];
  while (reachabilityBarrier < barrier + 2) {
    await Future<void>.delayed(Duration.zero);
    storage.add(List.generate(30000, (n) => n));
    if (storage.length > 100) storage.removeAt(0);
  }
}
