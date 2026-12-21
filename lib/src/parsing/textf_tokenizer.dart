// ignore_for_file: no-magic-number

import 'dart:typed_data';

import '../core/constants.dart';
import '../models/textf_token.dart';

/// Tokenizes text into formatting markers, placeholders, and content segments.
///
/// The TextfTokenizer breaks down input text into a sequence of [TextfToken] objects that
/// represent either formatting markers (like bold, italic), placeholders (like {icon}),
/// or regular text content.
///
/// This class is optimized for performance with a character-by-character approach
/// and special handling for escape sequences.
class TextfTokenizer {
  /// Tokenizes the input text into a list of [TextfToken] objects.
  ///
  /// This method processes the text character by character, identifying:
  /// - Formatting markers: **, __, *, _, ~~, `, ++, ==, ^, ~
  /// - Placeholders: {key} (alphanumeric and underscores)
  /// - Links: [text](url)
  /// - Regular text
  ///
  /// Escaped characters (preceded by \) are treated as literal text.
  ///
  /// With [asLinkText] set, [text] is tokenized as the text of a link, which is
  /// inline content only (CommonMark §6.3): ATX headings, thematic breaks and
  /// links are not recognized, so their characters stay plain text.
  List<TextfToken> tokenize(
    String text, {
    bool allowNewlineCrossing = true,
    bool asLinkText = false,
  }) {
    final tokens = <TextfToken>[];
    int pos = 0;
    int textStart = 0;
    final int length = text.length;

    // Index in [tokens] of a HeadingToken whose line terminator has not been
    // passed yet. Its contentEnd/lineEndPosition are back-patched the moment we
    // reach that terminator (or EOF), so recognition stays O(N) single-pass —
    // no second scan, no per-heading look-ahead at render time.
    int? pendingHeadingIndex;

    // Backtick runs and their closers, built on the first backtick: one pass
    // over the text, so every closer lookup afterwards is O(1).
    _CodeSpanIndex? codeSpans;
    _CodeSpanIndex indexedCodeSpans() => codeSpans ??= _indexCodeSpans(
      text,
      allowNewlineCrossing: allowNewlineCrossing,
      asLinkText: asLinkText,
    );

    // Valid CommonMark §6.3 link targets `(...)` after `](`, built on the first
    // `](` checked by `_indexLinkBrackets`: O(N) total work, O(1) lookup per `](`.
    _LinkTargetIndex? linkTargets;
    _LinkTargetIndex indexedLinkTargets() =>
        linkTargets ??= _indexLinkTargets(text, allowNewlineCrossing: allowNewlineCrossing);

    // Matched CommonMark §6.3 inline links `[text](target)`, built lazily on
    // the first `[` in one linear pass starting at that bracket: O(N) total
    // work, O(1) lookup per `[` (ADR 0013).
    _LinkBracketIndex? linkBrackets;

    // Helper to add accumulated text as a token
    void addTextToken(int start, int end) {
      if (end > start) {
        tokens.add(
          TextToken(
            // Since `start` and `end` are guaranteed by the tokenizer's logic to
            //    never fall within the middle of a multi-byte character sequence (they always
            //    point to the boundaries between characters or markers), using `substring` is
            //    safe in this context and will not slice characters apart.
            // ignore: avoid-substring
            text.substring(start, end),
            position: start,
            length: end - start,
          ),
        );
      }
    }

    // Back-patches the pending heading at the line terminator (or EOF).
    //
    // The full heading line is only known now, so this is where the trailing
    // region — trailing spaces/tabs plus an optional closing `#` run
    // (`spec.txt:1174`, `1215`) — is resolved. The content is flushed up to the
    // trimmed [HeadingToken.contentEnd], and the trailing region is folded into
    // a single [HeadingSuffixToken] so every source character keeps exactly one
    // slot (the 1:1 invariant). This stays O(N) single-pass: the trailing scan
    // walks each line-end character at most a constant number of times.
    void finalizePendingHeading(int lineEnd) {
      final int? idx = pendingHeadingIndex;
      if (idx == null) return;
      pendingHeadingIndex = null;
      final TextfToken token = tokens[idx];
      if (token is! HeadingToken) return;

      final int contentEnd = _headingContentEnd(text, token.contentStart, lineEnd);
      token
        ..contentEnd = contentEnd
        ..lineEndPosition = lineEnd;

      if (lineEnd > contentEnd) {
        // Flush the trimmed content, then own the trailing region with one
        // suffix marker token. `textStart` advances to the terminator so the
        // line ending itself resumes as ordinary accumulating text.
        addTextToken(textStart, contentEnd);
        tokens.add(
          HeadingSuffixToken(
            position: contentEnd,
            length: lineEnd - contentEnd,
            headingStart: token.position,
            lineEndPosition: lineEnd,
          ),
        );
        textStart = lineEnd;
      }
    }

    while (pos < length) {
      final int startPosInLoop = pos;

      // Using codeUnitAt directly avoids allocating a CodeUnits wrapper list.
      final int currentChar = text.codeUnitAt(pos);

      // Handle escape character (CommonMark §2.4): a backslash before any
      // ASCII punctuation character disappears and the character is literal.
      // Before any other character, including a line break, the backslash stays.
      if (currentChar == kEscape && pos + 1 < length) {
        final int nextChar = text.codeUnitAt(pos + 1);
        if (isAsciiPunctuation(nextChar)) {
          addTextToken(textStart, pos);
          tokens
            // 1. Emit the backslash as a distinct marker token
            ..add(EscapeMarkerToken(position: pos, length: 1))
            // 2. Emit the escaped character as normal text
            ..add(
              TextToken(
                String.fromCharCode(nextChar),
                position: pos + 1, // Position of the character itself
                length: 1, // Length of the character itself
              ),
            );

          pos += 2; // Skip escape character and the escaped character
          textStart = pos;
          continue;
        }
      }

      // Whole-line thematic break (`---`, `***`, `___`) — the sole whole-line
      // construct. Full CommonMark conformance: a line of ≥3 of a *single*
      // marker character, optionally indented up to 3 spaces, with any amount
      // of inner/trailing whitespace between the markers (`* * *`, `- - -`).
      // The whole-line check *wins* over emphasis at line start, but bails at
      // the first disqualifying character, so `***bold***` and `***Hello` fall
      // through fail-fast to the emphasis/text branches below (total work stays
      // O(N)). Escapes are handled natively: a `\` before the run is emitted as
      // an EscapeMarkerToken above, breaking the line-start run so `\---` is
      // literal text.
      if (!asLinkText &&
          (currentChar == kDash || currentChar == kAsterisk || currentChar == kUnderscore)) {
        final match = _tryThematicBreak(text, pos, length);
        if (match != null) {
          // Flush pending text up to the line start; the token then owns the
          // whole line (indentation through trailing whitespace). The terminator
          // is left to resume as ordinary text.
          addTextToken(textStart, match.start);
          tokens.add(
            ThematicBreakToken(position: match.start, length: match.end - match.start),
          );
          pos = match.end;
          textStart = pos;
          continue;
        }
      }

      // Identify delimiter runs whole; pairing cuts them into markers.
      if (currentChar == kAsterisk ||
          currentChar == kUnderscore ||
          currentChar == kTilde ||
          currentChar == kCaret) {
        int runEnd = pos + 1;
        while (runEnd < length && text.codeUnitAt(runEnd) == currentChar) {
          runEnd++;
        }
        addTextToken(textStart, pos);
        tokens.add(_delimiterRunToken(text, currentChar, pos, runEnd - pos, length));
        pos = runEnd;
        textStart = pos;
      } else if (currentChar == kBacktick) {
        // Code span (CommonMark §6.1): one atomic unit from the opening run to
        // the closing run of the same length. Its content is a single literal
        // TextToken, so no escape, marker, link or placeholder forms inside.
        final _CodeSpanIndex index = indexedCodeSpans();
        final int runEnd = index.runEnd(pos);
        final int? closer = index.closerFor(pos);
        if (closer == null) {
          // No closer: the whole run is literal text. Skipping it whole keeps
          // a shorter suffix of it from opening a span of its own.
          pos = runEnd;
        } else {
          addTextToken(textStart, pos);
          final int runLength = runEnd - pos;
          // ignore: avoid-substring
          final String marker = text.substring(pos, runEnd);
          tokens
            ..add(
              FormatMarkerToken(
                FormatMarkerType.code,
                marker,
                position: pos,
                length: runLength,
                canClose: false,
              ),
            )
            ..add(
              TextToken(
                // ignore: avoid-substring
                text.substring(runEnd, closer),
                position: runEnd,
                length: closer - runEnd,
              ),
            )
            ..add(
              FormatMarkerToken(
                FormatMarkerType.code,
                marker,
                position: closer,
                length: runLength,
                canOpen: false,
              ),
            );
          pos = closer + runLength;
          textStart = pos;
        }
      } else if (currentChar == kPlus || currentChar == kEquals) {
        int runEnd = pos + 1;
        while (runEnd < length && text.codeUnitAt(runEnd) == currentChar) {
          runEnd++;
        }
        final int runLength = runEnd - pos;
        if (runLength >= 2) {
          addTextToken(textStart, pos);
          tokens.add(_delimiterRunToken(text, currentChar, pos, runLength, length));
          pos = runEnd;
          textStart = pos;
        } else {
          // Single `+` or `=` stays inside plain TextToken.
          pos++;
        }
      } else if (currentChar == kOpenBracket && !asLinkText) {
        // Check for link start [text](url).
        addTextToken(textStart, pos);
        final _LinkBracketIndex brackets = linkBrackets ??= _indexLinkBrackets(
          text,
          startPos: pos,
          allowNewlineCrossing: allowNewlineCrossing,
          startsOnBlockLine: allowNewlineCrossing && pendingHeadingIndex != null,
          indexedCodeSpans: indexedCodeSpans,
          indexedLinkTargets: indexedLinkTargets,
        );
        final int? nextPos = _tryParseLink(text, pos, tokens, brackets);
        if (nextPos != null) {
          pos = nextPos;
          textStart = pos;
        } else {
          tokens.add(TextToken('[', position: pos, length: 1));
          pos++;
          textStart = pos;
        }
      } else if (currentChar == kOpenBrace) {
        // Check for placeholder {key}
        addTextToken(textStart, pos);
        final int? nextPos = _tryParsePlaceholder(text, length, pos, tokens);
        if (nextPos != null) {
          pos = nextPos;
          textStart = pos;
        } else {
          // Not a valid placeholder (e.g. {a b} or {}), treat as plain text '{'
          tokens.add(TextToken('{', position: pos, length: 1));
          pos++;
          textStart = pos;
        }
      } else if (currentChar == kHash && !asLinkText) {
        // ATX heading: up to 3 leading spaces (CommonMark's up-to-three-space
        // indentation rule) are allowed before the `#` run; 4+ disqualifies.
        // Separator is a space or a tab. Line start (before the indentation) is
        // SOF or immediately after `\n` or `\r` (covers `\n`, lone `\r`, and
        // `\r\n`, since the `\r` branch below back-patches and advances past
        // itself).
        int indent = 0;
        int checkPos = pos - 1;
        while (checkPos >= 0 &&
            indent <= kMaxHeadingIndent &&
            text.codeUnitAt(checkPos) == kSpace) {
          indent++;
          checkPos--;
        }
        final bool atLineStart =
            indent <= kMaxHeadingIndent &&
            (checkPos < 0 ||
                text.codeUnitAt(checkPos) == kNewline ||
                text.codeUnitAt(checkPos) == kCarriageReturn);
        final opening = atLineStart ? _atxOpening(text, pos, length) : null;
        if (opening != null) {
          final (:count, :hasSeparator) = opening;
          final int afterRun = pos + count;
          final int headingStart = pos - indent;
          addTextToken(textStart, headingStart);
          // Skip the single separator character only when one is actually
          // present; at line end there is nothing to skip. Any further
          // leading spaces/tabs fold into the consumed opening region
          // (leading content trim, `spec.txt:1174`); the scan naturally stops
          // at the first non-blank, at a line terminator, or at EOF.
          int contentStart = hasSeparator ? afterRun + 1 : afterRun;
          while (contentStart < length &&
              (text.codeUnitAt(contentStart) == kSpace || text.codeUnitAt(contentStart) == kTab)) {
            contentStart++;
          }
          tokens.add(
            HeadingToken(
              level: count,
              position: headingStart,
              contentStart: contentStart,
              // contentEnd / lineEndPosition are back-patched at the line
              // terminator (or EOF); seed with the EOF value.
              contentEnd: length,
              lineEndPosition: length,
            ),
          );
          pendingHeadingIndex = tokens.length - 1;
          pos = contentStart;
          textStart = pos;
        } else {
          // Not a heading: let the `#` run accumulate into the pending text
          // via the shared end-of-iteration path (no ad-hoc swallow).
          pos++;
        }
      } else if (currentChar == kNewline) {
        // A line terminator finalizes any open heading's line-end (the O(N)
        // back-patch). The newline itself stays part of the accumulating text.
        finalizePendingHeading(pos);
        pos++;
      } else if (currentChar == kCarriageReturn) {
        // A lone `\r` or the `\r` of a `\r\n` pair both terminate the line at
        // this index — the terminator always *starts* here, so back-patching
        // immediately (without looking ahead for a following `\n`) is correct
        // in both cases and keeps this single-pass. If a `\n` follows, its own
        // branch above will run next and finalize again, but that is a no-op
        // since `pendingHeadingIndex` is already cleared.
        finalizePendingHeading(pos);
        pos++;
      } else {
        pos++;
      }

      if (pos == startPosInLoop && pos < length) {
        pos++;
      }
    }

    // EOF: a heading that ran to the end of input ends at text.length.
    finalizePendingHeading(length);

    addTextToken(textStart, pos);
    return tokens;
  }

  /// Attempts to recognize a CommonMark whole-line thematic break whose first
  /// marker character is at [pos].
  ///
  /// [pos] is the first `-`, `*`, or `_` on the line; any leading indentation
  /// has already been accumulated into the pending text before it. Succeeds
  /// when, per `spec.txt:1128`:
  ///
  ///  * the marker run begins at a line start (start of input, or immediately
  ///    after a `\n`/`\r`) with **0–3 spaces** of indentation — 4+ spaces, or
  ///    any non-space before the run, disqualify;
  ///  * the rest of the line up to the terminator (`\n`, `\r`) or EOF contains
  ///    **only** that one marker character and spaces/tabs — a different marker
  ///    (`- * -`) or any other content (`--- foo`) disqualifies;
  ///  * at least [kMinThematicBreakRun] marker characters are present.
  ///
  /// On success returns `(start, end)`, the half-open span of the whole consumed
  /// line: `start` is the line start (the first indentation space, or [pos] when
  /// unindented) and `end` is the line terminator index (or [length] at EOF).
  /// The [ThematicBreakToken] is a **whole-line marker** — it owns the leading
  /// indentation, the markers, and any inner/trailing whitespace, so the 1:1
  /// slot-sum invariant holds and the read-only rule never has stray indentation
  /// text beside it. Returns `null` on any miss so the caller falls back to
  /// emphasis/text tokenization. The forward scan bails at the first
  /// disqualifying character, and the backward indent scan bails at the first
  /// non-space, so both are bounded by the leading marker run and total work
  /// stays O(N).
  ({int start, int end})? _tryThematicBreak(String text, int pos, int length) {
    // Line start with 0–3 spaces of indentation: walk back over spaces to the
    // line start. 4+ spaces, or a non-space before the run, disqualify.
    // Indentation is spaces only — a leading tab counts as ≥4 columns of indent
    // (`spec.txt:1128`) and so disqualifies, unlike the space-or-tab blanks
    // permitted *between* markers in the forward scan below.
    int indent = 0;
    int back = pos - 1;
    while (back >= 0 && text.codeUnitAt(back) == kSpace) {
      indent++;
      back--;
    }
    if (indent > kMaxThematicBreakIndent) return null;
    if (back >= 0) {
      final int prev = text.codeUnitAt(back);
      if (prev != kNewline && prev != kCarriageReturn) return null;
    }

    // Forward scan: only the marker char and spaces/tabs up to the line
    // terminator, with at least kMinThematicBreakRun markers. The scan stops at
    // the terminator (or EOF), so trailing whitespace is consumed into the line.
    final int marker = text.codeUnitAt(pos);
    int markerCount = 0;
    int scan = pos;
    while (scan < length) {
      final int c = text.codeUnitAt(scan);
      if (c == kNewline || c == kCarriageReturn) break;
      if (c == marker) {
        markerCount++;
        scan++;
      } else if (_isSpaceOrTab(c)) {
        scan++;
      } else {
        // A different marker character or any other content disqualifies.
        return null;
      }
    }

    if (markerCount < kMinThematicBreakRun) return null;

    // Consume the whole line: leading indentation through the terminator.
    return (start: pos - indent, end: scan);
  }

  /// Recognizes an ATX heading's opening `#` run starting at [pos], without
  /// checking the line start or indentation before it.
  ///
  /// The run must be 1–[kMaxHeadingLevel] `#` long and be followed by a space,
  /// a tab, a line terminator or EOF. Returns the run length and whether a
  /// space/tab separator follows, or `null` when the run opens no heading.
  /// The scan is capped at [kMaxHeadingLevel] + 1 characters, so a long `#`
  /// run (a user holding the key) costs constant work.
  ({int count, bool hasSeparator})? _atxOpening(String text, int pos, int length) {
    int count = 1;
    while (count <= kMaxHeadingLevel &&
        pos + count < length &&
        text.codeUnitAt(pos + count) == kHash) {
      count++;
    }
    if (count > kMaxHeadingLevel) return null;

    final int afterRun = pos + count;
    if (afterRun >= length) return (count: count, hasSeparator: false);
    final int next = text.codeUnitAt(afterRun);
    if (_isSpaceOrTab(next)) return (count: count, hasSeparator: true);
    // End of line right after the opening run makes the heading empty rather
    // than disqualifying it.
    if (next == kNewline || next == kCarriageReturn) return (count: count, hasSeparator: false);

    return null;
  }

  /// Whether the line after the line terminator at [pos] is a block boundary
  /// (blank line, ATX heading, or thematic break), or `null` when [pos] is the
  /// `\r` of a `\r\n` pair.
  ///
  /// A `\r\n` pair is one terminator, so callers handle it once, at its `\n`.
  /// Shared by [_indexLinkBrackets], [_indexCodeSpans], and [_indexLinkTargets].
  bool? _blockBoundaryAfter(String text, int pos, int length) {
    if (text.codeUnitAt(pos) == kCarriageReturn &&
        pos + 1 < length &&
        text.codeUnitAt(pos + 1) == kNewline) {
      return null;
    }

    return _startsBlockBoundary(text, pos + 1, length);
  }

  /// Whether the line starting at [lineStart] is a block boundary: a blank line
  /// (empty or spaces/tabs only), an ATX heading, or a thematic break.
  ///
  /// Used by [_blockBoundaryAfter], [_indexCodeSpans], and
  /// [_indexLinkTargets]. Called at most once per line, so each character is
  /// scanned at most once here (preserving O(N) total work).
  bool _startsBlockBoundary(String text, int lineStart, int length) {
    int pos = lineStart;
    while (pos < length && text.codeUnitAt(pos) == kSpace) {
      pos++;
    }
    final int leadingSpaces = pos - lineStart;

    int blankScan = pos;
    while (blankScan < length && _isSpaceOrTab(text.codeUnitAt(blankScan))) {
      blankScan++;
    }
    if (blankScan >= length || _isLineTerminator(text.codeUnitAt(blankScan))) {
      return true;
    }

    if (leadingSpaces > kMaxHeadingIndent) return false;

    final int c = text.codeUnitAt(pos);
    if (c == kHash) return _atxOpening(text, pos, length) != null;
    if (c == kDash || c == kAsterisk || c == kUnderscore) {
      return _tryThematicBreak(text, pos, length) != null;
    }

    return false;
  }

  /// Indexes every backtick run in [text] and the run that closes it, in one
  /// pass, so that finding a code span's closer is O(1) (CommonMark §6.1).
  ///
  /// A naive forward search for each run's closer is quadratic on input like
  /// many runs of different lengths with no closers. Here, a backward pass over
  /// the runs records, for each run, the next run of the same length and the
  /// next run one shorter (a run whose first backtick is escaped opens one
  /// shorter).
  ///
  /// A code span never crosses a block boundary: with [allowNewlineCrossing]
  /// unset (the editor) every line terminator is one, and otherwise (`Textf`)
  /// the start and end of every ATX-heading or thematic-break line are, as
  /// CommonMark parses blocks before inlines. Link text has no such lines (a
  /// link containing one never forms), so [asLinkText] checks none. Each
  /// such boundary starts a new region, and a run closes only a run in its
  /// own region.
  ///
  /// Link text is tokenized separately (the nested parse with [asLinkText]
  /// set), so a link text containing a backtick builds its own index. Link
  /// texts are disjoint substrings and their tokenizations are cached, so the
  /// total work stays linear.
  _CodeSpanIndex _indexCodeSpans(
    String text, {
    required bool allowNewlineCrossing,
    required bool asLinkText,
  }) {
    final int length = text.length;
    final bool checkBlockLines = allowNewlineCrossing && !asLinkText;
    final starts = <int>[];
    final ends = <int>[];
    final regions = <int>[];

    int region = 0;
    bool onBlockLine = checkBlockLines && _startsBlockBoundary(text, 0, length);
    int pos = 0;
    while (pos < length) {
      final int c = text.codeUnitAt(pos);
      if (c == kBacktick) {
        final int start = pos;
        while (pos < length && text.codeUnitAt(pos) == kBacktick) {
          pos++;
        }
        starts.add(start);
        ends.add(pos);
        regions.add(region);
        continue;
      }
      if (_isLineTerminator(c)) {
        if (!allowNewlineCrossing) {
          region++;
        } else if (checkBlockLines) {
          final bool? nextOnBlockLine = _blockBoundaryAfter(text, pos, length);
          if (nextOnBlockLine != null) {
            if (onBlockLine) region++;
            onBlockLine = nextOnBlockLine;
            if (onBlockLine) region++;
          }
        }
      }
      pos++;
    }

    final int runCount = starts.length;
    final closerFromFirst = List<int>.filled(runCount, -1);
    final closerFromSecond = List<int>.filled(runCount, -1);
    final nextRunOfLength = <int, int>{};
    for (int k = runCount - 1; k >= 0; k--) {
      final int runLength = ends[k] - starts[k];
      final int? same = nextRunOfLength[runLength];
      if (same != null && regions[same] == regions[k]) closerFromFirst[k] = same;
      final int? shorter = nextRunOfLength[runLength - 1];
      if (shorter != null && regions[shorter] == regions[k]) closerFromSecond[k] = shorter;
      nextRunOfLength[runLength] = k;
    }

    return _CodeSpanIndex(
      runAtStart: {for (int k = 0; k < runCount; k++) starts[k]: k},
      starts: starts,
      ends: ends,
      closerFromFirst: closerFromFirst,
      closerFromSecond: closerFromSecond,
    );
  }

  /// Indexes every `](` in [text] whose `(...)` holds a valid CommonMark §6.3
  /// link destination and optional title, so that checking an inner or outer
  /// link target is O(1) (ADR 0012).
  ///
  /// Pass 1 matches unescaped parentheses within each non-whitespace,
  /// non-control run so bare-destination scans jump over balanced parenthesized
  /// sub-expressions in O(1) and fail fast on unbalanced `(`. Pass 2 validates
  /// each `](` using CommonMark §6.3 rules, respecting [allowNewlineCrossing]
  /// and block boundaries (blank lines, ATX headings, thematic breaks).
  _LinkTargetIndex _indexLinkTargets(String text, {required bool allowNewlineCrossing}) {
    final int length = text.length;
    final matchingParenInRun = Int32List(length)..fillRange(0, length, -1);
    final open = <int>[];
    int pos = 0;
    while (pos < length) {
      final int c = text.codeUnitAt(pos);
      if (c == kEscape && pos + 1 < length && isAsciiPunctuation(text.codeUnitAt(pos + 1))) {
        pos += 2;
        continue;
      }
      if (c <= kSpace || c == kAsciiDel) {
        open.clear();
      } else if (c == kOpenParen) {
        open.add(pos);
      } else if (c == kCloseParen) {
        if (open.isNotEmpty) {
          matchingParenInRun[open.removeLast()] = pos;
        }
      }
      pos++;
    }

    final targetEnds = <int, int>{};
    bool onBlockLine = allowNewlineCrossing && _startsBlockBoundary(text, 0, length);
    for (int i = 0; i < length; i++) {
      final int c = text.codeUnitAt(i);
      if (c == kOpenParen && i > 0 && text.codeUnitAt(i - 1) == kCloseBracket) {
        final int end = _scanLinkTarget(
          text,
          i,
          length,
          matchingParenInRun,
          allowNewlineCrossing: allowNewlineCrossing && !onBlockLine,
        );
        if (end != -1) {
          targetEnds[i] = end;
        }
      } else if (allowNewlineCrossing && _isLineTerminator(c)) {
        final bool? nextOnBlockLine = _blockBoundaryAfter(text, i, length);
        if (nextOnBlockLine != null) {
          onBlockLine = nextOnBlockLine;
        }
      }
    }

    return _LinkTargetIndex(targetEnds);
  }

  /// Skips spaces, tabs, and up to one line ending (CommonMark §6.3 link
  /// whitespace), returning the next index or `-1` on a disallowed line ending
  /// or block boundary.
  int _skipLinkWhitespace(
    String text,
    int startPos,
    int length, {
    required bool allowNewlineCrossing,
  }) {
    int pos = startPos;
    bool seenLineEnding = false;
    while (pos < length) {
      final int c = text.codeUnitAt(pos);
      if (c == kSpace || c == kTab) {
        pos++;
      } else if (_isLineTerminator(c)) {
        if (!allowNewlineCrossing || seenLineEnding) return -1;
        seenLineEnding = true;
        if (c == kCarriageReturn && pos + 1 < length && text.codeUnitAt(pos + 1) == kNewline) {
          pos++;
        }
        if (_startsBlockBoundary(text, pos + 1, length)) return -1;
        pos++;
      } else {
        break;
      }
    }
    return pos;
  }

  /// Validates the CommonMark §6.3 inline-link target starting at the `(` at
  /// [openParenPos] and returns the index of its closing `)`, or `-1` if
  /// invalid.
  int _scanLinkTarget(
    String text,
    int openParenPos,
    int length,
    Int32List matchingParenInRun, {
    required bool allowNewlineCrossing,
  }) {
    // 1. Optional whitespace after `(`.
    int pos = _skipLinkWhitespace(
      text,
      openParenPos + 1,
      length,
      allowNewlineCrossing: allowNewlineCrossing,
    );
    if (pos == -1 || pos >= length) return -1;

    // Empty destination: `()`, `(   )`, `(\n)`.
    if (text.codeUnitAt(pos) == kCloseParen) return pos;

    // 2. Link destination: pointy-bracketed `<...>` or bare.
    if (text.codeUnitAt(pos) == kLessThan) {
      pos++;
      bool closed = false;
      while (pos < length) {
        final int c = text.codeUnitAt(pos);
        if (c == kGreaterThan) {
          pos++;
          closed = true;
          break;
        }
        if (c == kLessThan || _isLineTerminator(c)) return -1;
        if (c == kEscape && pos + 1 < length && isAsciiPunctuation(text.codeUnitAt(pos + 1))) {
          pos += 2;
          continue;
        }
        pos++;
      }
      if (!closed) return -1;
    } else {
      final int destStart = pos;
      while (pos < length) {
        final int c = text.codeUnitAt(pos);
        if (c == kSpace || c == kTab || _isLineTerminator(c)) break;
        if (c < kSpace || c == kAsciiDel) return -1;
        if (c == kEscape && pos + 1 < length && isAsciiPunctuation(text.codeUnitAt(pos + 1))) {
          pos += 2;
          continue;
        }
        if (c == kOpenParen) {
          final int close = matchingParenInRun[pos];
          if (close == -1) return -1;
          pos = close + 1;
          continue;
        }
        if (c == kCloseParen) break;
        pos++;
      }
      if (pos == destStart) return -1;
    }

    // 3. Optional whitespace after destination.
    final int wsAfterDestStart = pos;
    pos = _skipLinkWhitespace(
      text,
      pos,
      length,
      allowNewlineCrossing: allowNewlineCrossing,
    );
    if (pos == -1 || pos >= length) return -1;

    if (text.codeUnitAt(pos) == kCloseParen) return pos;

    // A title must be separated from the destination by whitespace.
    if (pos == wsAfterDestStart) return -1;

    // 4. Optional link title: `"..."`, `'...'`, or `(...)`.
    final int titleOpen = text.codeUnitAt(pos);
    final int titleClose;
    final bool forbidOpenParen;
    if (titleOpen == kDoubleQuote || titleOpen == kSingleQuote) {
      titleClose = titleOpen;
      forbidOpenParen = false;
    } else if (titleOpen == kOpenParen) {
      titleClose = kCloseParen;
      forbidOpenParen = true;
    } else {
      return -1;
    }

    pos++;
    bool titleClosed = false;
    while (pos < length) {
      final int c = text.codeUnitAt(pos);
      if (c == titleClose) {
        pos++;
        titleClosed = true;
        break;
      }
      if (forbidOpenParen && c == kOpenParen) return -1;
      if (c == kEscape && pos + 1 < length && isAsciiPunctuation(text.codeUnitAt(pos + 1))) {
        pos += 2;
        continue;
      }
      if (_isLineTerminator(c)) {
        if (!allowNewlineCrossing) return -1;
        if (c == kCarriageReturn && pos + 1 < length && text.codeUnitAt(pos + 1) == kNewline) {
          pos++;
        }
        if (_startsBlockBoundary(text, pos + 1, length)) return -1;
      }
      pos++;
    }
    if (!titleClosed) return -1;

    // 5. Optional trailing whitespace before `)`.
    pos = _skipLinkWhitespace(
      text,
      pos,
      length,
      allowNewlineCrossing: allowNewlineCrossing,
    );
    if (pos == -1 || pos >= length) return -1;

    return text.codeUnitAt(pos) == kCloseParen ? pos : -1;
  }

  /// Whether [codeUnit] is `\n` or `\r`.
  bool _isLineTerminator(int codeUnit) => codeUnit == kNewline || codeUnit == kCarriageReturn;

  /// Whether [codeUnit] is a space or a tab — the two ATX inline blanks.
  bool _isSpaceOrTab(int codeUnit) => codeUnit == kSpace || codeUnit == kTab;

  /// Resolves the end of an ATX heading's rendered content within
  /// `[contentStart, lineEnd)`, applying CommonMark trailing-whitespace trimming
  /// and optional closing-`#`-run removal (`spec.txt:1174`, `1215`).
  ///
  /// Returns the index one past the last content character. Everything in
  /// `[contentEnd, lineEnd)` is the heading's trailing region (trailing
  /// spaces/tabs plus an optional closing run) and is folded into a
  /// [HeadingSuffixToken] by the caller.
  int _headingContentEnd(String text, int contentStart, int lineEnd) {
    // 1. Trim trailing spaces/tabs.
    int end = lineEnd;
    while (end > contentStart && _isSpaceOrTab(text.codeUnitAt(end - 1))) {
      end--;
    }

    // 2. Peel back a trailing run of unescaped `#`.
    int hashStart = end;
    while (hashStart > contentStart && text.codeUnitAt(hashStart - 1) == kHash) {
      hashStart--;
    }

    // A closing run only counts when it is non-empty and preceded by a space or
    // tab (`spec.txt:1215`). That single check is also what makes it
    // escape-aware: a `\` before the run (`### foo \###`) is not blank, so the
    // run stays content (`spec.txt:1266`); likewise a run glued to a word
    // (`# foo#`) is not blank-preceded and stays content (`spec.txt:1257`).
    // Reading `hashStart - 1` is safe: a heading always has at least one opening
    // `#`, so `hashStart >= contentStart >= 1`. The preceding blank may be the
    // opening separator itself (e.g. `### ###`), which is correct — that still
    // makes the heading empty.
    if (hashStart < end && _isSpaceOrTab(text.codeUnitAt(hashStart - 1))) {
      // Drop the closing run, then trim the spaces/tabs that preceded it.
      end = hashStart;
      while (end > contentStart && _isSpaceOrTab(text.codeUnitAt(end - 1))) {
        end--;
      }
    }

    return end;
  }

  /// Returns whether [codeUnit] is a whitespace character.
  ///
  /// Includes ASCII whitespace, Non-Breaking Spaces (common on iOS),
  /// Ideographic Spaces (common in CJK/Japanese), and general Unicode spaces.
  bool _isWhitespace(int codeUnit) {
    // Fast path for standard ASCII whitespace (Space, Tab, LF, CR)
    if (codeUnit == 0x0020 || // Space
        codeUnit == 0x0009 || // Tab
        codeUnit == 0x000A || // Line Feed
        codeUnit == 0x000D || // Carriage Return
        codeUnit == 0x200B) {
      // Zero-width space (often used in formatting)
      return true;
    }

    // Non-breaking space (very common on iOS/macOS keyboards)
    if (codeUnit == 0x00A0) {
      return true;
    }

    // Quick exit for most standard Latin characters to keep the parser fast
    if (codeUnit < 0x00A0) {
      return false;
    }

    // Ideographic space (Full-width space used in Japanese/Chinese/Korean)
    if (codeUnit == 0x3000) {
      return true;
    }

    // Unicode space block (U+2000 to U+200A: En space, Em space, Hair space, etc.)
    if (codeUnit >= 0x2000 && codeUnit <= 0x200A) {
      return true;
    }

    // Other specific formatting whitespaces
    if (codeUnit == 0x2028 || // Line separator
        codeUnit == 0x2029 || // Paragraph separator
        codeUnit == 0x202F || // Narrow no-break space
        codeUnit == 0x205F) {
      // Medium mathematical space
      return true;
    }

    return false;
  }

  /// Unicode punctuation (P) and symbol (S) categories, which CommonMark
  /// counts as punctuation for flanking. Used only for non-ASCII neighbours.
  static final RegExp _unicodePunctuation = RegExp(r'[\p{P}\p{S}]', unicode: true);

  /// Returns whether [codePoint] is punctuation as CommonMark defines it for
  /// flanking: Unicode categories P and S.
  bool _isPunctuation(int codePoint) {
    if (codePoint < kFirstNonAsciiCodePoint) {
      return isAsciiPunctuation(codePoint);
    }
    return _unicodePunctuation.hasMatch(String.fromCharCode(codePoint));
  }

  /// Returns the code point that ends just before [index], combining a
  /// surrogate pair. [index] must be greater than zero.
  int _codePointBefore(String text, int index) {
    final low = text.codeUnitAt(index - 1);
    if (index >= kSurrogatePairLength && _isLowSurrogate(low)) {
      final high = text.codeUnitAt(index - kSurrogatePairLength);
      if (_isHighSurrogate(high)) return _combineSurrogates(high, low);
    }
    return low;
  }

  /// Returns the code point that starts at [index], combining a surrogate
  /// pair. [index] must be less than [totalLength].
  int _codePointAt(String text, int index, int totalLength) {
    final high = text.codeUnitAt(index);
    if (index + 1 < totalLength && _isHighSurrogate(high)) {
      final low = text.codeUnitAt(index + 1);
      if (_isLowSurrogate(low)) return _combineSurrogates(high, low);
    }
    return high;
  }

  bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= kHighSurrogateStart && codeUnit < kLowSurrogateStart;

  bool _isLowSurrogate(int codeUnit) =>
      codeUnit >= kLowSurrogateStart && codeUnit <= kLowSurrogateEnd;

  int _combineSurrogates(int high, int low) =>
      kSupplementaryPlaneStart +
      ((high - kHighSurrogateStart) << kSurrogateBits) +
      (low - kLowSurrogateStart);

  /// Builds a [DelimiterRunToken] for a maximal run of [charCode] starting at
  /// [pos] with [runLength] characters, carrying both run-level flanking flags
  /// (ADR 0009) and outer neighbour context.
  ///
  /// The start and end of the text count as whitespace. A run is
  /// left-flanking (`canOpen`) when the next character is not whitespace and,
  /// if it is punctuation, the previous character is whitespace or
  /// punctuation. Right-flanking (`canClose`) mirrors this.
  ///
  /// When [charCode] is [kUnderscore], the run also never opens or closes
  /// inside a word: it opens only if it is not right-flanking or follows
  /// punctuation, and closes only if it is not left-flanking or precedes
  /// punctuation.
  ///
  /// Single [kCaret] (`^`) and [kTilde] (`~`) runs are exempt from the
  /// punctuation flanking check so attached script forms like `Task^✅^`,
  /// `x^-1^`, and `Claim^(1)^` pair normally; `~~` (`runLength == 2`) still
  /// follows the full rule.
  DelimiterRunToken _delimiterRunToken(
    String text,
    int charCode,
    int pos,
    int runLength,
    int totalLength,
  ) {
    final after = pos + runLength;
    final nextIsSpace = after >= totalLength || _isWhitespace(text.codeUnitAt(after));
    final prevIsSpace = pos == 0 || _isWhitespace(text.codeUnitAt(pos - 1));
    final bool isScript = runLength == 1 && (charCode == kCaret || charCode == kTilde);
    if (isScript) {
      return DelimiterRunToken(
        charCode,
        position: pos,
        length: runLength,
        canOpen: !nextIsSpace,
        canClose: !prevIsSpace,
      );
    }
    final nextIsPunct = !nextIsSpace && _isPunctuation(_codePointAt(text, after, totalLength));
    final prevIsPunct = !prevIsSpace && _isPunctuation(_codePointBefore(text, pos));

    final leftFlanking = !nextIsSpace && (!nextIsPunct || prevIsSpace || prevIsPunct);
    final rightFlanking = !prevIsSpace && (!prevIsPunct || nextIsSpace || nextIsPunct);
    final bool isUnderscore = charCode == kUnderscore;
    final bool canOpen = isUnderscore
        ? leftFlanking && (!rightFlanking || prevIsPunct)
        : leftFlanking;
    final bool canClose = isUnderscore
        ? rightFlanking && (!leftFlanking || nextIsPunct)
        : rightFlanking;

    return DelimiterRunToken(
      charCode,
      position: pos,
      length: runLength,
      canOpen: canOpen,
      canClose: canClose,
    );
  }

  /// Matches `[` and `]` for CommonMark §6.3 inline links in one linear pass
  /// starting at [startPos], so that [_tryParseLink] is an O(1) lookup
  /// (ADR 0013).
  ///
  /// Uses a stack of open `[` positions:
  /// - Backslash escapes (`\` + ASCII punctuation) and code spans (via
  ///   [indexedCodeSpans]) are skipped in lockstep with [tokenize].
  /// - On `]` with a non-empty stack, the nearest `[` is popped. If `(`
  ///   follows and [indexedLinkTargets] reports a valid target end, the link is
  ///   recorded, the stack is cleared (innermost link wins; any enclosing `[`
  ///   cannot form a link), and the scan jumps past the closing `)` so backticks
  ///   inside the accepted target cannot open a code span.
  /// - On any line terminator a link cannot cross (`!allowNewlineCrossing`, or
  ///   a block boundary / leaving a heading line), the stack is cleared.
  _LinkBracketIndex _indexLinkBrackets(
    String text, {
    required int startPos,
    required bool allowNewlineCrossing,
    required bool startsOnBlockLine,
    required _CodeSpanIndex Function() indexedCodeSpans,
    required _LinkTargetIndex Function() indexedLinkTargets,
  }) {
    final int length = text.length;
    final links = <int, ({int linkTextEnd, int urlEnd})>{};
    final stack = <int>[];
    bool onBlockLine = startsOnBlockLine;
    int pos = startPos;

    while (pos < length) {
      final int c = text.codeUnitAt(pos);

      // Fast path: letters, digits, spaces and most punctuation are none of
      // the characters handled below (`\n`, `\r`, `[`, `\`, `]`, `` ` ``).
      if ((c > kCloseBracket && c != kBacktick) || (c > kCarriageReturn && c < kOpenBracket)) {
        pos++;
        continue;
      }

      if (c == kEscape) {
        if (pos + 1 < length && isAsciiPunctuation(text.codeUnitAt(pos + 1))) {
          pos += 2;
          continue;
        }
      } else if (c == kBacktick) {
        // Code spans bind more tightly than link brackets (CommonMark §6.1):
        // skip a whole span, or a whole run that has no closer.
        pos = indexedCodeSpans().spanEnd(pos);
        continue;
      } else if (c == kOpenBracket) {
        stack.add(pos);
      } else if (c == kCloseBracket) {
        if (stack.isNotEmpty) {
          final int openPos = stack.removeLast();
          if (pos + 1 < length && text.codeUnitAt(pos + 1) == kOpenParen) {
            final int targetEnd = indexedLinkTargets().targetEnd(pos + 1);
            if (targetEnd != -1) {
              links[openPos] = (linkTextEnd: pos, urlEnd: targetEnd);
              // Every remaining `[` below encloses this link and can never form
              // a link (CommonMark §6.3, innermost link wins).
              stack.clear();
              // Skip the accepted link's target in lockstep with `tokenize()`.
              pos = targetEnd + 1;
              continue;
            }
          }
        }
      } else if (_isLineTerminator(c)) {
        if (!allowNewlineCrossing) {
          stack.clear();
        } else {
          final bool? nextOnBlockLine = _blockBoundaryAfter(text, pos, length);
          if (nextOnBlockLine != null) {
            if (onBlockLine || nextOnBlockLine) {
              stack.clear();
            }
            onBlockLine = nextOnBlockLine;
          }
        }
      }

      pos++;
    }

    return _LinkBracketIndex(links);
  }

  /// Attempts to parse a Markdown-style link `[text](url)`.
  ///
  /// Returns the position after the closing parenthesis if successful,
  /// otherwise returns null.
  int? _tryParseLink(
    String text,
    int startPos,
    List<TextfToken> tokens,
    _LinkBracketIndex linkBrackets,
  ) {
    final match = linkBrackets.linkAt(startPos);
    if (match == null) {
      return null;
    }

    final (:linkTextEnd, :urlEnd) = match;
    final int linkTextStart = startPos + 1;
    final int urlStart = linkTextEnd + 2;

    // Successfully parsed a full link structure. Add tokens.
    tokens
      ..add(LinkStartToken(position: startPos, length: 1))
      ..add(
        TextToken(
          // ignore: avoid-substring
          text.substring(linkTextStart, linkTextEnd),
          position: linkTextStart,
          length: linkTextEnd - linkTextStart,
        ),
      )
      ..add(LinkSeparatorToken(position: linkTextEnd, length: 2))
      ..add(
        TextToken(
          // ignore: avoid-substring
          text.substring(urlStart, urlEnd),
          position: urlStart,
          length: urlEnd - urlStart,
        ),
      )
      ..add(LinkEndToken(position: urlEnd, length: 1));

    return urlEnd + 1;
  }

  /// Attempts to parse a widget placeholder `{key}`.
  ///
  /// Returns the position after the closing brace if successful,
  /// otherwise returns null.
  ///
  /// Valid format: `{` followed by alphanumeric characters or underscores,
  /// followed immediately by `}`. Spaces are NOT allowed.
  ///
  /// Examples: `{0}`, `{icon}`, `{my_icon}`, `{Icon1}`.
  /// Invalid examples: `{}`, `{ icon}`, `{a b}`, `{key.name}`.
  int? _tryParsePlaceholder(
    String text,
    int length,
    int startPos,
    List<TextfToken> tokens,
  ) {
    int pos = startPos + 1; // Move past '{'
    final int keyStart = pos;

    while (pos < length) {
      final int char = text.codeUnitAt(pos);

      // Check for allowed characters: 0-9, A-Z, _, a-z
      // 0x30-0x39: 0-9
      // 0x41-0x5A: A-Z
      // 0x5F: _
      // 0x61-0x7A: a-z
      if ((char >= 0x30 && char <= 0x39) ||
          (char >= 0x41 && char <= 0x5A) ||
          char == 0x5F ||
          (char >= 0x61 && char <= 0x7A)) {
        pos++;
        continue;
      }

      // Check for closing brace
      if (char == kCloseBrace) {
        // Must have at least one character between braces
        if (pos == keyStart) {
          return null; // Empty {} is treated as text
        }

        // Successfully parsed a placeholder
        // ignore: avoid-substring
        final String key = text.substring(keyStart, pos);
        tokens.add(
          PlaceholderToken(
            key,
            position: startPos,
            length: (pos + 1) - startPos,
          ),
        );
        return pos + 1;
      }

      // Any other character (space, period, hyphen, emoji) invalidates the placeholder
      return null;
    }

    // End of string reached without closing brace
    return null;
  }
}

/// The backtick runs of one tokenized text and the run that closes each, built
/// by `TextfTokenizer._indexCodeSpans`.
///
/// A run is entered at its first backtick, or at its second when the first is
/// escaped; that opener is one backtick shorter.
class _CodeSpanIndex {
  const new({
    required this._runAtStart,
    required this._starts,
    required this._ends,
    required this._closerFromFirst,
    required this._closerFromSecond,
  });

  /// Run index by the position of its first backtick.
  final Map<int, int> _runAtStart;

  /// Start and end (exclusive) of each run.
  final List<int> _starts;
  final List<int> _ends;

  /// Index of the run closing a run entered at its first backtick, or -1.
  final List<int> _closerFromFirst;

  /// Index of the run closing a run entered at its second backtick, or -1.
  final List<int> _closerFromSecond;

  /// The end of the backtick run that [pos] lies in.
  int runEnd(int pos) {
    final int? k = _runAt(pos);
    return k == null ? pos + 1 : _ends[k];
  }

  /// The end of the code span opening at [pos], or of its run when no run
  /// closes it: where a scan that skips code spans resumes.
  int spanEnd(int pos) {
    final int runEnd = this.runEnd(pos);
    final int? closer = closerFor(pos);
    return closer == null ? runEnd : closer + (runEnd - pos);
  }

  /// The start of the run that closes the code span opening at [pos], or
  /// `null` when no run closes it.
  int? closerFor(int pos) {
    final int closer;
    if (_runAtStart[pos] case final int k) {
      closer = _closerFromFirst[k];
    } else if (_runAtStart[pos - 1] case final int k) {
      closer = _closerFromSecond[k];
    } else {
      return null;
    }

    return closer < 0 ? null : _starts[closer];
  }

  /// The run whose first or second backtick is at [pos].
  int? _runAt(int pos) => _runAtStart[pos] ?? _runAtStart[pos - 1];
}

/// Valid CommonMark §6.3 inline-link targets in one tokenized text, built by
/// `TextfTokenizer._indexLinkTargets` (ADR 0012).
///
/// Maps the position of each `(` immediately following `]` to the position of
/// its closing `)` when the parentheses hold a valid destination and optional
/// title.
class _LinkTargetIndex {
  const new(this._targetEnds);

  final Map<int, int> _targetEnds;

  /// Position of the closing `)` for the link target opening at [openParenPos],
  /// or `-1` when no valid target starts there.
  int targetEnd(int openParenPos) => _targetEnds[openParenPos] ?? -1;
}

/// Matched CommonMark §6.3 inline links `[text](target)` in one tokenized text,
/// built by `TextfTokenizer._indexLinkBrackets` (ADR 0013).
///
/// Maps the position of each opening `[` that forms a valid link to the
/// positions of its closing `]` and `)`.
class _LinkBracketIndex {
  const new(this._links);

  final Map<int, ({int linkTextEnd, int urlEnd})> _links;

  /// Link text end (`]`) and target end (`)`) for the link opening at
  /// [openBracketPos], or `null` when no valid link starts there.
  ({int linkTextEnd, int urlEnd})? linkAt(int openBracketPos) => _links[openBracketPos];
}
