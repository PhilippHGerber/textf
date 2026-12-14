import '../../core/constants.dart';
import '../../core/textf_limits.dart';
import '../../models/textf_token.dart';

/// Identifies and validates matching pairs of formatting markers in a token list.
///
/// Pairs `*` and `_` [DelimiterRunToken]s according to CommonMark §6.2 (0.31.2)
/// using a delimiter stack with an `openers_bottom` table so total work stays
/// O(N). Extension delimiter runs (`~`, `^`, `+`, `=`) are cut and paired with
/// the legacy per-type stack until ticket 03. Finally, LIFO nesting validation
/// enforces proper nesting across all marker types and caps depth at
/// [TextfLimits.maxNestingDepth] outside-in.
///
/// Code spans need no pass of their own: the tokenizer emits each as an
/// opener, one literal content token and a closer, so no other pair can sit
/// inside one or cross it.
class PairValidator {
  static const int _maxDepth = TextfLimits.maxNestingDepth;
  static const int _tripleLength = 3;
  static const int _doubleLength = 2;

  /// Table size for CommonMark's `openers_bottom` memo:
  /// 2 characters (`*`, `_`) × 3 length classes (`origLength % 3`) × 2 `canOpen` states.
  static const int _openersBottomSize = 12;
  static const int _underscoreKeyOffset = 6;

  /// Cuts delimiter runs into formatting markers and identifies matching, valid
  /// pairs of formatting markers.
  ///
  /// [allowNewlineCrossing] — when false, pairs whose span contains a newline
  /// are rejected. Set to false for the editing controller path where
  /// cross-line pairing is always accidental; leave true (default) for the
  /// display widget where developer-authored cross-line formatting is
  /// intentional.
  ///
  /// Returns the resolved token list (with all [DelimiterRunToken]s cut into
  /// markers/text) and a bidirectional map of matching token indices.
  static ({List<TextfToken> tokens, Map<int, int> pairs}) identifyPairs(
    List<TextfToken> rawTokens, {
    bool allowNewlineCrossing = true,
  }) {
    final Map<int, int> pairs = {};
    final List<TextfToken> tokens = _resolveDelimiterRuns(
      rawTokens,
      pairs,
      allowNewlineCrossing: allowNewlineCrossing,
    );

    _identifySimplePairs(tokens, pairs, allowNewlineCrossing: allowNewlineCrossing);

    return (tokens: tokens, pairs: _validateNesting(tokens, pairs));
  }

  // -------------------------------------------------------------------------
  // Pass 0: CommonMark §6.2 pairing for `*` and `_` + legacy cut for others
  // -------------------------------------------------------------------------

  static List<TextfToken> _resolveDelimiterRuns(
    List<TextfToken> rawTokens,
    Map<int, int> pairs, {
    required bool allowNewlineCrossing,
  }) {
    final List<_DelimNode> emphNodes = [];
    bool hasAnyRun = false;

    for (int i = 0; i < rawTokens.length; i++) {
      final token = rawTokens[i];
      if (token is DelimiterRunToken) {
        hasAnyRun = true;
        if (token.charCode == kAsterisk || token.charCode == kUnderscore) {
          final node = _DelimNode(rawIndex: i, run: token);
          if (emphNodes.isNotEmpty) {
            final prev = emphNodes.last..next = node;
            node.prev = prev;
          }
          emphNodes.add(node);
        }
      }
    }

    if (!hasAnyRun) return rawTokens;

    final List<_EmphPair> emphPairs = emphNodes.length >= _doubleLength
        ? _pairEmphasisRuns(
            rawTokens,
            emphNodes.first,
            allowNewlineCrossing: allowNewlineCrossing,
          )
        : const [];

    final resolved = <TextfToken>[];
    int emphIdx = 0;

    for (int i = 0; i < rawTokens.length; i++) {
      final token = rawTokens[i];
      if (token is DelimiterRunToken) {
        if (token.charCode == kAsterisk || token.charCode == kUnderscore) {
          _emitEmphasisNode(emphNodes[emphIdx], resolved);
          emphIdx++;
        } else {
          _cutLegacyExtensionRun(token, resolved);
        }
      } else {
        resolved.add(token);
      }
    }

    for (final pair in emphPairs) {
      pairs[pair.openerTokenIndex] = pair.closerTokenIndex;
      pairs[pair.closerTokenIndex] = pair.openerTokenIndex;
    }

    return resolved;
  }

  /// Runs CommonMark §6.2 `process_emphasis` on the doubly-linked list of
  /// `*` and `_` delimiter runs starting at [head].
  ///
  /// Consecutive pairs cut from the same opening run and the same closing run
  /// collapse into a single [_EmphPair] so they occupy one nesting level.
  static List<_EmphPair> _pairEmphasisRuns(
    List<TextfToken> rawTokens,
    _DelimNode head, {
    required bool allowNewlineCrossing,
  }) {
    final List<int>? nlPrefix = allowNewlineCrossing ? null : _buildNewlinePrefixSum(rawTokens);
    // Stores the rawIndex lower bound per (char, origLength % 3, closer.canOpen).
    // Using rawIndex instead of node pointers stays valid even if an intervening
    // node is removed by a later outer match.
    final openersBottom = List<int>.filled(_openersBottomSize, -1);
    final emphPairs = <_EmphPair>[];

    _DelimNode? closer = head;
    while (closer != null) {
      if (!closer.run.canClose) {
        closer = closer.next;
        continue;
      }

      final int closerChar = closer.run.charCode;
      final int closerOrigLen = closer.run.length;
      final bool closerCanOpen = closer.run.canOpen;
      final int bottomKey =
          (closerChar == kAsterisk ? 0 : _underscoreKeyOffset) +
          (closerOrigLen % _tripleLength) * _doubleLength +
          (closerCanOpen ? 1 : 0);
      final int bottomRawIndex = openersBottom[bottomKey];

      _DelimNode? opener = closer.prev;
      _DelimNode? matchedOpener;

      while (opener != null && opener.rawIndex > bottomRawIndex) {
        if (nlPrefix != null && nlPrefix[closer.rawIndex] > nlPrefix[opener.rawIndex]) {
          break;
        }

        if (opener.run.charCode == closerChar && opener.run.canOpen) {
          final bool isOddMatch =
              (closerCanOpen || opener.run.canClose) &&
              closerOrigLen % _tripleLength != 0 &&
              (opener.run.length + closerOrigLen) % _tripleLength == 0;
          if (!isOddMatch) {
            matchedOpener = opener;
            break;
          }
        }
        opener = opener.prev;
      }

      if (matchedOpener != null) {
        final int useDelims =
            matchedOpener.remaining >= _doubleLength && closer.remaining >= _doubleLength
            ? _doubleLength
            : 1;

        matchedOpener.remaining -= useDelims;
        closer.remaining -= useDelims;

        final _EmphPair? prevPair = closer.closedPairs?.lastOrNull;
        if (prevPair != null && identical(prevPair.openerNode, matchedOpener)) {
          prevPair.count += useDelims;
          if (useDelims == _doubleLength) {
            prevPair.hasBold = true;
          } else {
            prevPair.hasItalic = true;
          }
        } else {
          final pair = _EmphPair(
            openerNode: matchedOpener,
            closerNode: closer,
            count: useDelims,
            hasBold: useDelims == _doubleLength,
            hasItalic: useDelims == 1,
          );
          (matchedOpener.openedPairs ??= []).add(pair);
          (closer.closedPairs ??= []).add(pair);
          emphPairs.add(pair);
        }

        // Remove all delimiters strictly between matchedOpener and closer.
        matchedOpener.next = closer;
        closer.prev = matchedOpener;

        if (matchedOpener.remaining == 0) {
          _removeNode(matchedOpener);
        }

        if (closer.remaining == 0) {
          final _DelimNode? next = closer.next;
          _removeNode(closer);
          closer = next;
        }
      } else {
        openersBottom[bottomKey] = closer.rawIndex - 1;
        final _DelimNode? next = closer.next;
        if (!closerCanOpen) {
          _removeNode(closer);
        }
        closer = next;
      }
    }

    return emphPairs;
  }

  static void _removeNode(_DelimNode node) {
    final _DelimNode? prev = node.prev;
    final _DelimNode? next = node.next;
    if (prev != null) prev.next = next;
    if (next != null) next.prev = prev;
  }

  /// Emits tokens for a `*` or `_` delimiter run in left-to-right source order:
  /// 1. Closed pairs (innermost first, consuming from the left of the run).
  /// 2. Any unused literal remainder characters.
  /// 3. Opened pairs (outermost first, consuming from the right of the run).
  static void _emitEmphasisNode(_DelimNode node, List<TextfToken> out) {
    final String ch = String.fromCharCode(node.run.charCode);
    int pos = node.run.position;

    final List<_EmphPair>? closed = node.closedPairs;
    if (closed != null) {
      for (final pair in closed) {
        pair.closerTokenIndex = out.length;
        out.add(
          FormatMarkerToken(
            pair.markerType,
            ch * pair.count,
            position: pos,
            length: pair.count,
            canOpen: false,
          ),
        );
        pos += pair.count;
      }
    }

    if (node.remaining > 0) {
      out.add(TextToken(ch * node.remaining, position: pos, length: node.remaining));
      pos += node.remaining;
    }

    final List<_EmphPair>? opened = node.openedPairs;
    if (opened != null) {
      for (int j = opened.length - 1; j >= 0; j--) {
        final pair = opened[j]..openerTokenIndex = out.length;
        out.add(
          FormatMarkerToken(
            pair.markerType,
            ch * pair.count,
            position: pos,
            length: pair.count,
            canClose: false,
          ),
        );
        pos += pair.count;
      }
    }
  }

  static void _cutLegacyExtensionRun(DelimiterRunToken run, List<TextfToken> out) {
    final int charCode = run.charCode;
    final int runEnd = run.position + run.length;
    int pos = run.position;

    if (charCode == kTilde) {
      while (pos < runEnd) {
        final int remaining = runEnd - pos;
        if (remaining >= _doubleLength) {
          _emitPiece(run, FormatMarkerType.strikethrough, '~~', pos, _doubleLength, out);
          pos += _doubleLength;
        } else {
          _emitPiece(run, FormatMarkerType.subscript, '~', pos, 1, out);
          pos++;
        }
      }
    } else if (charCode == kCaret) {
      while (pos < runEnd) {
        _emitPiece(run, FormatMarkerType.superscript, '^', pos, 1, out);
        pos++;
      }
    } else if (charCode == kPlus || charCode == kEquals) {
      final bool isPlus = charCode == kPlus;
      final FormatMarkerType markerType = isPlus
          ? FormatMarkerType.underline
          : FormatMarkerType.highlight;
      final String doubleMark = isPlus ? '++' : '==';
      final String single = isPlus ? '+' : '=';

      while (pos < runEnd) {
        final int remaining = runEnd - pos;
        if (remaining >= _doubleLength) {
          _emitPiece(run, markerType, doubleMark, pos, _doubleLength, out);
          pos += _doubleLength;
        } else {
          out.add(TextToken(single, position: pos, length: 1));
          pos++;
        }
      }
    }
  }

  static void _emitPiece(
    DelimiterRunToken run,
    FormatMarkerType markerType,
    String value,
    int pos,
    int pieceLength,
    List<TextfToken> out,
  ) {
    final bool canOpen;
    final bool canClose;
    if (pieceLength == run.length) {
      canOpen = run.canOpen;
      canClose = run.canClose;
    } else {
      final bool isFirst = pos == run.position;
      final bool isLast = pos + pieceLength == run.position + run.length;
      final bool prevIsSpace = isFirst && run.prevIsSpace;
      final bool prevIsPunct = !isFirst || run.prevIsPunct;
      final bool nextIsSpace = isLast && run.nextIsSpace;
      final bool nextIsPunct = !isLast || run.nextIsPunct;

      canOpen = !nextIsSpace && (!nextIsPunct || prevIsSpace || prevIsPunct);
      canClose = !prevIsSpace && (!prevIsPunct || nextIsSpace || nextIsPunct);
    }

    out.add(
      FormatMarkerToken(
        markerType,
        value,
        position: pos,
        length: pieceLength,
        canOpen: canOpen,
        canClose: canClose,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Pass 1: simple per-type stack pairing for extension markers and code spans
  // -------------------------------------------------------------------------

  static void _identifySimplePairs(
    List<TextfToken> tokens,
    Map<int, int> pairs, {
    bool allowNewlineCrossing = true,
  }) {
    final List<int>? nlPrefix = allowNewlineCrossing ? null : _buildNewlinePrefixSum(tokens);

    final Map<FormatMarkerType, List<int>> openingStacks = {
      FormatMarkerType.strikethrough: [],
      FormatMarkerType.code: [],
      FormatMarkerType.underline: [],
      FormatMarkerType.highlight: [],
      FormatMarkerType.superscript: [],
      FormatMarkerType.subscript: [],
    };

    for (int i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (token is! FormatMarkerToken) continue;

      final stack = openingStacks[token.markerType];
      if (stack == null) continue;

      if (stack.isNotEmpty && token.canClose) {
        final int openingIndex = stack.last;

        if (nlPrefix != null && nlPrefix[i - 1] > nlPrefix[openingIndex]) {
          if (token.canOpen) stack.add(i);
          continue;
        }

        stack.removeLast();
        pairs[openingIndex] = i;
        pairs[i] = openingIndex;
      } else if (token.canOpen) {
        stack.add(i);
      }
    }
  }

  static List<int> _buildNewlinePrefixSum(List<TextfToken> tokens) {
    final result = List<int>.filled(tokens.length, 0);
    var count = 0;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (token is TextToken && (token.value.contains('\n') || token.value.contains('\r'))) {
        count++;
      }
      result[i] = count;
    }
    return result;
  }

  // -------------------------------------------------------------------------
  // Pass 2: LIFO nesting validation and depth enforcement
  // -------------------------------------------------------------------------

  static Map<int, int> _validateNesting(
    List<TextfToken> tokens,
    Map<int, int> candidatePairs,
  ) {
    final Map<int, int> validatedPairs = Map.of(candidatePairs);
    final List<int> openingStack = [];
    final Set<int> invalidPairs = {};

    for (int i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (token is TextToken) continue;

      final matchingIndex = candidatePairs[i];
      if (matchingIndex == null) continue;

      if (matchingIndex > i) {
        if (openingStack.length >= _maxDepth) {
          invalidPairs
            ..add(i)
            ..add(matchingIndex);
          continue;
        }
        openingStack.add(i);
      } else {
        if (openingStack.isNotEmpty && openingStack.last == matchingIndex) {
          openingStack.removeLast();
        } else {
          _markImproperNesting(openingStack, matchingIndex, invalidPairs, candidatePairs);
        }
      }
    }

    invalidPairs.forEach(validatedPairs.remove);
    return validatedPairs;
  }

  static void _markImproperNesting(
    List<int> openingStack,
    int matchingIndex,
    Set<int> invalidPairs,
    Map<int, int> pairs,
  ) {
    int openingPos = -1;
    for (int j = 0; j < openingStack.length; j++) {
      if (openingStack[j] == matchingIndex) {
        openingPos = j;
        break;
      }
    }

    if (openingPos != -1) {
      for (int j = openingPos; j < openingStack.length; j++) {
        final openIndex = openingStack[j];
        final closeIndex = pairs[openIndex]!;
        invalidPairs
          ..add(openIndex)
          ..add(closeIndex);
      }
      openingStack.removeRange(openingPos, openingStack.length);
    }
  }
}

/// A node in the CommonMark §6.2 delimiter stack representing one `*` or `_`
/// [DelimiterRunToken] in the raw token stream.
final class _DelimNode {
  new({required this.rawIndex, required this.run}) : remaining = run.length;

  final int rawIndex;
  final DelimiterRunToken run;
  int remaining;

  _DelimNode? prev;
  _DelimNode? next;

  /// Pairs opened by this run, recorded inner-to-outer (emitted in reverse).
  List<_EmphPair>? openedPairs;

  /// Pairs closed by this run, recorded inner-to-outer (emitted in order).
  List<_EmphPair>? closedPairs;
}

/// One collapsed emphasis level cut between a single opening run and a single
/// closing run.
final class _EmphPair {
  new({
    required this.openerNode,
    required this.closerNode,
    required this.count,
    required this.hasBold,
    required this.hasItalic,
  });

  final _DelimNode openerNode;
  final _DelimNode closerNode;
  int count;
  bool hasBold;
  bool hasItalic;

  int openerTokenIndex = -1;
  int closerTokenIndex = -1;

  FormatMarkerType get markerType {
    if (hasBold && hasItalic) return FormatMarkerType.boldItalic;
    if (hasBold) return FormatMarkerType.bold;
    return FormatMarkerType.italic;
  }
}
