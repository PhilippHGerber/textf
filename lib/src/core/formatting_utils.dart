import '../models/textf_token.dart';
import '../parsing/components/link_validator.dart';
import 'constants.dart';
import 'textf_token_cache.dart';

/// Utility functions for text formatting operations.
class FormattingUtils {
  /// Checks if text contains any potential formatting characters.
  ///
  /// This is an optimization to quickly determine if text needs
  /// further parsing for formatting.
  ///
  /// This includes all characters that might trigger special formatting:
  /// asterisks, underscores, tildes, backticks, escapes, and the *start* characters
  /// for links ([) and placeholders ({).
  ///
  /// Closing characters (], ), }) are NOT included because they are only
  /// significant if preceded by their opening counterparts.
  static bool hasFormatting(String text) {
    for (int i = 0; i < text.length; i++) {
      final int char = text.codeUnitAt(i);
      if (char == kAsterisk ||
          char == kUnderscore ||
          char == kTilde ||
          char == kBacktick ||
          char == kEquals ||
          char == kCaret ||
          char == kPlus ||
          char == kEscape ||
          char == kOpenBracket ||
          char == kOpenBrace ||
          char == kHash ||
          // `-` only ever matters as a thematic-break marker (`---`), but that
          // is enough to force the tokenizer path so a bare rule is recognized.
          char == kDash) {
        return true;
      }
    }
    return false;
  }

  /// Checks if text contains formatting marker characters only.
  ///
  /// This specifically checks for characters that indicate text styling
  /// (bold, italic, strikethrough, code) but not structural elements like links
  /// or placeholders.
  /// Use this when checking for formatting within link text or other contexts
  /// where link/placeholder syntax itself should be treated as literal text.
  static bool hasFormattingMarkers(String text) {
    for (int i = 0; i < text.length; i++) {
      final int char = text.codeUnitAt(i);
      if (char == kAsterisk || // *
          char == kUnderscore || // _
          char == kTilde || // ~
          char == kBacktick || // `
          char == kEquals || // =
          char == kCaret || // ^
          char == kPlus || // +
          char == kEscape) {
        // \
        return true;
      }
    }
    return false;
  }

  /// The displayed text of a code span whose source content is [content]
  /// (CommonMark §6.1).
  ///
  /// Line endings (`\r\n`, `\r`, `\n`) become spaces. Then one space is
  /// stripped from each end when both ends are spaces and the content is not
  /// all spaces. The editing controller shows the source instead.
  static String codeSpanDisplayText(String content) {
    final String spaced = content.contains('\r') || content.contains('\n')
        ? content.replaceAll('\r\n', ' ').replaceAll('\r', ' ').replaceAll('\n', ' ')
        : content;
    final int last = spaced.length - 1;
    if (last < 1 || spaced.codeUnitAt(0) != kSpace || spaced.codeUnitAt(last) != kSpace) {
      return spaced;
    }
    for (int i = 1; i < last; i++) {
      if (spaced.codeUnitAt(i) != kSpace) {
        // ignore: avoid-substring, both ends are single-code-unit spaces
        return spaced.substring(1, last);
      }
    }

    return spaced;
  }

  /// Strips all valid textf formatting markers from the string, returning plain text.
  ///
  /// This method safely removes paired markers (e.g., `**`, `~~`), extracts the
  /// display text from links (`[text](url)` -> `text`), and removes escape
  /// backslashes. Unpaired markers (e.g., `2 * 3`) and widget placeholders
  /// (e.g., `{icon}`) are left untouched.
  ///
  /// Uses the shared LRU cache so repeated calls do not trigger expensive re-tokenization.
  static String stripFormatting(String text) => _strip(text, asLinkText: false);

  /// Strips [text], tokenized as link text (inline content only) when
  /// [asLinkText] is set.
  static String _strip(String text, {required bool asLinkText}) {
    if (!hasFormatting(text)) return text;

    // Fetch tokens and pairing results from the shared LRU parser cache.
    final cacheResult = TextfTokenCache.getTokensAndPairs(text, asLinkText: asLinkText);
    final tokens = cacheResult.tokens;
    final validPairs = cacheResult.validPairs;

    final buffer = StringBuffer();
    int i = 0;

    while (i < tokens.length) {
      final token = tokens[i];

      if (token is TextToken) {
        buffer.write(token.value);
        i++;
      } else if (token is FormatMarkerToken) {
        final int? matchingIndex = validPairs[i];
        if (matchingIndex != null) {
          if (token.markerType == FormatMarkerType.code && matchingIndex > i) {
            // A code span's content is one TextToken right after its opener.
            final TextfToken content = tokens[i + 1];
            if (content is TextToken) buffer.write(codeSpanDisplayText(content.value));
            i = matchingIndex + 1;
            continue;
          }
          // It's a valid paired marker, skip it completely
          i++;
        } else {
          // Unpaired marker, treat as literal plain text
          buffer.write(token.value);
          i++;
        }
      } else if (token is LinkStartToken) {
        final parsedLink = LinkValidator.validate(tokens, i);
        if (parsedLink != null) {
          // Extract the link text and recursively strip any nested formatting
          buffer.write(_strip(parsedLink.displayText, asLinkText: true));
          i += kLinkTokenCount; // Skip the entire link token structure
        } else {
          // Broken link syntax, write literal bracket
          buffer.write('[');
          i++;
        }
      } else if (token is LinkSeparatorToken) {
        buffer.write('](');
        i++;
      } else if (token is LinkEndToken) {
        buffer.write(')');
        i++;
      } else if (token is PlaceholderToken) {
        buffer.write('{${token.key}}');
        i++;
      } else if (token is HeadingToken) {
        // Heading markers ('#' run) are stripped; the line's text content is
        // emitted by the following TextTokens.
        i++;
      } else if (token is HeadingSuffixToken) {
        // Trailing region (closing '#' run + surrounding whitespace) is a
        // consumed marker and is stripped along with the opening run.
        i++;
      } else if (token is ThematicBreakToken) {
        // A thematic break is a whole-line marker with no textual content, so
        // it strips away entirely (like heading markers do).
        i++;
      } else if (token is EscapeMarkerToken) {
        // Skip the backslash itself. The escaped character is always the
        // next token (TextToken), which will be written in the next iteration.
        i++;
      }
    }

    return buffer.toString();
  }
}
