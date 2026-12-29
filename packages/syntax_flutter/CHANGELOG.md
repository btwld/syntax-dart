## Unreleased

- Needs the next `syntax_core` release for its shared line coordinates.
- Report a failing `executor` through `FlutterError.reportError` when a
  `HighlightWindowScheduler` has no `onError`, instead of leaving its windows
  plain without a trace.
- `PatchView` measures its line height and gutter widths again when a font
  finishes loading, as `HighlightedCode` does.
- Dragging a gutter selection near the edge of a `PatchView` nested in
  another scroll view scrolls from the edge the reader can reach, as in
  `HighlightedCode`.
- Expanding the collapsed lines after a hunk that only removes lines keeps
  the reader in place when the lines before the hunk are shown too. The view
  used to move back two rows.
- Show the missing-newline marker when expanding unchanged lines reveals
  the last line of a file without a final newline.

## 0.0.11

- Require `syntax_core` 0.0.4. Share file counts, change pairing and word
  boundaries across patch rows. Cancel offscreen highlighting requests
  when navigating to another window.
- Use a bounded viewport with `PatchView.controlled`. Source constructors
  retain their existing shrink-wrap support.

- Keep folded file anchors visible on the minimum Flutter SDK by preserving
  the viewport's leading cache across distant row rebases.
- Anchor collapsed files to their file header when the reader was at a hunk
  header, rather than retaining an offset into a later file.
- Preserve the reader's position when folding or reordering files after a
  completed reveal, and honor pending reveals when replacing the controller.
- Add `PatchController<T>` and `PatchView<T>.controlled` for stable-ID folding,
  revision-bound selection and annotations, and queued, repeatable line reveal.
  Annotation changes preserve layout and scrolling; replaced sources release
  cached state and reject obsolete coordinates.
- Measure patch gutter widths without retaining replaced file revisions.

- Index hunk source-line ranges once per file so native and gutter copies
  resolve recorded separators by binary search instead of rescanning layout
  blocks for every copied line. Synthesized context keeps lazy source lookup.

- Resolve copied line endings only between selected source rows. Reuse hunk
  terminators and lazily read expanded context instead of indexing every
  terminator for a small native selection in a large file.

- Preserve empty native selection endpoints and source line endings when
  copying expanded context. Keep section decoration image painters alive for
  asynchronous resolution, and bound cross-side selection highlighting to
  indexed coordinates instead of materializing the selected source per cell.

- Add typed `PatchView<T>` composition slots for scrolling introductions,
  file labels and footers, gutters, application-owned annotations and selection
  actions, plus canvas colors, joined section decorations and visible ranges.
- Support directed gutter drag and Shift-click selection across diff sides,
  and native character selection across virtualized rows with exact endpoint
  retention. Copied source excludes inserted content and stays on the starting
  side of a split text drag.
- Keep annotation-only updates anchored in the measured viewport; reject stale
  annotation revisions and pin file headers after scrolling introductions.
- Keep patch selection handles and magnifiers working on Flutter 3.38.1 by
  matching the code text's root style to its spans for consistent caret metrics.
- Preserve the theme cursor color in patch selection handles and focus rings.
- Restore mobile touch-handle magnification with a widgets-only loupe. Add
  `SyntaxSelectionChrome.magnifierConfiguration` for host magnifiers or explicit
  disabling.
- Keep plain selection menus compact in application overlays and fit their
  actions within narrow viewports, including larger text and localized labels.
- Render `PatchView`, `HighlightedCode` and `SyntaxChrome` without Material
  widgets, localizations, themes or icon fonts, including selection menus.
- Add optional `selectionChrome` to both views and `SyntaxChrome`, with
  `SyntaxSelectionChrome` for selection controls, menus, action widgets and
  missing-newline markers. Existing constructors keep their defaults.
- File and context-gap controls support keyboard activation, focus indication
  and button semantics. Default glyphs and selection handles are painted.
- Keep line selection visible over custom source-line background colors.
- Reveal enclosing vertical scroll views after a virtualized source-line jump.
- Reveal source lines inside shared two-dimensional viewports without changing
  horizontal scroll positions.

- Keep collapsed native clicks from copying separators, and preserve horizontal
  offsets when revealing through intervening horizontal viewports.

- Preserve native selection separators between source rows, reveal vertically
  inside enclosing scroll views, and allow gutter selection and autoscroll
  beside wrapped continuations and nested source views.

- Add `CodeViewController` and `HighlightedCode.controlled` for revisioned
  source, directed line selection and queued distant reveal requests.
- Add per-line backgrounds and gutter slots, aligned with wrapped source
  lines while retaining virtualization and exact source copying.
- Keep unselected cached paragraphs frozen through scrolling while a code
  selection is active; release their held output when the selection clears.

- Retain mounted code-window output so small-font viewports larger than the
  scheduler cache settle. Index patch change blocks once per hunk so default
  inline highlighting no longer scans offscreen changes for each visible row.
- Keep syntax output for mounted patch rows so large stationary layouts settle,
  preserve inline emphasis for equal line pairs in different files, and reuse
  parsed hunk indexes without scanning the hunk side for every row.

- Add `HighlightExecutor` injection to `HighlightedCode` and all `PatchView`
  constructors. Large sources highlight built windows first with serialized,
  bounded work; content/grammar changes cancel stale work and disposal ignores
  late results. Parsed hunks keep independent grammar state on both sides.
- Add `HighlightWindowScheduler` for application-owned window workers and
  visible-line word comparisons for large diffs.
- Preserve native selections during deferred recoloring, including drag scrolling.

## 0.0.10

- Requires `syntax_core` 0.0.3, whose themes start from the editor colors and
  whose diff labels are readable on hunk headers.
- Retained rows stay mounted across layout resets and distant jumps, and a
  fixed-extent list reuses a child only for the exact index it belongs to.

## 0.0.9

- `HorizontalCode` waits for scroll dimensions before synchronizing a retained
  row that changed while offscreen. It synchronizes normally when laid out.

## 0.0.8

- Preserve unchanged row elements across source and layout updates. Updating
  streamed content no longer remounts already displayed paragraphs; measured
  offsets still refresh when the layout changes.

## 0.0.7

- Keep only the explicitly requested viewport rows alive during native text
  selection. Flutter's automatic selection retention no longer keeps every
  intermediate selected row mounted.

## 0.0.6

- Upward scrolling after a far jump keeps existing row elements and state.
  Extending the virtual list remaps row offsets instead of remounting it.
- `IndexedCodeViewport.retainedRows` keeps explicitly named row identities
  alive during scrolling, for example a text selection's endpoints. Releasing
  those identities lets offscreen rows be disposed normally.
- Export `RowSelectionDelegate` for selection across virtualized code cells.

## 0.0.5

- `IndexedCodeViewport` keeps the first visible row, and the rows after it,
  in place when the layout changes: a new `layoutKey`, `count` or
  `estimatedHeight`, or a new width. Since 0.0.4, a row the list kept
  through such a change was not measured again, so its height fell back to
  the estimate and the rows below it landed off by the difference, as a
  file's header did when its rows were loaded below it.

## 0.0.4

- Requires `syntax_core` 0.0.2, which `PatchView` now relies on to color
  parsed patches between frames.
- `IndexedCodeViewport` keeps the rows it has built while it scrolls. Its
  list of rows used to be keyed by its first row, which changes on nearly
  every scrolled frame, so every visible row was built again, element, state
  and text layout included. The list now starts at a row that moves only on a
  jump past everything built, a layout change, or scrolling above it (then a
  screen higher at once), and the extent of the rows after it comes from
  their measured and estimated heights. When a row built before comes back
  above the anchor with a new height, the list starts again so the rows
  above it stay where their heights put them.
- Rows are no longer rebuilt just because the viewport scrolled, and a row's
  `State` now survives scrolling. A `builder` whose rows depend on state
  outside the widget tree must rebuild the viewport's parent (or change its
  `layoutKey`) when that state changes.

## 0.0.3

Depends on `syntax_core` instead of `syntax_darts`.

## 0.0.2

Depends on `syntax_darts` instead of `syntax_core`.

## 0.0.1

See https://github.com/btwld/syntax-dart/releases/tag/syntax_flutter-v0.0.1
