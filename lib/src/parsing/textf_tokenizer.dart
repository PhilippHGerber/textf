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

    // Which `(` have a closing `)`, built on the first nested `](` in a link's
    // text: one pass over the text, so every inner-link check is O(1).
    Uint8List? closedParens;
    Uint8List indexedClosedParens() =>
        closedParens ??= _indexClosedParens(text, allowNewlineCrossing: allowNewlineCrossing);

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

      // Handle escape character
      if (currentChar == kEscape && pos + 1 < length) {
        final int nextChar = text.codeUnitAt(pos + 1);
        // Check if next char is a formatting character, link char, or placeholder brace
        if (nextChar == kAsterisk ||
            nextChar == kUnderscore ||
            nextChar == kTilde ||
            nextChar == kBacktick ||
            nextChar == kPlus ||
            nextChar == kEquals ||
            nextChar == kCaret ||
            nextChar == kEscape ||
            nextChar == kOpenBracket ||
            nextChar == kCloseBracket ||
            nextChar == kOpenParen ||
            nextChar == kCloseParen ||
            nextChar == kOpenBrace ||
            nextChar == kCloseBrace ||
            nextChar == kHash ||
            // `\-` escapes the thematic-break marker: emitting the escape marker
            // on the `\` breaks the line-start marker run so `\---` renders as
            // the literal text `---` rather than a rule (`spec.txt:1263`).
            nextChar == kDash) {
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

      // Identify token patterns without semantic interpretation
      if (currentChar == kAsterisk) {
        // Check for bold+italic (***)
        if (pos + 2 < length &&
            text.codeUnitAt(pos + 1) == kAsterisk &&
            text.codeUnitAt(pos + 2) == kAsterisk) {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 3, length);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.boldItalic,
              '***',
              position: pos,
              length: 3,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos += 3;
          textStart = pos;
        }
        // Check for bold (**)
        else if (pos + 1 < length && text.codeUnitAt(pos + 1) == kAsterisk) {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 2, length);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.bold,
              '**',
              position: pos,
              length: 2,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos += 2;
          textStart = pos;
        }
        // Italic (*)
        else {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 1, length);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.italic,
              '*',
              position: pos,
              length: 1,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos++;
          textStart = pos;
        }
      } else if (currentChar == kUnderscore) {
        // Check for bold+italic (___)
        if (pos + 2 < length &&
            text.codeUnitAt(pos + 1) == kUnderscore &&
            text.codeUnitAt(pos + 2) == kUnderscore) {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 3, length, underscore: true);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.boldItalic,
              '___',
              position: pos,
              length: 3,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos += 3;
          textStart = pos;
        }
        // Check for bold (__)
        else if (pos + 1 < length && text.codeUnitAt(pos + 1) == kUnderscore) {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 2, length, underscore: true);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.bold,
              '__',
              position: pos,
              length: 2,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos += 2;
          textStart = pos;
        }
        // Italic (_)
        else {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 1, length, underscore: true);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.italic,
              '_',
              position: pos,
              length: 1,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos++;
          textStart = pos;
        }
      } else if (currentChar == kTilde) {
        // Check for strikethrough (~~)
        if (pos + 1 < length && text.codeUnitAt(pos + 1) == kTilde) {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 2, length);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.strikethrough,
              '~~',
              position: pos,
              length: 2,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos += 2;
          textStart = pos;
        } else {
          // Single tilde for subscript
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 1, length);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.subscript,
              '~',
              position: pos,
              length: 1,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos++;
          textStart = pos;
        }
      } else if (currentChar == kCaret) {
        // Caret for superscript
        addTextToken(textStart, pos);
        final flags = _flankingFlags(text, pos, 1, length);
        tokens.add(
          FormatMarkerToken(
            FormatMarkerType.superscript,
            '^',
            position: pos,
            length: 1,
            canOpen: flags.canOpen,
            canClose: flags.canClose,
          ),
        );
        pos++;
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
      } else if (currentChar == kPlus) {
        // Check for underline (++)
        if (pos + 1 < length && text.codeUnitAt(pos + 1) == kPlus) {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 2, length);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.underline,
              '++',
              position: pos,
              length: 2,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos += 2;
          textStart = pos;
        } else {
          // Single plus treated as plain text
          pos++;
        }
      } else if (currentChar == kEquals) {
        // Check for highlight (==)
        if (pos + 1 < length && text.codeUnitAt(pos + 1) == kEquals) {
          addTextToken(textStart, pos);
          final flags = _flankingFlags(text, pos, 2, length);
          tokens.add(
            FormatMarkerToken(
              FormatMarkerType.highlight,
              '==',
              position: pos,
              length: 2,
              canOpen: flags.canOpen,
              canClose: flags.canClose,
            ),
          );
          pos += 2;
          textStart = pos;
        } else {
          pos++;
        }
      } else if (currentChar == kOpenBracket && !asLinkText) {
        // Check for link start [text](url)
        addTextToken(textStart, pos);
        final int? nextPos = _tryParseLink(
          text,
          length,
          pos,
          tokens,
          allowNewlineCrossing: allowNewlineCrossing,
          indexedCodeSpans: indexedCodeSpans,
          indexedClosedParens: indexedClosedParens,
        );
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

  /// Whether a line that starts inside link text `[textStart, textEnd)` is an
  /// ATX heading or a thematic break.
  ///
  /// CommonMark parses blocks before inlines, so such a line ends the
  /// paragraph and no link forms. A `\r\n` pair is checked once, at its `\n`.
  /// Runs only after a bracket scan has found `](` and walks only the range
  /// that scan just walked, so it at most doubles the scan's cost and never
  /// changes its growth. Kept out of the bracket scan, whose hot loop it would
  /// slow down.
  bool _spansBlockConstruct(String text, int textStart, int textEnd, int length) {
    for (int pos = textStart; pos < textEnd; pos++) {
      final int c = text.codeUnitAt(pos);
      if (_isLineTerminator(c) && (_blockLineAfter(text, pos, length) ?? false)) return true;
    }

    return false;
  }

  /// Whether the line after the line terminator at [pos] is an ATX heading or
  /// a thematic break, or `null` when [pos] is the `\r` of a `\r\n` pair.
  ///
  /// A `\r\n` pair is one terminator, so callers handle it once, at its `\n`.
  /// Shared by [_spansBlockConstruct] and [_indexCodeSpans].
  bool? _blockLineAfter(String text, int pos, int length) {
    if (text.codeUnitAt(pos) == kCarriageReturn &&
        pos + 1 < length &&
        text.codeUnitAt(pos + 1) == kNewline) {
      return null;
    }

    return _startsBlockConstruct(text, pos + 1, length);
  }

  /// Whether the line starting at [lineStart] is an ATX heading or a thematic
  /// break — a line-scoped block construct.
  ///
  /// Used by [_blockLineAfter]. Bounded by the line's leading
  /// indentation, `#` run, or thematic-break marker run (see
  /// [_tryThematicBreak]), which ends at the first other character.
  bool _startsBlockConstruct(String text, int lineStart, int length) {
    int pos = lineStart;
    while (pos < length && pos - lineStart <= kMaxHeadingIndent && text.codeUnitAt(pos) == kSpace) {
      pos++;
    }
    if (pos >= length || pos - lineStart > kMaxHeadingIndent) return false;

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
    bool onBlockLine = checkBlockLines && _startsBlockConstruct(text, 0, length);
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
          final bool? nextOnBlockLine = _blockLineAfter(text, pos, length);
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

  /// Marks every `(` in [text] that has a closing `)`, in one pass, so that
  /// checking whether the URL of a `](` ends is O(1).
  ///
  /// Follows the URL scan in [_tryParseLink]: parentheses nest, a backslash
  /// escapes any character but a line terminator, and with
  /// [allowNewlineCrossing] unset no pair crosses a line terminator. The result
  /// holds 1 at the position of each closed `(` and 0 everywhere else.
  Uint8List _indexClosedParens(String text, {required bool allowNewlineCrossing}) {
    final int length = text.length;
    final closed = Uint8List(length);
    final open = <int>[];
    for (int pos = 0; pos < length; pos++) {
      final int c = text.codeUnitAt(pos);
      if (c == kOpenParen) {
        open.add(pos);
      } else if (c == kCloseParen) {
        if (open.isNotEmpty) closed[open.removeLast()] = 1;
      } else if (c == kEscape) {
        if (pos + 1 < length && !_isLineTerminator(text.codeUnitAt(pos + 1))) pos++;
      } else if (!allowNewlineCrossing && _isLineTerminator(c)) {
        open.clear();
      }
    }

    return closed;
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
      return (codePoint >= kAsciiPunctuationStart1 && codePoint <= kAsciiPunctuationEnd1) ||
          (codePoint >= kAsciiPunctuationStart2 && codePoint <= kAsciiPunctuationEnd2) ||
          (codePoint >= kAsciiPunctuationStart3 && codePoint <= kAsciiPunctuationEnd3) ||
          (codePoint >= kAsciiPunctuationStart4 && codePoint <= kAsciiPunctuationEnd4);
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

  /// Computes left- and right-flanking flags for a marker (ADR 0009).
  ///
  /// * [pos] — start of the marker in the string.
  /// * [tokenLength] — number of characters in the marker.
  /// * [totalLength] — total length of the source string.
  ///
  /// The start and end of the text count as whitespace. A marker is
  /// left-flanking (`canOpen`) when the next character is not whitespace and,
  /// if it is punctuation, the previous character is whitespace or
  /// punctuation. Right-flanking (`canClose`) mirrors this.
  ///
  /// With [underscore] set, the marker also never opens or closes inside a
  /// word: it opens only if it is not right-flanking or follows punctuation,
  /// and closes only if it is not left-flanking or precedes punctuation.
  ({bool canOpen, bool canClose}) _flankingFlags(
    String text,
    int pos,
    int tokenLength,
    int totalLength, {
    bool underscore = false,
  }) {
    final after = pos + tokenLength;
    final nextIsSpace = after >= totalLength || _isWhitespace(text.codeUnitAt(after));
    final prevIsSpace = pos == 0 || _isWhitespace(text.codeUnitAt(pos - 1));
    final nextIsPunct = !nextIsSpace && _isPunctuation(_codePointAt(text, after, totalLength));
    final prevIsPunct = !prevIsSpace && _isPunctuation(_codePointBefore(text, pos));

    final leftFlanking = !nextIsSpace && (!nextIsPunct || prevIsSpace || prevIsPunct);
    final rightFlanking = !prevIsSpace && (!prevIsPunct || nextIsSpace || nextIsPunct);
    if (!underscore) return (canOpen: leftFlanking, canClose: rightFlanking);

    return (
      canOpen: leftFlanking && (!rightFlanking || prevIsPunct),
      canClose: rightFlanking && (!leftFlanking || nextIsPunct),
    );
  }

  /// Attempts to parse a Markdown-style link `[text](url)`.
  ///
  /// Returns the position after the closing parenthesis if successful,
  /// otherwise returns null.
  int? _tryParseLink(
    String text,
    int length,
    int startPos,
    List<TextfToken> tokens, {
    required bool allowNewlineCrossing,
    required _CodeSpanIndex Function() indexedCodeSpans,
    required Uint8List Function() indexedClosedParens,
  }) {
    int pos = startPos + 1; // Move past '['

    // 1. Find the end of link text ']'
    final int linkTextStart = pos;
    int nestLevel = 0;
    int linkTextEnd = -1;

    bool hasLineTerminator = false;

    while (pos < length) {
      // Inner loop for link text
      final int c = text.codeUnitAt(pos);

      // Fast path: letters, digits, spaces and most punctuation are none of
      // the characters handled below (`\n`, `\r`, `[`, `\`, `]`, `` ` ``).
      if ((c > kCloseBracket && c != kBacktick) || (c > kCarriageReturn && c < kOpenBracket)) {
        pos++;
        continue;
      }

      if (c == kBacktick) {
        // Code spans bind more tightly than link brackets (CommonMark §6.1):
        // skip a whole span, or a whole run that has no closer.
        pos = indexedCodeSpans().spanEnd(pos);
        continue;
      } else if (c == kOpenBracket) {
        nestLevel++;
      } else if (c == kCloseBracket) {
        if (nestLevel > 0) {
          // Links cannot contain links; the innermost one wins (CommonMark
          // §6.3). A nested `](` whose URL closes is an inner link, even when
          // that URL ends after this link would.
          if (pos + 1 < length &&
              text.codeUnitAt(pos + 1) == kOpenParen &&
              indexedClosedParens()[pos + 1] != 0) {
            return null;
          }
          nestLevel--;
        } else {
          // This is the closing bracket for our link text
          linkTextEnd = pos;
          // Check if followed by opening parenthesis for URL
          if (pos + 1 < length && text.codeUnitAt(pos + 1) == kOpenParen) {
            break; // Found '](', proceed
          } else {
            return null; // Not part of a complete [text](link)
          }
        }
      } else if (c == kEscape) {
        // Skip the escaped character. A line terminator is never escaped, so
        // the line after `\` is still checked for a block construct.
        if (pos + 1 < length && !_isLineTerminator(text.codeUnitAt(pos + 1))) pos++;
      } else if (_isLineTerminator(c)) {
        // Check for newline crossing if not allowed
        if (!allowNewlineCrossing) {
          return null; // Not part of a complete single-line [text](link)
        }
        hasLineTerminator = true;
      }
      pos++;
    }

    if (linkTextEnd == -1 || pos + 1 >= length || text.codeUnitAt(pos + 1) != kOpenParen) {
      return null;
    }

    if (hasLineTerminator && _spansBlockConstruct(text, linkTextStart, linkTextEnd, length)) {
      return null;
    }

    // 2. Find the end of URL ')'
    final int urlStart = linkTextEnd + 2;
    pos = urlStart;
    int urlEnd = -1;
    nestLevel = 0;

    while (pos < length) {
      final int c = text.codeUnitAt(pos);

      // Check for newline crossing if not allowed
      if (!allowNewlineCrossing && (c == kNewline || c == kCarriageReturn)) {
        return null;
      }

      // As in the link text, a line terminator is never escaped.
      if (c == kEscape && pos + 1 < length && !_isLineTerminator(text.codeUnitAt(pos + 1))) {
        pos += 2;
        continue;
      }
      if (c == kOpenParen) {
        nestLevel++;
      } else if (c == kCloseParen) {
        if (nestLevel > 0) {
          nestLevel--;
        } else {
          urlEnd = pos;
          break;
        }
      }
      pos++;
    }

    if (urlEnd == -1) {
      return null;
    }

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
