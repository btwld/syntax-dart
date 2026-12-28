import 'package:flutter/painting.dart';

/// Measurements of a code text style that both views size their rows and
/// line-number gutters from.
final class CodeMetrics {
  /// Measures [style] at [scaler], with [strut] when the view forces one.
  CodeMetrics(this.style, this.scaler, {this.strut});

  /// The code text style.
  final TextStyle style;

  /// The text scaler in effect.
  final TextScaler scaler;

  /// The strut the view lays its lines out with, if any.
  final StrutStyle? strut;

  /// Lays out [text] on one line. The caller disposes the painter.
  TextPainter measure(String text) => TextPainter(
    text: TextSpan(text: text, style: style),
    strutStyle: strut,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  late final (double height, String widestDigit) _digits = () {
    final zero = measure('0');
    final height = zero.height;
    var widest = '0';
    var widestWidth = zero.width;
    zero.dispose();
    // Figures can be proportional.
    for (var d = 1; d <= 9; d++) {
      final painter = measure('$d');
      if (painter.width > widestWidth) {
        widest = '$d';
        widestWidth = painter.width;
      }
      painter.dispose();
    }
    return (height, widest);
  }();

  /// Height of one line of code.
  double get lineHeight => _digits.$1;

  /// Width of a line-number column for numbers of up to [digits] digits:
  /// the widest digit that many times, plus padding.
  double gutterWidth(int digits) {
    final painter = measure(_digits.$2 * digits);
    final width = painter.width + 16;
    painter.dispose();
    return width;
  }
}
