import '../../core/constants.dart';
import '../../core/textf_limits.dart';
import '../../models/textf_token.dart';

/// Identifies and validates matching pairs of formatting markers in a token list.
///
/// Cuts [DelimiterRunToken]s into [FormatMarkerToken]s (and any literal
/// remainder [TextToken]s), then runs per-type pairing and LIFO nesting
/// validation. Callers receive both the resolved token list and the validated
/// pair map from a single entry point.
///
/// Code spans need no pass of their own: the tokenizer emits each as an
/// opener, one literal content token and a closer, so no other pair can sit
/// inside one or cross it.
class PairValidator {
  static const int _maxDepth = TextfLimits.maxNestingDepth;
  static const int _tripleLength = 3;
  static const int _doubleLength = 2;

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
    final List<TextfToken> tokens = _expandDelimiterRuns(rawTokens);
    final Map<int, int> pairs = {};

    _identifySimplePairs(tokens, pairs, allowNewlineCrossing: allowNewlineCrossing);

    return (tokens: tokens, pairs: _validateNesting(tokens, pairs));
  }

  // -------------------------------------------------------------------------
  // Pass 0 (shim): cut DelimiterRunTokens with legacy greedy split & flanking
  // -------------------------------------------------------------------------

  static List<TextfToken> _expandDelimiterRuns(List<TextfToken> rawTokens) {
    bool hasRun = false;
    for (final token in rawTokens) {
      if (token is DelimiterRunToken) {
        hasRun = true;
        break;
      }
    }
    if (!hasRun) return rawTokens;

    final resolved = <TextfToken>[];
    for (final token in rawTokens) {
      if (token is DelimiterRunToken) {
        _cutLegacyRun(token, resolved);
      } else {
        resolved.add(token);
      }
    }
    return resolved;
  }

  static void _cutLegacyRun(DelimiterRunToken run, List<TextfToken> out) {
    final int charCode = run.charCode;
    final int runEnd = run.position + run.length;
    int pos = run.position;

    if (charCode == kAsterisk || charCode == kUnderscore) {
      final bool isStar = charCode == kAsterisk;
      final String triple = isStar ? '***' : '___';
      final String doubleMark = isStar ? '**' : '__';
      final String single = isStar ? '*' : '_';

      while (pos < runEnd) {
        final int remaining = runEnd - pos;
        if (remaining >= _tripleLength) {
          _emitPiece(run, FormatMarkerType.boldItalic, triple, pos, _tripleLength, out);
          pos += _tripleLength;
        } else if (remaining == _doubleLength) {
          _emitPiece(run, FormatMarkerType.bold, doubleMark, pos, _doubleLength, out);
          pos += _doubleLength;
        } else {
          _emitPiece(run, FormatMarkerType.italic, single, pos, 1, out);
          pos++;
        }
      }
    } else if (charCode == kTilde) {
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

      final bool leftFlanking = !nextIsSpace && (!nextIsPunct || prevIsSpace || prevIsPunct);
      final bool rightFlanking = !prevIsSpace && (!prevIsPunct || nextIsSpace || nextIsPunct);
      if (run.charCode == kUnderscore) {
        canOpen = leftFlanking && (!rightFlanking || prevIsPunct);
        canClose = rightFlanking && (!leftFlanking || nextIsPunct);
      } else {
        canOpen = leftFlanking;
        canClose = rightFlanking;
      }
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
  // Pass 1: simple per-type stack pairing
  // -------------------------------------------------------------------------

  static void _identifySimplePairs(
    List<TextfToken> tokens,
    Map<int, int> pairs, {
    bool allowNewlineCrossing = true,
  }) {
    final List<int>? nlPrefix = allowNewlineCrossing ? null : _buildNewlinePrefixSum(tokens);

    final Map<FormatMarkerType, List<int>> openingStacks = {
      FormatMarkerType.bold: [],
      FormatMarkerType.italic: [],
      FormatMarkerType.boldItalic: [],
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
