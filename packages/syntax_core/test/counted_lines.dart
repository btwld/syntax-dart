import 'dart:collection';

final class CountedLines extends ListBase<String> {
  CountedLines(this._lines);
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
