import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// How wide the code is, which sets how far it scrolls sideways.
///
/// It starts from a guess at the width of one line, the longest by
/// characters, and grows when a block turns out wider, for example with
/// wide characters. Once the block holding that line is laid out, its
/// measured width replaces the guess, which may have been too wide.
final class LineWidths {
  /// Starts from [guess], the width of a line in block [guessBlock].
  LineWidths(this._guess, {required this.guessBlock});

  final double _guess;

  /// The block holding the line [max] was first guessed from.
  final int guessBlock;

  final _measured = <int, double>{};

  /// The content width the horizontal scroll covers.
  double get max {
    var widest = _measured.containsKey(guessBlock) ? 0.0 : _guess;
    for (final width in _measured.values) {
      if (width > widest) widest = width;
    }
    return widest;
  }

  RenderHorizontalExtent? _extent;
  bool _scheduled = false;

  void _report(int block, double width) {
    final before = max;
    _measured[block] = width;
    if (max == before) return;
    final extent = _extent;
    // Blocks laid out inside the extent's own layout are picked up by it.
    if (extent == null || extent._layingOut || _scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (_extent case final extent? when extent.attached) {
        extent.markNeedsLayout();
      }
    });
  }
}

/// Gives a horizontal [Scrollable] its extent: the viewport is the width
/// after the gutter, and the content is [widths]' max. The child, the
/// vertical list of rows, keeps the full width; each row shifts its own
/// code with a [ShiftedCode].
class HorizontalExtent extends SingleChildRenderObjectWidget {
  /// Sizes [offset] for [child]'s rows.
  const HorizontalExtent({
    super.key,
    required this.offset,
    required this.widths,
    required this.gutterWidth,
    super.child,
  });

  /// The horizontal scroll offset.
  final ViewportOffset offset;

  /// The content width.
  final LineWidths widths;

  /// The width of the line numbers, which don't scroll sideways.
  final double gutterWidth;

  @override
  RenderHorizontalExtent createRenderObject(BuildContext context) =>
      RenderHorizontalExtent(offset, widths, gutterWidth);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHorizontalExtent renderObject,
  ) {
    renderObject
      ..offset = offset
      ..widths = widths
      ..gutterWidth = gutterWidth;
  }
}

/// The render object of [HorizontalExtent].
class RenderHorizontalExtent extends RenderProxyBox {
  /// Sizes [offset] for its child's rows.
  RenderHorizontalExtent(this._offset, this._widths, this._gutterWidth);

  ViewportOffset _offset;

  /// The horizontal scroll offset.
  set offset(ViewportOffset value) {
    if (identical(value, _offset)) return;
    _offset = value;
    markNeedsLayout();
  }

  LineWidths _widths;

  /// The content width.
  set widths(LineWidths value) {
    if (identical(value, _widths)) return;
    if (attached) {
      _widths._extent = null;
      value._extent = this;
    }
    _widths = value;
    markNeedsLayout();
  }

  double _gutterWidth;

  /// The width of the line numbers.
  set gutterWidth(double value) {
    if (value == _gutterWidth) return;
    _gutterWidth = value;
    markNeedsLayout();
  }

  bool _layingOut = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _widths._extent = this;
  }

  @override
  void detach() {
    if (identical(_widths._extent, this)) _widths._extent = null;
    super.detach();
  }

  @override
  void performLayout() {
    _layingOut = true;
    try {
      super.performLayout();
    } finally {
      _layingOut = false;
    }
    final viewport = math.max(0.0, size.width - _gutterWidth);
    _offset.applyViewportDimension(viewport);
    _offset.applyContentDimensions(0, math.max(0.0, _widths.max - viewport));
  }
}

/// Code that scrolls sideways: lays [child] out at its full width, and
/// paints and hit-tests it moved left by [offset]'s pixels, clipped to its
/// own box.
class ShiftedCode extends SingleChildRenderObjectWidget {
  /// Shifts [child] by [offset], reporting its width to [widths] as
  /// [block]'s.
  const ShiftedCode({
    super.key,
    required this.block,
    required this.offset,
    required this.widths,
    super.child,
  });

  /// The block [child] shows.
  final int block;

  /// The horizontal scroll offset.
  final ViewportOffset offset;

  /// Where the line's width is reported.
  final LineWidths widths;

  @override
  RenderShiftedCode createRenderObject(BuildContext context) =>
      RenderShiftedCode(block, offset, widths);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderShiftedCode renderObject,
  ) {
    renderObject
      ..block = block
      ..offset = offset
      ..widths = widths;
  }
}

/// The render object of [ShiftedCode].
class RenderShiftedCode extends RenderProxyBox {
  /// Shifts its child by [offset], reporting its width to [widths] as
  /// [block]'s.
  RenderShiftedCode(this._block, this._offset, this._widths);

  int _block;

  /// The block the child shows.
  set block(int value) {
    if (value == _block) return;
    _block = value;
    markNeedsLayout();
  }

  ViewportOffset _offset;

  /// The horizontal scroll offset.
  set offset(ViewportOffset value) {
    if (identical(value, _offset)) return;
    if (attached) {
      _offset.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _offset = value;
    markNeedsPaint();
  }

  LineWidths _widths;

  /// Where the line's width is reported.
  set widths(LineWidths value) {
    if (identical(value, _widths)) return;
    _widths = value;
    markNeedsLayout();
  }

  double get _shift => _offset.hasPixels ? _offset.pixels : 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _offset.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _offset.removeListener(markNeedsPaint);
    super.detach();
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) =>
      BoxConstraints(
        minHeight: constraints.minHeight,
        maxHeight: constraints.maxHeight,
      );

  Size _sizeFor(BoxConstraints constraints, Size child) =>
      constraints.constrain(
        Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : child.width,
          child.height,
        ),
      );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return _sizeFor(
      constraints,
      child.getDryLayout(_childConstraints(constraints)),
    );
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_childConstraints(constraints), parentUsesSize: true);
    _widths._report(_block, child.size.width);
    size = _sizeFor(constraints, child.size);
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, offset) =>
          context.paintChild(child, offset.translate(-_shift, 0)),
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null || !(Offset.zero & size).contains(position)) {
      return false;
    }
    return result.addWithPaintOffset(
      offset: Offset(-_shift, 0),
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(-_shift, 0, 0, 1);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// A [StaticSelectionContainerDelegate] that asks for a frame when a
/// selectable registers.
///
/// Flutter takes in new selectables after a frame. Containers nested as
/// deep as a row inside two scroll views register after the frame that
/// built them, so without another frame the code can't be selected until
/// something else repaints.
class RowSelectionDelegate extends StaticSelectionContainerDelegate {
  @override
  void add(Selectable selectable) {
    super.add(selectable);
    SchedulerBinding.instance.ensureVisualUpdate();
  }
}

/// A row's delegate that also reports where each character-level selection
/// edge lands in the row's text, for views that keep selection endpoints
/// after their rows scroll away.
class EdgeRowSelectionDelegate extends RowSelectionDelegate {
  /// Receives an edge update and its offset into this row's text: the
  /// offset within the row, or the row's start or end when the edge is
  /// before or after it.
  void Function(SelectionEdgeUpdateEvent event, int offset)? onEdge;

  /// Whether [event]'s position is within this row's height. A row parked
  /// outside the viewport has no usable transform and contains nothing.
  bool containsEdge(SelectionEdgeUpdateEvent event) {
    final inverse = Matrix4.tryInvert(getTransformTo(null));
    if (inverse == null) return false;
    final local = MatrixUtils.transformPoint(inverse, event.globalPosition);
    return local.isFinite && local.dy >= 0 && local.dy < containerSize.height;
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    final result = super.dispatchSelectionEvent(event);
    if (event is SelectionEdgeUpdateEvent &&
        event.granularity == TextGranularity.character) {
      final range = getSelection();
      final offset = range != null
          ? (event.type == SelectionEventType.startEdgeUpdate
                ? range.startOffset
                : range.endOffset)
          : switch (result) {
              SelectionResult.previous => 0,
              SelectionResult.next => contentLength,
              _ => null,
            };
      if (offset != null) onEdge?.call(event, offset);
    }
    return result;
  }
}

/// How many lines each row of [HighlightedCode] shows, as one paragraph.
///
/// A paragraph costs a fixed amount to lay out, and much more per style
/// run once it holds thousands; a few dozen lines keep both small, and
/// the rows small enough to build only those on screen.
const linesPerBlock = 32;

/// Selection over blocks of code.
///
/// A [SelectableRegion] over separate paragraphs copies them without line
/// breaks, and only the rows that were built. Rows that hold part of the
/// selection stay alive when they scroll away, so the first and last
/// selected blocks are always here; this delegate copies from the first
/// to the last, with line breaks, taking every block between them from
/// [lines]. Select all copies every line, built or not. Copies keep the
/// code's line breaks, `\r\n` included.
final class CodeSelectionDelegate extends RowSelectionDelegate {
  /// Source lines per selectable paragraph; defaults to the block renderer.
  int blockSize = linesPerBlock;

  /// The code's lines as they are, split on `\n`, so a line before a CRLF
  /// break ends with its `\r`. Blocks show them without it.
  List<String> lines = const [];

  /// The selection delegates of the blocks that are built, by block.
  final _blocks = <int, RowSelectionDelegate>{};

  /// The built blocks that hold part of the selection.
  final _selected = SplayTreeSet<int>();

  final _listeners = <int, VoidCallback>{};

  // Flutter can clear a collapsed paragraph at an edge of a multi-paragraph
  // selection. Preserve its source position before that geometry is discarded.
  (int, int)? _startBoundary;
  (int, int)? _endBoundary;

  void _recordBoundary(
    int block,
    EdgeRowSelectionDelegate delegate,
    SelectionEdgeUpdateEvent event,
    int offset,
  ) {
    if (blockSize != 1 || !delegate.containsEdge(event)) return;
    if (event.type == SelectionEventType.startEdgeUpdate) {
      _startBoundary = _position(block, offset);
    } else {
      _endBoundary = _position(block, offset);
    }
    onSelectedBlocksChanged?.call();
  }

  /// Everything is selected, including lines that were never built.
  bool _all = false;

  /// Called when a block starts or stops holding part of the selection.
  VoidCallback? onSelectedBlocksChanged;

  /// Whether any mounted block currently holds part of the selection.
  bool get hasSelection => _selected.isNotEmpty;

  /// Whether [block] is built and holds part of the selection.
  bool isSelected(int block) => _selected.contains(block);

  /// Endpoints retained by an indexed viewport during native text selection.
  Set<int> get selectedEndpoints {
    final endpoints = {
      if (_selected.isNotEmpty) ...{_selected.first, _selected.last},
      if (_startBoundary case final start?) start.$1 ~/ blockSize,
      if (_endBoundary case final end?) end.$1 ~/ blockSize,
    };
    if (endpoints.isEmpty) return const {};
    return {endpoints.reduce(math.min), endpoints.reduce(math.max)};
  }

  /// Starts tracking the delegate of [block].
  void addBlock(int block, RowSelectionDelegate delegate) {
    removeBlock(block);
    _blocks[block] = delegate;
    void listener() {
      final changed = delegate.value.hasSelection
          ? _selected.add(block)
          : _selected.remove(block);
      if (changed) onSelectedBlocksChanged?.call();
    }

    _listeners[block] = listener;
    delegate.addListener(listener);
    listener();
  }

  /// Stops tracking [block], if [delegate] is still its delegate.
  void removeBlock(int block, [RowSelectionDelegate? delegate]) {
    final current = _blocks[block];
    if (current == null ||
        (delegate != null && !identical(delegate, current))) {
      return;
    }
    current.removeListener(_listeners.remove(block)!);
    _blocks.remove(block);
    _selected.remove(block);
  }

  /// The length of [line] as a block shows it, without a trailing `\r`.
  int _shownLength(int line) {
    final text = lines[line];
    return text.endsWith('\r') ? text.length - 1 : text.length;
  }

  /// The line and column of [offset] into [block]'s text.
  (int, int) _position(int block, int offset) {
    var line = block * blockSize;
    final last = math.min(line + blockSize, lines.length) - 1;
    while (line < last && offset > _shownLength(line)) {
      offset -= _shownLength(line) + 1;
      line++;
    }
    return (line, math.min(offset, _shownLength(line)));
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    _all = event is SelectAllSelectionEvent;
    if (event is SelectionEdgeUpdateEvent) {
      if (event.type == SelectionEventType.startEdgeUpdate) {
        _startBoundary = null;
      } else {
        _endBoundary = null;
      }
    } else {
      _startBoundary = _endBoundary = null;
    }
    return super.dispatchSelectionEvent(event);
  }

  @override
  SelectedContent? getSelectedContent() {
    if (_all) return SelectedContent(plainText: lines.join('\n'));
    // Native geometry may collapse onto the preceding paragraph's end while
    // both source boundaries point to the next line's start. Those equivalent
    // carets must not manufacture a selected separator.
    final hasBoundaryRange =
        _startBoundary != null &&
        _endBoundary != null &&
        _startBoundary != _endBoundary;
    if (!hasBoundaryRange && value.status != SelectionStatus.uncollapsed) {
      return null;
    }
    final positions = <(int, int)>[?_startBoundary, ?_endBoundary];
    if (_selected.isNotEmpty) {
      final first = _selected.first;
      final last = _selected.last;
      final firstRange = _blocks[first]!.getSelection();
      final lastRange = _blocks[last]!.getSelection();
      if (firstRange == null || lastRange == null) {
        return super.getSelectedContent();
      }
      positions.add(
        _position(
          first,
          math.min(firstRange.startOffset, firstRange.endOffset),
        ),
      );
      positions.add(
        _position(last, math.max(lastRange.startOffset, lastRange.endOffset)),
      );
    }
    if (positions.isEmpty) return null;
    positions.sort(
      (a, b) => a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1),
    );
    final (top, from) = positions.first;
    final (bottom, to) = positions.last;
    final buffer = StringBuffer();
    for (var line = top; line <= bottom; line++) {
      final text = lines[line];
      if (line > top) buffer.write('\n');
      // Lines before the last keep their `\r`, so a CRLF break stays one;
      // so does a `\r` that ends the code.
      final end =
          line < bottom ||
              (to == _shownLength(line) && line == lines.length - 1)
          ? text.length
          : to;
      buffer.write(text.substring(line == top ? from : 0, end));
    }
    final text = buffer.toString();
    if (text.isEmpty) return null;
    return SelectedContent(plainText: text);
  }

  @override
  void dispose() {
    for (final block in [..._blocks.keys]) {
      removeBlock(block);
    }
    super.dispose();
  }
}

/// A block of [linesPerBlock] lines of [HighlightedCode], the last one
/// maybe fewer: optional line numbers, then the code.
class CodeBlock extends StatefulWidget {
  /// Shows block [index] of the code as [span].
  const CodeBlock({
    super.key,
    required this.index,
    required this.span,
    required this.strut,
    required this.softWrap,
    this.numbers,
    this.gutterWidth = 0,
    this.offset,
    this.widths,
    this.selection,
  });

  /// The block's index; its first line is `index * linesPerBlock`.
  final int index;

  /// The block's code, styled, with a line break between lines.
  final TextSpan span;

  /// Gives every line, and its number, the same height.
  final StrutStyle strut;

  /// Whether lines wrap instead of scrolling sideways.
  final bool softWrap;

  /// The line numbers, one per line, styled; `null` hides the gutter.
  final TextSpan? numbers;

  /// The width of the line numbers, including the space after them.
  final double gutterWidth;

  /// The horizontal scroll offset. `null` when the code wraps.
  final ViewportOffset? offset;

  /// Where the block's width is reported; set with [offset].
  final LineWidths? widths;

  /// Tracks the block's selection; `null` when the code isn't selectable.
  final CodeSelectionDelegate? selection;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  EdgeRowSelectionDelegate? _delegate;

  /// Keeps the selection container, and its delegate's context, when line
  /// numbers or wrapping change what wraps it.
  final _containerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _register();
  }

  @override
  void didUpdateWidget(CodeBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selection != widget.selection ||
        oldWidget.index != widget.index) {
      oldWidget.selection?.removeBlock(oldWidget.index, _delegate);
      _register();
    }
  }

  void _register() {
    final selection = widget.selection;
    if (selection == null) return;
    final delegate = _delegate ??= EdgeRowSelectionDelegate();
    delegate.onEdge = (event, offset) =>
        selection._recordBoundary(widget.index, delegate, event, offset);
    selection.addBlock(widget.index, delegate);
  }

  @override
  void dispose() {
    widget.selection?.removeBlock(widget.index, _delegate);
    _delegate?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget code = Text.rich(
      widget.span,
      strutStyle: widget.strut,
      softWrap: widget.softWrap,
    );
    if (_delegate case final delegate? when widget.selection != null) {
      code = SelectionContainer(
        key: _containerKey,
        delegate: delegate,
        child: code,
      );
    }
    if (widget.offset case final offset?) {
      code = ShiftedCode(
        block: widget.index,
        offset: offset,
        widths: widget.widths!,
        child: code,
      );
    }
    final numbers = widget.numbers;
    if (numbers == null) return code;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Numbers are neither copied nor read out with the code.
        SizedBox(
          width: widget.gutterWidth,
          child: SelectionContainer.disabled(
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text.rich(
                  numbers,
                  textAlign: TextAlign.right,
                  strutStyle: widget.strut,
                  softWrap: false,
                ),
              ),
            ),
          ),
        ),
        Expanded(child: code),
      ],
    );
  }
}
