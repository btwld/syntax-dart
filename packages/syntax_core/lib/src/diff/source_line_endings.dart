/// Lazily resolves the line terminators of a full source.
///
/// Keeps a cursor and sparse checkpoints rather than a document-sized
/// terminator index. Lines of a hunk carry their own terminator; this is
/// for unchanged lines read from the full text.
final class SourceLineEndings {
  /// Reads [source] using its existing [lines], which exclude terminators.
  SourceLineEndings(this.source, this.lines);

  /// Original source including terminators.
  final String source;

  /// Immutable source lines without terminators.
  final List<String> lines;

  static const int _stride = 256;

  /// Where line `1 + i * _stride` starts in [source], for each `i` reached.
  final List<int> _checkpoints = [0];
  int _nextLine = 1;
  int _offset = 0;
  int? _lastLine;
  String _lastEnding = '\n';

  /// Resolves the one-based [line], advancing only as far as requested. A
  /// line before the cursor, or far past it in a part already read, starts
  /// from the closest checkpoint before the line.
  String endingAt(int line) {
    RangeError.checkValueInInterval(line, 1, lines.length, 'line');
    if (_lastLine == line) return _lastEnding;
    final known = (line - 1) ~/ _stride;
    final checkpoint = known < _checkpoints.length
        ? known
        : _checkpoints.length - 1;
    final start = 1 + checkpoint * _stride;
    if (line < _nextLine || start > _nextLine) {
      _nextLine = start;
      _offset = _checkpoints[checkpoint];
    }
    while (_nextLine <= line) {
      _offset += lines[_nextLine - 1].length;
      if (_offset >= source.length) {
        _offset = source.length;
        _lastEnding = '\n';
      } else if (source.codeUnitAt(_offset) == 13) {
        _lastEnding =
            _offset + 1 < source.length && source.codeUnitAt(_offset + 1) == 10
            ? '\r\n'
            : '\r';
        _offset += _lastEnding.length;
      } else {
        _lastEnding = '\n';
        _offset++;
      }
      if (_nextLine % _stride == 0 &&
          _nextLine ~/ _stride == _checkpoints.length) {
        _checkpoints.add(_offset);
      }
      _nextLine++;
    }
    _lastLine = line;
    return _lastEnding;
  }
}
