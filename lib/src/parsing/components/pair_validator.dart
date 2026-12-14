import '../../core/constants.dart';
import '../../core/textf_limits.dart';
import '../../models/textf_token.dart';
import 'link_validator.dart';

/// Identifies and validates matching pairs of formatting markers in a token list.
///
/// Pairs all [DelimiterRunToken]s on one unified CommonMark §6.2 delimiter
/// stack with an `openers_bottom` table so total work stays O(N):
/// - `*` and `_` follow CommonMark §6.2 (0.31.2), including the multiple-of-3
///   rule on original run lengths and same-run collapsing.
/// - Extension markers (`~~`, `~`, `^`, `++`, `==`) pair only at their exact
///   run length (`2` for `~~`/`++`/`==`, `1` for `~`/`^`); any other length
///   stays literal as a whole. Superscript (`^`) and subscript (`~`) pair only
///   when no space, tab, or line break (` `, `\t`, `\n`, `\r`) sits between
///   their markers (excluding link destinations/titles).
/// - Overlapping pairs across any marker types resolve first-closing-wins, and
///   empty pairs are never formed.
///
/// Finally, LIFO nesting validation caps nesting depth at
/// [TextfLimits.maxNestingDepth] outside-in.
///
/// Code spans need no delimiter-stack pass: the tokenizer emits each as an
/// opener, one literal content token and a closer, so no other pair can sit
/// inside one or cross it.
class PairValidator {
  static const int _maxDepth = TextfLimits.maxNestingDepth;
  static const int _tripleLength = 3;
  static const int _doubleLength = 2;

  /// Table size for `openers_bottom` memo:
  /// - 0..5: `*` (3 length classes `origLength % 3` × 2 `canOpen` states)
  /// - 6..11: `_` (3 length classes `origLength % 3` × 2 `canOpen` states)
  /// - 12..16: exact-length extension markers (`~~`, `~`, `^`, `++`, `==`)
  static const int _openersBottomSize = 17;
  static const int _underscoreKeyOffset = 6;
  static const int _strikethroughKey = 12;
  static const int _subscriptKey = 13;
  static const int _superscriptKey = 14;
  static const int _underlineKey = 15;
  static const int _highlightKey = 16;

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

    _identifyCodePairs(tokens, pairs, allowNewlineCrossing: allowNewlineCrossing);

    return (tokens: tokens, pairs: _validateNesting(tokens, pairs));
  }

  // -------------------------------------------------------------------------
  // Pass 0: Unified delimiter-stack pairing for `*`, `_`, and extensions
  // -------------------------------------------------------------------------

  /// Returns the [FormatMarkerType] for an exact-length extension delimiter
  /// run, or `null` if the run is not a valid extension delimiter.
  static FormatMarkerType? _extensionMarkerType(int charCode, int length) {
    if (charCode == kTilde) {
      if (length == _doubleLength) return FormatMarkerType.strikethrough;
      if (length == 1) return FormatMarkerType.subscript;
      return null;
    }
    if (charCode == kCaret && length == 1) return FormatMarkerType.superscript;
    if (charCode == kPlus && length == _doubleLength) return FormatMarkerType.underline;
    if (charCode == kEquals && length == _doubleLength) return FormatMarkerType.highlight;
    return null;
  }

  static int _extensionBottomKey(FormatMarkerType type) => switch (type) {
    FormatMarkerType.strikethrough => _strikethroughKey,
    FormatMarkerType.subscript => _subscriptKey,
    FormatMarkerType.superscript => _superscriptKey,
    FormatMarkerType.underline => _underlineKey,
    FormatMarkerType.highlight => _highlightKey,
    FormatMarkerType.bold ||
    FormatMarkerType.italic ||
    FormatMarkerType.boldItalic ||
    FormatMarkerType.code => _strikethroughKey,
  };

  static List<TextfToken> _resolveDelimiterRuns(
    List<TextfToken> rawTokens,
    Map<int, int> pairs, {
    required bool allowNewlineCrossing,
  }) {
    final List<_DelimNode> delimNodes = [];
    bool hasAnyRun = false;
    bool hasScriptRun = false;

    for (int i = 0; i < rawTokens.length; i++) {
      final token = rawTokens[i];
      if (token is DelimiterRunToken) {
        hasAnyRun = true;
        final bool isEmph = token.charCode == kAsterisk || token.charCode == kUnderscore;
        final FormatMarkerType? extType = isEmph
            ? null
            : _extensionMarkerType(token.charCode, token.length);
        if (isEmph || extType != null) {
          if (extType == FormatMarkerType.superscript || extType == FormatMarkerType.subscript) {
            hasScriptRun = true;
          }
          final node = _DelimNode(rawIndex: i, run: token, extType: extType);
          if (delimNodes.isNotEmpty) {
            final prev = delimNodes.last..next = node;
            node.prev = prev;
          }
          delimNodes.add(node);
        }
      }
    }

    if (!hasAnyRun) return rawTokens;

    final List<_DelimPair> delimPairs = delimNodes.length >= _doubleLength
        ? _pairDelimiterRuns(
            rawTokens,
            delimNodes.first,
            allowNewlineCrossing: allowNewlineCrossing,
            hasScriptRun: hasScriptRun,
          )
        : const [];

    final resolved = <TextfToken>[];
    int delimIdx = 0;

    for (int i = 0; i < rawTokens.length; i++) {
      final token = rawTokens[i];
      if (token is DelimiterRunToken) {
        if (delimIdx < delimNodes.length && delimNodes[delimIdx].rawIndex == i) {
          _emitDelimNode(delimNodes[delimIdx], resolved);
          delimIdx++;
        } else {
          final String ch = String.fromCharCode(token.charCode);
          resolved.add(
            TextToken(ch * token.length, position: token.position, length: token.length),
          );
        }
      } else {
        resolved.add(token);
      }
    }

    for (final pair in delimPairs) {
      pairs[pair.openerTokenIndex] = pair.closerTokenIndex;
      pairs[pair.closerTokenIndex] = pair.openerTokenIndex;
    }

    return resolved;
  }

  /// Runs unified delimiter-stack pairing on the doubly-linked list of
  /// emphasis (`*`, `_`) and exact-length extension (`~~`, `~`, `^`, `++`, `==`)
  /// delimiter runs starting at [head].
  ///
  /// Consecutive emphasis pairs cut from the same opening run and the same
  /// closing run collapse into a single [_DelimPair] so they occupy one nesting
  /// level.
  static List<_DelimPair> _pairDelimiterRuns(
    List<TextfToken> rawTokens,
    _DelimNode head, {
    required bool allowNewlineCrossing,
    required bool hasScriptRun,
  }) {
    final List<int> regions = _buildBlockRegions(
      rawTokens,
      allowNewlineCrossing: allowNewlineCrossing,
    );
    final List<int>? scriptWsPrefix = hasScriptRun
        ? _buildScriptWhitespacePrefixSum(rawTokens)
        : null;
    // Stores the rawIndex lower bound per delimiter key class.
    // Using rawIndex instead of node pointers stays valid even if an intervening
    // node is removed by a later outer match.
    final openersBottom = List<int>.filled(_openersBottomSize, -1);
    final delimPairs = <_DelimPair>[];

    _DelimNode? closer = head;
    while (closer != null) {
      if (!closer.run.canClose) {
        closer = closer.next;
        continue;
      }

      final FormatMarkerType? closerExtType = closer.extType;
      final bool isScriptCloser =
          closerExtType == FormatMarkerType.superscript ||
          closerExtType == FormatMarkerType.subscript;
      final int closerChar = closer.run.charCode;
      final int closerOrigLen = closer.run.length;
      final bool closerCanOpen = closer.run.canOpen;

      final int bottomKey = closerExtType != null
          ? _extensionBottomKey(closerExtType)
          : (closerChar == kAsterisk ? 0 : _underscoreKeyOffset) +
                (closerOrigLen % _tripleLength) * _doubleLength +
                (closerCanOpen ? 1 : 0);
      final int bottomRawIndex = openersBottom[bottomKey];

      _DelimNode? opener = closer.prev;
      _DelimNode? matchedOpener;

      while (opener != null && opener.rawIndex > bottomRawIndex) {
        if (regions[closer.rawIndex] != regions[opener.rawIndex]) {
          break;
        }
        if (isScriptCloser &&
            scriptWsPrefix != null &&
            scriptWsPrefix[closer.rawIndex] > scriptWsPrefix[opener.rawIndex]) {
          break;
        }

        if (closerExtType != null) {
          if (opener.extType == closerExtType &&
              opener.run.canOpen &&
              closer.rawIndex > opener.rawIndex + 1) {
            matchedOpener = opener;
            break;
          }
        } else if (opener.extType == null &&
            opener.run.charCode == closerChar &&
            opener.run.canOpen &&
            closer.rawIndex > opener.rawIndex + 1) {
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
        if (closerExtType != null) {
          final int useDelims = closer.remaining;
          matchedOpener.remaining = 0;
          closer.remaining = 0;

          final pair = _DelimPair(
            openerNode: matchedOpener,
            closerNode: closer,
            count: useDelims,
            fixedType: closerExtType,
          );
          (matchedOpener.openedPairs ??= []).add(pair);
          (closer.closedPairs ??= []).add(pair);
          delimPairs.add(pair);
        } else {
          final int useDelims =
              matchedOpener.remaining >= _doubleLength && closer.remaining >= _doubleLength
              ? _doubleLength
              : 1;

          matchedOpener.remaining -= useDelims;
          closer.remaining -= useDelims;

          final _DelimPair? prevPair = closer.closedPairs?.lastOrNull;
          if (prevPair != null && identical(prevPair.openerNode, matchedOpener)) {
            prevPair.count += useDelims;
            if (useDelims == _doubleLength) {
              prevPair.hasBold = true;
            } else {
              prevPair.hasItalic = true;
            }
          } else {
            final pair = _DelimPair(
              openerNode: matchedOpener,
              closerNode: closer,
              count: useDelims,
              hasBold: useDelims == _doubleLength,
              hasItalic: useDelims == 1,
            );
            (matchedOpener.openedPairs ??= []).add(pair);
            (closer.closedPairs ??= []).add(pair);
            delimPairs.add(pair);
          }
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

    return delimPairs;
  }

  static void _removeNode(_DelimNode node) {
    final _DelimNode? prev = node.prev;
    final _DelimNode? next = node.next;
    if (prev != null) prev.next = next;
    if (next != null) next.prev = prev;
  }

  /// Emits tokens for a delimiter run in left-to-right source order:
  /// 1. Closed pairs (innermost first, consuming from the left of the run).
  /// 2. Any unused literal remainder characters.
  /// 3. Opened pairs (outermost first, consuming from the right of the run).
  static void _emitDelimNode(_DelimNode node, List<TextfToken> out) {
    final String ch = String.fromCharCode(node.run.charCode);
    int pos = node.run.position;

    final List<_DelimPair>? closed = node.closedPairs;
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

    final List<_DelimPair>? opened = node.openedPairs;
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

  // -------------------------------------------------------------------------
  // Pass 1: code span pairing (atomic opener/content/closer from tokenizer)
  // -------------------------------------------------------------------------

  static void _identifyCodePairs(
    List<TextfToken> tokens,
    Map<int, int> pairs, {
    bool allowNewlineCrossing = true,
  }) {
    List<int>? regions;
    int? openIndex;

    for (int i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (token is! FormatMarkerToken || token.markerType != FormatMarkerType.code) continue;

      if (openIndex != null && token.canClose) {
        regions ??= _buildBlockRegions(tokens, allowNewlineCrossing: allowNewlineCrossing);
        if (regions[i] != regions[openIndex]) {
          if (token.canOpen) openIndex = i;
          continue;
        }
        pairs[openIndex] = i;
        pairs[i] = openIndex;
        openIndex = null;
      } else if (token.canOpen) {
        openIndex = i;
      }
    }
  }

  /// Assigns a monotonically non-decreasing region ID to every token in
  /// [tokens]. Two markers can pair only when they share a region.
  ///
  /// When [allowNewlineCrossing] is false (the editor), every line terminator
  /// starts a new region. When true (`Textf`), a new region starts at every
  /// block boundary: blank lines (empty or spaces/tabs only), ATX heading
  /// starts and ends, and thematic breaks.
  static List<int> _buildBlockRegions(
    List<TextfToken> tokens, {
    required bool allowNewlineCrossing,
  }) {
    final result = List<int>.filled(tokens.length, 0);
    var region = 0;

    if (!allowNewlineCrossing) {
      for (var i = 0; i < tokens.length; i++) {
        final token = tokens[i];
        if (token is TextToken && (token.value.contains('\n') || token.value.contains('\r'))) {
          region++;
        }
        result[i] = region;
      }
      return result;
    }

    var inHeading = false;
    var blankLineCandidate = false;
    var prevWasCr = false;

    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      switch (token) {
        case HeadingToken():
          region++;
          inHeading = true;
          blankLineCandidate = false;
          prevWasCr = false;
          result[i] = region;

        case ThematicBreakToken():
          region++;
          inHeading = false;
          blankLineCandidate = false;
          prevWasCr = false;
          result[i] = region;
          region++;

        case TextToken(:final value):
          if (blankLineCandidate || inHeading || value.contains('\n') || value.contains('\r')) {
            final int len = value.length;
            for (var k = 0; k < len; k++) {
              final int c = value.codeUnitAt(k);
              if (c == kCarriageReturn) {
                if (inHeading) {
                  inHeading = false;
                  region++;
                } else if (blankLineCandidate) {
                  region++;
                }
                blankLineCandidate = true;
                prevWasCr = true;
              } else if (c == kNewline) {
                if (prevWasCr) {
                  prevWasCr = false;
                } else {
                  if (inHeading) {
                    inHeading = false;
                    region++;
                  } else if (blankLineCandidate) {
                    region++;
                  }
                  blankLineCandidate = true;
                }
              } else if (c == kSpace || c == kTab) {
                prevWasCr = false;
              } else {
                prevWasCr = false;
                blankLineCandidate = false;
              }
            }
          }
          result[i] = region;

        case HeadingSuffixToken():
        case DelimiterRunToken():
        case FormatMarkerToken():
        case LinkStartToken():
        case LinkSeparatorToken():
        case LinkEndToken():
        case PlaceholderToken():
        case EscapeMarkerToken():
          prevWasCr = false;
          blankLineCandidate = false;
          result[i] = region;
      }
    }

    return result;
  }

  /// Builds a prefix sum of disqualifying whitespace (` `, `\t`, `\n`, `\r`)
  /// across [tokens] for superscript (`^`) and subscript (`~`) pairing.
  ///
  /// Whitespace inside a valid link's destination/title token is excluded
  /// because it is never shown; whitespace inside link text or a code span's
  /// content token is counted.
  static List<int> _buildScriptWhitespacePrefixSum(List<TextfToken> tokens) {
    final result = List<int>.filled(tokens.length, 0);
    var count = 0;
    var i = 0;
    while (i < tokens.length) {
      final token = tokens[i];
      if (token is LinkStartToken) {
        final parsedLink = LinkValidator.validate(tokens, i);
        if (parsedLink != null) {
          result[i] = count;
          if (_hasScriptWhitespace(parsedLink.displayText)) {
            count++;
          }
          for (var k = 1; k < kLinkTokenCount; k++) {
            result[i + k] = count;
          }
          i += kLinkTokenCount;
          continue;
        }
      } else if (token is TextToken && _hasScriptWhitespace(token.value)) {
        count++;
      }
      result[i] = count;
      i++;
    }
    return result;
  }

  /// Returns true when [value] contains an ASCII space, tab, or line break
  /// (` `, `\t`, `\n`, `\r`). No-break space (U+00A0) is intentionally allowed.
  static bool _hasScriptWhitespace(String value) {
    for (var i = 0; i < value.length; i++) {
      final c = value.codeUnitAt(i);
      if (c == kSpace || c == kTab || c == kNewline || c == kCarriageReturn) {
        return true;
      }
    }
    return false;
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

/// A node in the unified delimiter stack representing one emphasis (`*`, `_`)
/// or exact-length extension (`~~`, `~`, `^`, `++`, `==`) [DelimiterRunToken]
/// in the raw token stream.
final class _DelimNode {
  new({required this.rawIndex, required this.run, this.extType}) : remaining = run.length;

  final int rawIndex;
  final DelimiterRunToken run;

  /// Non-null for exact-length extension runs (`~~`, `~`, `^`, `++`, `==`);
  /// null for `*` and `_` emphasis runs.
  final FormatMarkerType? extType;

  int remaining;

  _DelimNode? prev;
  _DelimNode? next;

  /// Pairs opened by this run, recorded inner-to-outer (emitted in reverse).
  List<_DelimPair>? openedPairs;

  /// Pairs closed by this run, recorded inner-to-outer (emitted in order).
  List<_DelimPair>? closedPairs;
}

/// One delimiter pair cut between a single opening run and a single closing run.
final class _DelimPair {
  new({
    required this.openerNode,
    required this.closerNode,
    required this.count,
    this.hasBold = false,
    this.hasItalic = false,
    this.fixedType,
  });

  final _DelimNode openerNode;
  final _DelimNode closerNode;
  final FormatMarkerType? fixedType;
  int count;
  bool hasBold;
  bool hasItalic;

  int openerTokenIndex = -1;
  int closerTokenIndex = -1;

  FormatMarkerType get markerType {
    final fixed = fixedType;
    if (fixed != null) return fixed;
    if (hasBold && hasItalic) return FormatMarkerType.boldItalic;
    if (hasBold) return FormatMarkerType.bold;
    return FormatMarkerType.italic;
  }
}
