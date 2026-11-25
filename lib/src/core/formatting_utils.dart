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
        if (validPairs.containsKey(i)) {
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
