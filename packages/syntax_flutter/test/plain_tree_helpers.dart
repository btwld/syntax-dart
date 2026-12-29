import 'package:flutter/material.dart'
    show Icon, InkWell, Material, MaterialLocalizations, Theme, Tooltip;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Helpers for checking that the views render without Material.

// Ported from code_review_flutter/test/neutral_review_test.dart's neutral host
// and keyboard/disabled semantics cases. No Material localization exception.
Widget neutralApp(Widget child) => WidgetsApp(
  color: const Color(0xff202124),
  onGenerateRoute: (_) => PageRouteBuilder<void>(
    pageBuilder: (_, _, _) => DefaultTextStyle(
      style: const TextStyle(fontSize: 14, color: Color(0xffeeeeee)),
      child: child,
    ),
  ),
);

void expectPlainTree(WidgetTester tester) {
  for (final type in [Material, InkWell, Tooltip, Icon, Theme]) {
    expect(find.byType(type), findsNothing, reason: 'Found $type');
  }
  for (final element in find.byType(SelectableRegion).evaluate()) {
    expect(
      Localizations.of<MaterialLocalizations>(element, MaterialLocalizations),
      isNull,
    );
  }
  for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
    expect(text.text.style?.fontFamily, isNot('MaterialIcons'));
  }
  expect(tester.takeException(), isNull);
}

Future<void> focusAction(WidgetTester tester, Finder child) async {
  final control = find
      .ancestor(of: child, matching: find.byType(FocusableActionDetector))
      .first;
  Focus.of(
    tester.element(
      find
          .descendant(of: control, matching: find.byType(GestureDetector))
          .first,
    ),
  ).requestFocus();
  await tester.pump();
}
