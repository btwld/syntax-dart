import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:syntax_core/syntax.dart';

import 'chrome.dart';
import 'diff_context.dart';
import 'diff_text_selection.dart';
import 'gutter_drag.dart';
import 'highlight_scheduler.dart';
import 'highlighter_scope.dart';
import 'horizontal_scroll.dart';
import 'indexed_viewport.dart';
import 'mounted_window_highlights.dart';
import 'patch_controller.dart';
import 'patch_highlights.dart';
import 'patch_line_endings.dart';
import 'patch_rows.dart';
import 'selectable_region.dart';
import 'selection_chrome.dart';
import 'styles.dart';

part 'patch_composition.dart';
part 'patch_selection.dart';

/// A syntax-highlighted view of code changes.
///
/// Show a `git diff` with [PatchView.fromPatch], compare two versions of a
/// file with [PatchView.fromTexts], or pass [FileDiff]s directly. Each file
/// with a path gets a header with its status and change counts, which
/// reports [onToggleFile] when tapped. Lines show old and new line numbers,
/// the changed words inside edited lines are highlighted, and colors come
/// from [theme]'s diff colors. Long lines wrap unless [wrap] is false. Code
/// reads left to right even in a right-to-left app.
class PatchView<T> extends StatefulWidget {
  /// Shows [files] as they are, with [collapsed] files and [expanded] gaps
  /// owned by the caller.
  const PatchView({
    super.key,
    required List<FileDiff> files,
    required this.theme,
    this.highlighter,
    this.executor,
    this.language,
    DiffMode mode = DiffMode.unified,
    this.collapsed = const {},
    this.expanded = const {},
    this.onToggleFile,
    this.onExpandGap,
    this.textStyle,
    this.selectable = true,
    this.selectionChrome,
    this.shrinkWrap = false,
    this.physics,
    this.padding = const EdgeInsets.all(12),
    this.labels = const DiffLabels(),
    this.inlineDiffMode = InlineDiffMode.mergedWords,
    this.wrap = true,
    this.showBackgrounds = true,
    this.showChangeIndicators = true,
    this.indicators = DiffIndicators.classic,
    this.showLineNumbers = true,
    this.hunkSeparatorStyle = HunkSeparatorStyle.lineInfo,
    this.stickyHeaders = false,
    this.headerBuilder,
    this.hunkBuilder,
    this.scrollController,
    this.leading,
    this.canvasColor,
    this.sectionDecoration,
    this.fileLabelBuilder,
    this.fileFooterBuilder,
    this.rowBelowBuilder,
    this.gutterBuilder,
    this.selectionActionBuilder,
    this.onSelectionChanged,
    this.onVisibleRange,
    this.annotations = const [],
  }) : controller = null,
       _mode = mode,
       _files = files,
       _patch = null,
       _texts = null;

  /// Shows caller-owned patch state, rebuilding when the controller changes.
  ///
  /// The controller owns mode, file/hunk folding, context expansion, selection,
  /// annotations and reveal.
  /// Caller-owned folding parameters belong to the source constructors only.
  /// The owner must dispose the controller after the view stops using it.
  const PatchView.controlled({
    super.key,
    required PatchController<T> this.controller,
    required this.theme,
    this.highlighter,
    this.executor,
    this.language,
    this.textStyle,
    this.selectable = true,
    this.selectionChrome,
    this.physics,
    this.padding = const EdgeInsets.all(12),
    this.labels = const DiffLabels(),
    this.inlineDiffMode = InlineDiffMode.mergedWords,
    this.wrap = true,
    this.showBackgrounds = true,
    this.showChangeIndicators = true,
    this.indicators = DiffIndicators.classic,
    this.showLineNumbers = true,
    this.hunkSeparatorStyle = HunkSeparatorStyle.lineInfo,
    this.stickyHeaders = false,
    this.headerBuilder,
    this.hunkBuilder,
    this.scrollController,
    this.leading,
    this.canvasColor,
    this.sectionDecoration,
    this.fileLabelBuilder,
    this.fileFooterBuilder,
    this.rowBelowBuilder,
    this.gutterBuilder,
    this.selectionActionBuilder,
    this.onSelectionChanged,
    this.onVisibleRange,
  }) : shrinkWrap = false,
       annotations = const [],
       _mode = DiffMode.unified,
       collapsed = const {},
       expanded = const {},
       onToggleFile = null,
       onExpandGap = null,
       _files = null,
       _patch = null,
       _texts = null;

  /// Shows a unified diff, such as the output of `git diff`.
  const PatchView.fromPatch(
    String patch, {
    super.key,
    required this.theme,
    this.highlighter,
    this.executor,
    this.language,
    DiffMode mode = DiffMode.unified,
    this.collapsed = const {},
    this.expanded = const {},
    this.onToggleFile,
    this.onExpandGap,
    this.textStyle,
    this.selectable = true,
    this.selectionChrome,
    this.shrinkWrap = false,
    this.physics,
    this.padding = const EdgeInsets.all(12),
    this.labels = const DiffLabels(),
    this.inlineDiffMode = InlineDiffMode.mergedWords,
    this.wrap = true,
    this.showBackgrounds = true,
    this.showChangeIndicators = true,
    this.indicators = DiffIndicators.classic,
    this.showLineNumbers = true,
    this.hunkSeparatorStyle = HunkSeparatorStyle.lineInfo,
    this.stickyHeaders = false,
    this.headerBuilder,
    this.hunkBuilder,
    this.scrollController,
    this.leading,
    this.canvasColor,
    this.sectionDecoration,
    this.fileLabelBuilder,
    this.fileFooterBuilder,
    this.rowBelowBuilder,
    this.gutterBuilder,
    this.selectionActionBuilder,
    this.onSelectionChanged,
    this.onVisibleRange,
    this.annotations = const [],
  }) : controller = null,
       _mode = mode,
       _files = null,
       _patch = patch,
       _texts = null;

  /// Shows the changes from [oldText] to [newText], with [contextLines]
  /// unchanged lines around each change.
  const PatchView.fromTexts({
    super.key,
    required String oldText,
    required String newText,
    String path = '',
    int contextLines = 3,
    required this.theme,
    this.highlighter,
    this.executor,
    this.language,
    DiffMode mode = DiffMode.unified,
    this.collapsed = const {},
    this.expanded = const {},
    this.onToggleFile,
    this.onExpandGap,
    this.textStyle,
    this.selectable = true,
    this.selectionChrome,
    this.shrinkWrap = false,
    this.physics,
    this.padding = const EdgeInsets.all(12),
    this.labels = const DiffLabels(),
    this.inlineDiffMode = InlineDiffMode.mergedWords,
    this.wrap = true,
    this.showBackgrounds = true,
    this.showChangeIndicators = true,
    this.indicators = DiffIndicators.classic,
    this.showLineNumbers = true,
    this.hunkSeparatorStyle = HunkSeparatorStyle.lineInfo,
    this.stickyHeaders = false,
    this.headerBuilder,
    this.hunkBuilder,
    this.scrollController,
    this.leading,
    this.canvasColor,
    this.sectionDecoration,
    this.fileLabelBuilder,
    this.fileFooterBuilder,
    this.rowBelowBuilder,
    this.gutterBuilder,
    this.selectionActionBuilder,
    this.onSelectionChanged,
    this.onVisibleRange,
    this.annotations = const [],
  }) : controller = null,
       _mode = mode,
       _files = null,
       _patch = null,
       _texts = (oldText, newText, path, contextLines);

  /// Caller-owned state for a controlled view, or null for source constructors.
  final PatchController<T>? controller;

  final List<FileDiff>? _files;
  final String? _patch;
  final (String, String, String, int)? _texts;

  /// Colors for code, line backgrounds and changed words.
  final SyntaxTheme theme;

  /// Defaults to the nearest [HighlighterScope].
  final Highlighter? highlighter;

  /// Optional executor for visible syntax windows, such as a worker isolate.
  /// Calls are serialized across files and both sides of parsed/full diffs.
  /// Without one, large files use cooperative window highlighting.
  final HighlightExecutor? executor;

  /// The language of every file, by name or alias, or `null` to guess from path.
  final String? language;

  /// Whether changes are shown in one column or side by side.
  DiffMode get mode => controller?.mode ?? _mode;
  final DiffMode _mode;

  /// Zero-based indices of files whose lines are hidden.
  final Set<int> collapsed;

  /// Context gaps whose unchanged lines are shown.
  final Set<DiffGapId> expanded;

  /// Called when a file header is tapped or activated.
  final ValueChanged<int>? onToggleFile;

  /// Called when a collapsed context gap is tapped or activated.
  final ValueChanged<DiffGapId>? onExpandGap;

  /// Base style for code and line numbers. Defaults to [defaultCodeTextStyle].
  final TextStyle? textStyle;

  /// Allows selecting and copying code. Line numbers and markers are excluded.
  final bool selectable;

  /// Selection handles, menus, row actions and missing-newline markers.
  ///
  /// Defaults to widgets-only controls that need no app theme or icon font.
  final SyntaxSelectionChrome? selectionChrome;

  /// Sizes the view to its content, for use inside another scroll view.
  final bool shrinkWrap;

  /// Passed to the underlying scroll view.
  final ScrollPhysics? physics;

  /// Space around the files, inside the scroll view.
  final EdgeInsetsGeometry padding;

  /// The words the view shows and announces. Extend [DiffLabels] to translate.
  final DiffLabels labels;

  /// Algorithm for highlighting inline changes.
  final InlineDiffMode inlineDiffMode;

  /// Wraps long lines; false enables synchronized horizontal scrolling.
  final bool wrap;

  /// Paints added and removed line backgrounds.
  final bool showBackgrounds;

  /// Displays addition and removal markers in gutters.
  final bool showChangeIndicators;

  /// Marker style; [showChangeIndicators] can disable every marker.
  final DiffIndicators indicators;

  /// Shows old/new source numbers in gutters.
  final bool showLineNumbers;

  /// Built-in styling for unchanged gaps and section metadata.
  final HunkSeparatorStyle hunkSeparatorStyle;

  /// Keeps the current file header visible above the scroll viewport.
  final bool stickyHeaders;

  /// Replaces a file header; invoke the supplied callback to fold the file.
  final Widget Function(BuildContext, FileDiff, bool, VoidCallback)?
  headerBuilder;

  /// Replaces a hunk separator.
  final Widget Function(BuildContext, FileDiff, DiffHunk)? hunkBuilder;

  /// Optional controller for the underlying vertical viewport.
  final ScrollController? scrollController;

  /// Introduction that scrolls before the first file and its pinned header.
  final Widget? leading;

  /// Color behind file sections and the introduction.
  final Color? canvasColor;

  /// Decoration sliced across individual rows, preserving virtualization.
  ///
  /// Borders and corner radii join at file boundaries and pinned headers.
  /// Gradients and images are painted separately for each row.
  final BoxDecoration? sectionDecoration;

  /// Optional label below the file's header content, including pinned copies.
  final Widget? Function(BuildContext, FileDiff)? fileLabelBuilder;

  /// Optional content after every file, including collapsed and binary files.
  final Widget? Function(BuildContext, FileDiff, bool)? fileFooterBuilder;

  /// Optional application content below a source row, outside copied code.
  ///
  /// The source row's stable identity owns the slot and its measured height.
  /// Drafts can be annotation payloads independent of the current selection.
  final Widget? Function(BuildContext, DiffRowContext<T>)? rowBelowBuilder;

  /// Optional marker reserving 24 pixels even when it returns null.
  ///
  /// Unified context rows offer the newer side; split rows offer each side.
  final Widget? Function(BuildContext, DiffLineContext)? gutterBuilder;

  /// Optional action below the active endpoint of a directed line selection.
  final Widget? Function(BuildContext, DiffSelectionDetails)?
  selectionActionBuilder;

  /// Reports directed gutter selections and clearing by native text selection.
  final ValueChanged<DiffSelection?>? onSelectionChanged;

  /// Visible logical rows, half-open, forwarded from [IndexedCodeViewport].
  /// Includes a leading row when [leading] is supplied.
  final void Function(int start, int end)? onVisibleRange;

  /// Application-owned row payloads for source constructors. Controlled views
  /// use [PatchController.annotations]. Stale revisions are never rendered.
  final List<DiffAnnotation<T>> annotations;

  @override
  State<PatchView<T>> createState() => _PatchViewState<T>();
}

const _sliceBudget = Duration(milliseconds: 6);

class _PatchViewState<T> extends State<PatchView<T>>
    with SingleTickerProviderStateMixin {
  late ScrollController _scroll;
  int? _stickyFile;
  final _nativeSelection = DiffTextSelection();
  final _lineFocus = FocusNode();
  late final _drag = GutterDrag<(int, DiffSide, int)>(
    vsync: this,
    // A drag stays within the file it started in.
    accepts: (cell) => _files[cell.$1].id == _dragAnchor?.file.id,
    onExtend: (cell) => _extendTo(
      DiffLineContext(file: _files[cell.$1], side: cell.$2, line: cell.$3),
    ),
  );
  final _annotationsByLine =
      <(String, DiffSide, int), List<DiffAnnotation<T>>>{};
  void _rebuild(VoidCallback callback) => setState(callback);
  DiffSelection? _localSelection;
  DiffSelection? get _selection => widget.controller == null
      ? _localSelection
      : widget.controller!.selection;
  DiffSelection? _reportedSelection;

  bool _isCollapsed(int index) =>
      widget.controller?.isCollapsed(_files[index].id) ??
      widget.collapsed.contains(index);
  (FileDiff, DiffSelection)? _crossKey;
  ({DiffLayout layout, int start, int end})? _crossBounds;
  (FileDiff, DiffSelection)? _copiedSelection;
  String? _copiedText;
  final _lineEndings = <FileDiff, PatchLineEndings>{};
  DiffLineContext? _dragAnchor;
  Object? _sourceKey, _highlightKey;
  List<FileDiff> _files = const [];
  final _fileIndices = <String, int>{};
  final _largeDiffs = Expando<bool>();
  final _horizontal = HorizontalCodeGroup();
  final _highlights = MountedResourceCache<DiffHighlightCache>(
    maxCodeUnits: 1024 * 1024,
    codeUnits: (cache) => cache.retainedCodeUnits,
  );
  bool _slicing = false;
  PatchPalette? _palette;
  int _fontGeneration = 0;
  HighlightWindowScheduler? _windows;
  PatchWindowHighlights? _windowHighlights;
  Object? _windowKey;
  bool _repaintScheduled = false;
  static final _emptyLayout = DiffLayout(const []);
  DiffLayout _geometryRows = _emptyLayout;
  int _leadingCount = 0;
  final _headerRows = <int, int?>{};
  IndexedViewportLayout? _indexedLayout;
  int? _pinnedFile;
  bool _stickyBounded = false;
  bool get _controlledSticky =>
      widget.controller != null && widget.stickyHeaders;

  int? _headerForFile(int file) => _headerRows.putIfAbsent(file, () {
    final rows = _geometryRows;
    final row = rows.rowForFile(file);
    return row != null && rows[row] is DiffFileHeaderRow
        ? row + _leadingCount
        : null;
  });

  int? _headerForRow(int row) {
    final source = row - _leadingCount;
    return source < 0 || source >= _geometryRows.length
        ? null
        : _headerForFile(_geometryRows[source].file);
  }

  double _headerInset(int row) => row > _leadingCount ? 16 : 0;

  void _updatePinned(
    int Function(double) rowAt,
    double Function(int) offsetFor,
    double Function(int) heightFor,
  ) {
    if (!_controlledSticky ||
        !_stickyBounded ||
        !_scroll.hasClients ||
        _geometryRows.isEmpty) {
      return;
    }
    final row = rowAt(_scroll.offset);
    final header = _headerForRow(row);
    final source = row - _leadingCount;
    final pinned =
        header != null &&
            _scroll.offset >= offsetFor(header) + heightFor(header)
        ? _geometryRows[source].file
        : null;
    if (_pinnedFile != pinned) setState(() => _pinnedFile = pinned);
  }

  void _indexedGeometry(IndexedViewportLayout layout) {
    _indexedLayout = layout;
    _updatePinned(layout.rowAt, layout.offsetFor, layout.heightFor);
  }

  void _completeReveal(int token) {
    if (token != _revealToken) return;
    _completedRevealToken = token;
  }

  PatchController<T>? _revealController;
  int? _controllerRevealRequest;
  int _revealToken = 0;
  int? _completedRevealToken;

  int? _pendingRevealRow() {
    final controller = widget.controller;
    final request = controller?.revealRequest ?? 0;
    // Serials belong to each controller; a replacement needs a fresh token
    // even when it requests the same row with the same controller serial.
    if (!identical(controller, _revealController) ||
        request != _controllerRevealRequest) {
      _revealController = controller;
      _controllerRevealRequest = request;
      _revealToken++;
    }
    // A completed command must not become navigation again when folding or
    // reordering changes its layout-dependent row index.
    return _completedRevealToken == _revealToken ? null : controller?.revealRow;
  }

  void _highlightChanged() {
    if (!mounted || _repaintScheduled) return;
    _repaintScheduled = true;
    // Rebuild in the next frame's build phase, rather than waiting until its
    // end and leaving ready syntax colors plain for another frame.
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _repaintScheduled = false;
      if (mounted) setState(() {});
    });
  }

  PatchWindowHighlights _windowsFor(Highlighter highlighter) {
    final key = (
      highlighter,
      highlighter.revision,
      widget.theme,
      widget.language,
      widget.inlineDiffMode,
      widget.executor,
    );
    _windows ??= HighlightWindowScheduler(
      highlighter: highlighter,
      theme: widget.theme,
      executor: widget.executor ?? highlightWindowInFrames,
      onChanged: _highlightChanged,
      onResult: (result) => _windowHighlights?.accept(result),
    );
    _windowHighlights ??= PatchWindowHighlights(_windows!);
    if (key != _windowKey) {
      _windowKey = key;
      _windowHighlights!.clear();
      _windows!.configure(
        highlighter: highlighter,
        theme: widget.theme,
        executor: widget.executor ?? highlightWindowInFrames,
      );
    }
    return _windowHighlights!;
  }

  void _syncSource() {
    final key = (
      widget.controller?.files ?? widget._files,
      widget._patch,
      widget._texts,
    );
    if (key == _sourceKey) return;
    _sourceKey = key;
    // Parent rebuilds often supply a fresh list of the same source objects.
    // Preserve mounted windows rather than cancelling/restarting their work.
    if (key.$1 != null && listEquals(key.$1, _files)) return;
    // Release derived source indexes and abandon queued work for the previous
    // snapshot immediately. A late executor still settles serially.
    _windowHighlights?.clear();
    _highlights.clear();
    _lineEndings.clear();
    _crossKey = null;
    _crossBounds = null;
    _copiedSelection = null;
    _copiedText = null;
    _files = switch (key) {
      (final files?, _, _) => files,
      (_, final patch?, _) => parsePatch(patch),
      (_, _, (final before, final after, final path, final context)?) => [
        diffTexts(before, after, path: path, contextLines: context),
      ],
      _ => const [],
    };
    _stickyFile = widget.leading == null ? 0 : null;
    _pinnedFile = null;
    _headerRows.clear();
    _geometryRows = _emptyLayout;
    _indexedLayout = null;
    _localSelection = null;
    _stopDrag();
    _drag.clear();
  }

  DiffHighlightCache _highlightsFor(Highlighter highlighter, FileDiff file) {
    final key = (
      widget.theme,
      highlighter,
      highlighter.revision,
      widget.language,
      widget.inlineDiffMode,
    );
    if (key != _highlightKey) {
      _highlightKey = key;
      _highlights.clear();
    }
    return _highlights.resourceFor(
      file,
      () => DiffHighlightCache(
        highlighter: highlighter,
        theme: widget.theme,
        language: widget.language,
        inlineDiffMode: widget.inlineDiffMode,
      ),
    )!;
  }

  void _finishLater() {
    if (_slicing) return;
    _slicing = true;
    SchedulerBinding.instance
      ..addPostFrameCallback(_slice)
      ..ensureVisualUpdate();
  }

  void _slice(Duration _) {
    if (!mounted) return;
    final clock = Stopwatch()..start();
    var done = true;
    for (final cache in _highlights.values) {
      final left = _sliceBudget - clock.elapsed;
      if (!cache.tokenize(budget: left.isNegative ? Duration.zero : left)) {
        done = false;
        break;
      }
    }
    setState(() {});
    if (done) {
      _slicing = false;
    } else {
      SchedulerBinding.instance.addPostFrameCallback(_slice);
    }
  }

  PatchPalette _paletteFor(BuildContext context) {
    final textStyle = widget.textStyle ?? defaultCodeTextStyle;
    final scaler = MediaQuery.textScalerOf(context);
    final effectiveIndicators = widget.showChangeIndicators
        ? widget.indicators
        : DiffIndicators.none;
    if (_palette case final p?
        when p.theme == widget.theme &&
            p.textStyle == textStyle &&
            p.scaler == scaler &&
            p.fontGeneration == _fontGeneration &&
            p.wrap == widget.wrap &&
            p.backgrounds == widget.showBackgrounds &&
            p.indicators == effectiveIndicators &&
            p.lineNumbers == widget.showLineNumbers) {
      return p;
    }
    return _palette = PatchPalette(
      widget.theme,
      textStyle,
      scaler,
      fontGeneration: _fontGeneration,
      wrap: widget.wrap,
      backgrounds: widget.showBackgrounds,
      indicators: effectiveIndicators,
      lineNumbers: widget.showLineNumbers,
    );
  }

  void _reportSelection() {
    final selection = _selection;
    if (_reportedSelection == selection) return;
    _reportedSelection = selection;
    if (selection != null) _nativeSelection.beginGutter();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _reportedSelection == selection) {
        widget.onSelectionChanged?.call(selection);
      }
    });
  }

  void _controllerChanged() {
    setState(_syncSource);
    _reportSelection();
  }

  @override
  void initState() {
    super.initState();
    _scroll = widget.scrollController ?? ScrollController();
    _nativeSelection.onBegin = () => _setSelection(null);
    _syncSource();
    widget.controller?.addListener(_controllerChanged);
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
    _reportSelection();
  }

  /// A font that loads later, such as one fetched at run time, changes the
  /// line height and gutter widths the palette measured with the fallback.
  void _fontsChanged() => setState(() => _fontGeneration++);

  @override
  void didUpdateWidget(PatchView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_controllerChanged);
      widget.controller?.addListener(_controllerChanged);
    }
    if (oldWidget.scrollController != widget.scrollController) {
      if (oldWidget.scrollController == null) _scroll.dispose();
      _scroll = widget.scrollController ?? ScrollController();
    }
    _syncSource();
    _reportSelection();
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_controllerChanged);
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _drag.dispose();
    _nativeSelection.dispose();
    _lineFocus.dispose();
    _windows?.dispose();
    if (widget.scrollController == null) _scroll.dispose();
    super.dispose();
  }

  Object _identity(DiffRow row) {
    final id = _files[row.file].id;
    return switch (row) {
      DiffFileHeaderRow() => (id, 'file', 0),
      DiffHunkHeaderRow(:final hunk) => (id, 'hunk', hunk.newStart),
      DiffGapRow(:final id) => (_files[id.file].id, 'gap', id.hunk),
      DiffNoticeRow() => (id, 'notice', 0),
      DiffLineRow(:final line) => (
        id,
        line.kind == DiffLineKind.removed ? 'old' : 'new',
        line.kind == DiffLineKind.removed ? line.oldNumber! : line.newNumber!,
      ),
      DiffPairRow(:final left, :final right) => (
        id,
        right == null ? 'old' : 'new',
        right?.newNumber ?? left!.oldNumber!,
      ),
    };
  }

  int? _indexOf(Object key, DiffLayout rows) {
    if (key is! (String, String, int)) return null;
    final file = _fileIndices[key.$1];
    if (file == null) return null;
    if (widget.controller?.isCollapsed(key.$1) == true) {
      return rows.rowForFile(file);
    }
    if (key.$2 == 'old' || key.$2 == 'new') {
      final old = key.$2 == 'old';
      final line = rows.rowForLine(file, key.$3, oldSide: old);
      if (line != null || widget.controller == null) return line;
      final hunk = _files[file].hunkIndexForLine(key.$3, oldSide: old);
      return hunk < 0
          ? null
          : rows.rowForSection(file, _files[file].hunks[hunk].newStart);
    }
    if (key.$2 == 'hunk') {
      return rows.rowForSection(file, key.$3) ?? rows.rowForLine(file, key.$3);
    }
    if (key.$2 == 'gap') {
      final hunks = _files[file].hunks;
      final hunk = key.$3;
      final prev = hunk > 0 && hunk <= hunks.length ? hunks[hunk - 1] : null;
      final expandedRow = rows.rowForLine(
        file,
        prev == null ? 1 : prev.newEnd + 1,
      );
      if (expandedRow != null) return expandedRow;
      if (prev != null) {
        // A deletion ends on the old side. A folded hunk only has a header.
        final prevEnd =
            (prev.newCount == 0 ? null : rows.rowForLine(file, prev.newEnd)) ??
            rows.rowForLine(file, prev.oldEnd, oldSide: true) ??
            rows.rowForSection(file, prev.newStart);
        if (prevEnd != null && prevEnd + 1 < rows.length) return prevEnd + 1;
      }
      final fileRow = rows.rowForFile(file);
      if (fileRow == null) return null;
      return _files[file].path.isNotEmpty && fileRow + 1 < rows.length
          ? fileRow + 1
          : fileRow;
    }
    return rows.rowForFile(file);
  }

  @override
  Widget build(BuildContext context) {
    final highlighter = widget.highlighter ?? HighlighterScope.of(context);
    final palette = _paletteFor(context);
    final labels = widget.labels;
    final rows =
        widget.controller?.layout ??
        layoutDiff(
          _files,
          mode: widget.mode,
          collapsed: widget.collapsed,
          expanded: widget.expanded,
        );

    final windows = _windowsFor(highlighter);
    final revealRow = _pendingRevealRow();

    // Callers can edit the same files list in place between builds.
    _fileIndices.clear();
    final revisions = <String, int>{};
    for (final (index, file) in _files.indexed) {
      final id = file.id;
      _fileIndices[id] ??= index;
      revisions[id] = file.revision;
    }
    _annotationsByLine.clear();
    for (final annotation
        in widget.controller?.annotations ?? widget.annotations) {
      if (revisions[annotation.fileId] != annotation.revision) continue;
      (_annotationsByLine[(
                annotation.fileId,
                annotation.side,
                annotation.line,
              )] ??=
              [])
          .add(annotation);
    }
    _nativeSelection.configure(
      source: (
        _files,
        widget.controller?.layout,
        widget.mode,
        Object.hashAllUnordered(widget.collapsed),
        Object.hashAllUnordered(widget.expanded),
      ),
      rowCount: rows.length,
      split: widget.mode == DiffMode.split,
      textAt: (index, side) => _textAt(rows[index], side)?.text,
      endingAt: (index, side) {
        final row = rows[index];
        final line = _textAt(row, side);
        return line == null ? '\n' : _lineEnding(_files[row.file], line, side);
      },
      identity: (index) => _identity(rows[index]),
    );
    final leadingCount = widget.leading == null ? 0 : 1;
    if (!identical(_geometryRows, rows) || _leadingCount != leadingCount) {
      _headerRows.clear();
    }
    _geometryRows = rows;
    _leadingCount = leadingCount;
    final layoutKey = (
      widget.controller?.layout ?? _files,
      widget.mode,
      Object.hashAllUnordered(widget.collapsed),
      Object.hashAllUnordered(widget.expanded),
      widget.wrap,
      widget.textStyle,
      _fontGeneration,
      widget.showLineNumbers,
      widget.showChangeIndicators,
      widget.indicators,
      widget.hunkSeparatorStyle,
      leadingCount,
      widget.gutterBuilder != null,
      widget.sectionDecoration,
    );
    Widget buildRow(BuildContext context, int index) {
      if (leadingCount == 1 && index == 0) {
        return SelectionContainer.disabled(child: widget.leading!);
      }
      index -= leadingCount;
      if (rows.isEmpty) {
        return PatchNoticeBar(text: labels.noFiles, palette: palette);
      }
      Widget row = windows.retain(
        () => _composedRow(context, index, rows, palette, highlighter, labels),
        also: [_highlights],
      );
      if (index > 0 && rows[index - 1].file != rows[index].file) {
        row = Padding(padding: const EdgeInsets.only(top: 16), child: row);
      }
      return row;
    }

    Object rowIdentity(int index) => index < leadingCount
        ? 'leading'
        : rows.isEmpty
        ? 'empty'
        : _identity(rows[index - leadingCount]);

    // Keys belong to the list children themselves, so a retained source row
    // can move when expansion or folding changes its viewport index.
    Widget shrinkRow(BuildContext context, int index) => KeyedSubtree(
      key: ValueKey(rowIdentity(index)),
      child: buildRow(context, index),
    );

    Widget viewport() => widget.shrinkWrap
        ? ListView.builder(
            controller: _scroll,
            padding: widget.padding,
            shrinkWrap: true,
            physics: widget.physics,
            itemCount: (rows.isEmpty ? 1 : rows.length) + leadingCount,
            itemBuilder: shrinkRow,
            findChildIndexCallback: (key) {
              if (key is! ValueKey<Object>) return null;
              final identity = key.value;
              final index = identity == 'leading'
                  ? (leadingCount == 1 ? 0 : null)
                  : identity == 'empty'
                  ? (rows.isEmpty ? leadingCount : null)
                  : switch (_indexOf(identity, rows)) {
                      final row? => row + leadingCount,
                      _ => null,
                    };
              // _indexOf also supplies nearby scroll anchors when a row
              // disappears. Element reuse requires an exact identity.
              return index != null &&
                      index >= 0 &&
                      index < (rows.isEmpty ? 1 : rows.length) + leadingCount &&
                      rowIdentity(index) == identity
                  ? index
                  : null;
            },
          )
        : ValueListenableBuilder<Set<Object>>(
            valueListenable: _nativeSelection.retainedRows,
            builder: (_, retained, _) => IndexedCodeViewport(
              controller: _scroll,
              count: (rows.isEmpty ? 1 : rows.length) + leadingCount,
              builder: buildRow,
              revealRow: revealRow == null ? null : revealRow + leadingCount,
              revealRequest: _revealToken,
              layoutKey: layoutKey,
              revealHeaderRow: _controlledSticky && revealRow != null
                  ? _headerForRow(revealRow + leadingCount)
                  : null,
              revealHeaderInset: _controlledSticky && revealRow != null
                  ? switch (_headerForRow(revealRow + leadingCount)) {
                      final header? => _headerInset(header),
                      _ => 0.0,
                    }
                  : 0.0,
              onRevealComplete: (token, {bool cancelled = false}) =>
                  _completeReveal(token),
              onLayout: _controlledSticky ? _indexedGeometry : null,
              identity: (index) => index < leadingCount
                  ? 'leading'
                  : rows.isEmpty
                  ? 'empty'
                  : _identity(rows[index - leadingCount]),
              indexOf: (key) => key == 'leading'
                  ? (leadingCount == 1 ? 0 : null)
                  : switch (_indexOf(key, rows)) {
                      final index? => index + leadingCount,
                      _ => null,
                    },
              retainedRows: retained,
              padding: widget.padding,
              physics: widget.physics,
              estimatedHeight: palette.lineHeight,
              onVisibleRange: widget.onVisibleRange,
              onFirstRow: (index) {
                final sourceIndex = index - leadingCount;
                final file = sourceIndex < 0 || rows.isEmpty
                    ? null
                    : rows[sourceIndex.clamp(0, rows.length - 1)].file;
                if (widget.stickyHeaders && file != _stickyFile && mounted) {
                  setState(() => _stickyFile = file);
                }
              },
            ),
          );

    Widget list = viewport();
    if (widget.stickyHeaders && _files.isNotEmpty) {
      Widget headerFor(int index) => _section(
        _buildRow(
          DiffFileHeaderRow(index, collapsed: _isCollapsed(index)),
          palette,
          highlighter,
          labels,
        ),
        first: true,
        last: _isCollapsed(index),
      );
      if (_controlledSticky) {
        final content = list;
        list = LayoutBuilder(
          builder: (context, constraints) {
            _stickyBounded = constraints.hasBoundedHeight;
            if (!_stickyBounded) return content;
            return Stack(
              children: [
                content,
                if (_pinnedFile case final index?)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: widget.padding.resolve(TextDirection.ltr).left,
                        right: widget.padding.resolve(TextDirection.ltr).right,
                      ),
                      child: ColoredBox(
                        color: widget.canvasColor ?? palette.background,
                        child: MeasuredCodeRow(
                          generation: 0,
                          onSize: (size) {
                            final row = _headerForFile(index);
                            if (row == null) return;
                            final height = size.height + _headerInset(row);
                            _indexedLayout?.measure(row, height);
                          },
                          child: headerFor(index),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      } else {
        final index = (_stickyFile ?? 0).clamp(0, _files.length - 1);
        final header = headerFor(index);
        list = widget.shrinkWrap
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [header, list],
              )
            : Stack(
                children: [
                  Positioned.fill(child: list),
                  if (_stickyFile != null)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: widget.padding.resolve(TextDirection.ltr).left,
                          right: widget.padding
                              .resolve(TextDirection.ltr)
                              .right,
                        ),
                        child: ColoredBox(
                          color: widget.canvasColor ?? palette.background,
                          child: header,
                        ),
                      ),
                    ),
                ],
              );
      }
    }
    if (widget.selectable) {
      list = SyntaxSelectableRegion(
        theme: widget.theme,
        chrome: widget.selectionChrome,
        child: SelectionContainer(delegate: _nativeSelection, child: list),
      );
      list = Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.keyC, control: true):
              CopySelectionTextIntent.copy,
          SingleActivator(LogicalKeyboardKey.keyC, meta: true):
              CopySelectionTextIntent.copy,
        },
        child: Actions(
          actions: {CopySelectionTextIntent: _PatchCopyAction(_copy)},
          child: Focus(focusNode: _lineFocus, child: list),
        ),
      );
    }
    return SyntaxChrome(
      theme: widget.theme,
      selectionChrome: widget.selectionChrome,
      child: HorizontalCodeScope(
        group: _horizontal,
        child: ColoredBox(
          color: widget.canvasColor ?? palette.background,
          child: Directionality(textDirection: TextDirection.ltr, child: list),
        ),
      ),
    );
  }

  Widget _buildRow(
    DiffRow row,
    PatchPalette palette,
    Highlighter highlighter,
    DiffLabels labels, {
    int? index,
  }) {
    switch (row) {
      case DiffFileHeaderRow(:final file, :final collapsed):
        void toggle() {
          final controller = widget.controller;
          if (controller != null) {
            controller.setCollapsed(_files[file].id, !collapsed);
          } else {
            widget.onToggleFile?.call(file);
          }
        }
        final header = widget.headerBuilder != null
            ? widget.headerBuilder!(context, _files[file], collapsed, toggle)
            : PatchFileHeaderBar(
                file: _files[file],
                collapsed: collapsed,
                palette: palette,
                labels: labels,
                onToggle:
                    widget.controller == null && widget.onToggleFile == null
                    ? null
                    : toggle,
              );
        final label = widget.fileLabelBuilder?.call(context, _files[file]);
        final content = SelectionContainer.disabled(
          child: label == null
              ? header
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [header, label],
                ),
        );
        return content;
      case DiffNoticeRow(:final notice):
        return PatchNoticeBar(text: labels.notice(notice), palette: palette);
      case DiffHunkHeaderRow(:final hunk):
        final header = widget.hunkBuilder != null
            ? widget.hunkBuilder!(context, _files[row.file], hunk)
            : PatchHunkHeaderBar(
                hunk: hunk,
                palette: palette,
                style: widget.hunkSeparatorStyle,
              );
        return SelectionContainer.disabled(child: header);
      case DiffGapRow(:final id, :final count):
        return SelectionContainer.disabled(
          child: PatchGapBar(
            text: labels.showUnchangedLines(count),
            style: widget.hunkSeparatorStyle,
            palette: palette,
            onExpand: widget.controller != null
                ? () => widget.controller!.expandGap(id)
                : widget.onExpandGap == null
                ? null
                : () => widget.onExpandGap!(id),
          ),
        );
      case DiffLineRow(:final file, :final line):
        return _sourceLine(
          index!,
          file,
          line,
          null,
          palette,
          highlighter,
          labels,
        );
      case DiffPairRow(:final file, :final left, :final right):
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: left == null
                    ? ColoredBox(color: palette.emptySide)
                    : _sourceLine(
                        index!,
                        file,
                        left,
                        DiffSide.old,
                        palette,
                        highlighter,
                        labels,
                      ),
              ),
              SizedBox(width: 1, child: ColoredBox(color: palette.divider)),
              Expanded(
                child: right == null
                    ? ColoredBox(color: palette.emptySide)
                    : _sourceLine(
                        index!,
                        file,
                        right,
                        DiffSide.newer,
                        palette,
                        highlighter,
                        labels,
                      ),
              ),
            ],
          ),
        );
    }
  }

  List<InlineSpan> _spans(
    int file,
    DiffLine line,
    Highlighter highlighter,
    PatchPalette palette,
  ) {
    final emphasis = switch (line.kind) {
      DiffLineKind.added => palette.insertedText,
      DiffLineKind.removed => palette.removedText,
      DiffLineKind.context => null,
    };
    final diff = _files[file];
    List<DiffSegment> segments;
    if (widget.executor != null ||
        (_largeDiffs[diff] ??=
            (diff.oldLines?.length ?? 0) + (diff.newLines?.length ?? 0) > 200 ||
            diff.hunks.fold<int>(0, (n, h) => n + h.lines.length) > 200)) {
      segments = _windowsFor(highlighter).segments(
        diff,
        line,
        highlighter,
        widget.theme,
        widget.language,
        widget.inlineDiffMode,
      );
    } else {
      final highlights = _highlightsFor(highlighter, diff);
      final highlighted = highlights.highlighted(diff, budget: _sliceBudget);
      if (!highlighted.isComplete) _finishLater();
      segments = highlighted.segmentsFor(line, highlights.words(diff));
    }
    return [
      for (final segment in segments)
        TextSpan(
          text: segment.text,
          style: segment.changed && emphasis != null
              ? palette.styles[segment.style].copyWith(
                  backgroundColor: emphasis,
                )
              : palette.styles[segment.style],
        ),
    ];
  }
}
