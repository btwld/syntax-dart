## Unreleased

- `parsePatchDocuments` no longer throws `RangeError` on a malformed hunk
  header. Diagnostics now come from the same pass as `parsePatch`, so files
  and their diagnostics cannot disagree.
- An unchanged last line shown by expanding context reports
  `noNewlineAtEnd` when the new text ends without a line break.
- Add `FileDiff.hunkIndexForLine`, `FileDiff.gapBounds`,
  `FileDiff.lineNumberDigits`, `DiffHunk.oldEnd` and `DiffHunk.newEnd`, so
  renderers share one copy of the line coordinates a layout uses.
- Add `DiffIndicators.marker` and `HunkSeparatorStyle.header` for the gutter
  marker and hunk separator text every renderer shows.
- Add `SourceLineEndings`, which resolves the line terminators of a full
  source lazily, for copying unchanged lines.
- `renderDiffHtml` takes `labels` and words notices and hidden lines with
  them instead of printing enum names. Add `DiffLabels.unchangedLines`.
- `layoutDiff` returns `DiffLayout`, so its row lookups need no cast.
- `themeTokens` copies each merged run once, so a long line of same-style
  tokens is themed in linear time. `DiffLayout.rowForFile` is constant time
  and `rowForLine` only looks at its own file's rows.

## 0.0.4

- Count additions and deletions once per file snapshot. Replace a changed
  snapshot with `copyWith` so counters and labels see the new lines.
- Share change pairing and word boundaries across diff layout and rendering.
- Reuse line offsets and checkpoints across highlighting windows and yield
  during long scans.

- Add `DiffSide`, directed, revision-bearing `DiffSelection` ranges and
  `DiffAnnotation<T>` payloads with value equality. Selections retain cross-side
  endpoints for copying; annotations reject mismatched source files/revisions
  and invalid coordinates.
- Keep commit mentions and patch-like message lines in mailbox introductions
  without splitting documents or reporting patch errors for message text.
- Diagnose excess hunk content in `parsePatchDocuments`, including its
  transport line, and recognize decorated `git log` commit headers so
  adjacent commits keep separate documents and file identities.
- Add `PatchDocument`, `PatchDiagnostic` and `parsePatchDocuments` to retain
  introductions and original patch transport, split concatenated commits,
  qualify file IDs by commit, and report recoverable parsing problems.
  Strict mode throws `FormatException` on the first diagnostic.
- Count each diff source once toward `DiffHighlightCache.maxCodeUnits`, using
  exact full-text lengths when available instead of also charging split lines.
- Add cancellable `highlightWindow` requests with exact source and grammar
  identity, bounded raw-token/checkpoint reuse, and cooperative continuation.
  Styled output covers only the requested half-open line window.
- Add opt-in file/count source-size limits to `DiffHighlightCache`, evicting
  syntax and word changes together. `prepare` can spare explicitly listed files.

## 0.0.3

- `SyntaxTheme.background` and `foreground` start from the editor colors. A
  theme whose first token setting names only a foreground, such as Monokai and
  Solarized Light, used to get a white background, so a dark theme drew its
  diff chrome on white.
- `DiffColors.muted` is stronger, so `@@` lines and other diff labels reach
  4.5:1 on `hunkHeader` in the GitHub themes. They read 4.03:1 in GitHub Light.
  Catppuccin Latte, One Dark Pro, Solarized Light, Tokyo Night and Vitesse
  Light stay below 4.5:1 but improve.

## 0.0.2

- `HighlightedDiff.of` and `HighlightedDiff.tokenize` honor `budget` for
  parsed patches too, not only for diffs with full texts. A large patch is
  tokenized a slice at a time, the new side first, with the state carried
  across slices within a hunk and reset at each hunk as before; lines not
  tokenized yet are plain. `PatchView` in `syntax_flutter` therefore colors
  long parsed patches between frames instead of in one blocking call.

## 0.0.1

See https://github.com/btwld/syntax-dart/releases/tag/syntax_core-v0.0.1
