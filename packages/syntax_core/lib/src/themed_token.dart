import 'grammar/grammar.dart';
import 'grammar/scope_stack.dart';
import 'theme/theme.dart';

/// A token with its text and resolved style.
final class ThemedToken {
  /// A token of [text] at [offset] painted with [style].
  const ThemedToken(this.text, this.offset, this.style, this.scopes);

  /// The token's text.
  final String text;

  /// Offset of [text] in its line, in UTF-16 code units.
  final int offset;

  /// How to paint [text].
  final TokenStyle style;

  /// Scopes of the first raw token merged into this one.
  final ScopeStack scopes;

  @override
  String toString() => '${colorToHex(style.foreground)} "$text"';
}

/// Applies [theme] to one line's raw [tokens], merging adjacent tokens with
/// the same style. [tokens] must come from tokenizing [line].
List<ThemedToken> themeTokens(
  String line,
  List<Token> tokens,
  SyntaxTheme theme,
) {
  final result = <ThemedToken>[];
  // A run of touching tokens with one style becomes one substring, so a
  // long line of same-style tokens is not copied once per token.
  Token? first;
  TokenStyle? runStyle;
  var runEnd = 0;
  void flush() {
    final start = first;
    if (start == null) return;
    result.add(
      ThemedToken(
        line.substring(start.start, runEnd),
        start.start,
        runStyle!,
        start.scopes,
      ),
    );
  }

  for (final token in tokens) {
    final style = theme.styleFor(token.scopes);
    if (first == null || style != runStyle || token.start != runEnd) {
      flush();
      first = token;
      runStyle = style;
    }
    runEnd = token.end;
  }
  flush();
  return result;
}
