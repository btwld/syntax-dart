import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A line-selection drag over the gutter cells a view has mounted.
///
/// The view registers each cell as it builds, starts the drag on pointer
/// down and forwards pointer moves. The drag reports the cell nearest the
/// pointer and scrolls the enclosing vertical viewports while the pointer
/// rests near an edge.
final class GutterDrag<K extends Object> {
  /// Reports the nearest cell to [onExtend]. Cells that [accepts] rejects
  /// are never reported.
  GutterDrag({
    required TickerProvider vsync,
    required this.onExtend,
    this.accepts,
  }) {
    _autoScroll = vsync.createTicker(_scrollTick);
  }

  /// Receives the key of the cell nearest the pointer while dragging.
  final void Function(K nearest) onExtend;

  /// Limits which cells a drag can reach, such as those of one file.
  final bool Function(K key)? accepts;

  final _cells = <K, BuildContext>{};
  int _pruneAt = _minimumPrune;
  static const _minimumPrune = 64;
  late final Ticker _autoScroll;
  Duration _lastTick = Duration.zero;
  Offset? _pointer;

  /// Whether a drag is in progress.
  bool get isActive => _pointer != null;

  /// Registers the cell for [key] while it builds.
  void track(K key, BuildContext context) {
    // Unmounted cells are dropped whenever the map doubles, so tracking a
    // cell costs constant time however many are mounted.
    if (_cells.length >= _pruneAt) {
      _cells.removeWhere((_, cell) => !cell.mounted);
      _pruneAt = _cells.length * 2 > _minimumPrune
          ? _cells.length * 2
          : _minimumPrune;
    }
    _cells[key] = context;
  }

  /// The mounted cell for [key], if any.
  BuildContext? cell(K key) {
    final cell = _cells[key];
    return cell != null && cell.mounted ? cell : null;
  }

  /// Forgets every cell, for when their keys no longer mean the same lines.
  void clear() => _cells.clear();

  /// Starts a drag with the pointer at the global [position].
  void start(Offset position) => _pointer = position;

  /// Follows the pointer to the global [position] and extends the drag.
  void move(Offset position) {
    if (_pointer == null) return;
    _pointer = position;
    extend();
    if (!_autoScroll.isActive) {
      _lastTick = Duration.zero;
      _autoScroll.start();
    }
  }

  /// Ends the drag.
  void stop() {
    _pointer = null;
    if (_autoScroll.isActive) _autoScroll.stop();
  }

  /// Ends any drag and releases the ticker.
  void dispose() {
    _pointer = null;
    _autoScroll.dispose();
  }

  /// Reports the cell nearest the pointer: the closest row, then the
  /// closest column within it.
  void extend() {
    final pointer = _pointer;
    if (pointer == null) return;
    K? nearest;
    var distance = double.infinity;
    for (final entry in _cells.entries) {
      if (!entry.value.mounted || accepts?.call(entry.key) == false) continue;
      final box = entry.value.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final dy = pointer.dy < rect.top
          ? rect.top - pointer.dy
          : (pointer.dy > rect.bottom ? pointer.dy - rect.bottom : 0.0);
      final dx = pointer.dx < rect.left
          ? rect.left - pointer.dx
          : (pointer.dx > rect.right ? pointer.dx - rect.right : 0.0);
      final delta = dy * 10000 + dx;
      if (delta < distance) {
        nearest = entry.key;
        distance = delta;
      }
    }
    if (nearest != null) onExtend(nearest);
  }

  void _scrollTick(Duration elapsed) {
    final seconds = (elapsed - _lastTick).inMicroseconds / 1000000;
    _lastTick = elapsed;
    final pointer = _pointer;
    if (pointer == null) return;
    final cell = _cells.values.where((cell) => cell.mounted).firstOrNull;
    if (cell == null) return;
    final scrollables = <ScrollableState>[];
    var scrollable = Scrollable.maybeOf(cell, axis: Axis.vertical);
    while (scrollable != null) {
      scrollables.add(scrollable);
      scrollable = Scrollable.maybeOf(scrollable.context, axis: Axis.vertical);
    }
    for (var i = 0; i < scrollables.length; i++) {
      final position = scrollables[i].position;
      if (!position.hasContentDimensions ||
          position.maxScrollExtent == position.minScrollExtent) {
        continue;
      }
      Rect? bounds;
      // Intersect enclosing viewports so a partially visible nested view uses
      // the edge the reader can actually reach.
      for (final enclosing in scrollables.skip(i)) {
        final box = enclosing.context.findRenderObject();
        if (box is! RenderBox || !box.hasSize) continue;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        bounds = bounds?.intersect(rect) ?? rect;
      }
      if (bounds == null || bounds.isEmpty) continue;
      final y = pointer.dy;
      final edge = y < bounds.top + 24
          ? y - bounds.top - 24
          : (y > bounds.bottom - 24 ? y - bounds.bottom + 24 : 0.0);
      final direction = position.axisDirection == AxisDirection.up ? -1 : 1;
      final target =
          (position.pixels + direction * edge.clamp(-100, 100) * 15 * seconds)
              .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (target == position.pixels) continue;
      position.jumpTo(target);
      // The rows under the pointer are only laid out after this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => extend());
      break;
    }
  }
}
