import '../../core/constants.dart';

const int _kEscapePairLength = 2;

/// Extracts the unescaped link destination from the raw content between `(` and
/// `)` of a validated CommonMark §6.3 inline link.
///
/// Strips optional surrounding whitespace, removes `<...>` delimiters when
/// present, drops any optional link title, and unescapes backslash-escaped
/// ASCII punctuation (`\` before any ASCII punctuation character). Does not
/// percent-encode or decode HTML entities.
String extractLinkDestination(String rawTarget) {
  final int length = rawTarget.length;
  int pos = 0;

  while (pos < length && _isLinkWhitespace(rawTarget.codeUnitAt(pos))) {
    pos++;
  }
  if (pos >= length) return '';

  final int start;
  int end;
  bool hasEscape = false;

  if (rawTarget.codeUnitAt(pos) == kLessThan) {
    pos++;
    start = pos;
    while (pos < length) {
      final int c = rawTarget.codeUnitAt(pos);
      if (c == kGreaterThan) break;
      if (c == kEscape && pos + 1 < length && isAsciiPunctuation(rawTarget.codeUnitAt(pos + 1))) {
        hasEscape = true;
        pos += _kEscapePairLength;
        continue;
      }
      pos++;
    }
    end = pos;
  } else {
    start = pos;
    while (pos < length) {
      final int c = rawTarget.codeUnitAt(pos);
      if (_isLinkWhitespace(c)) break;
      if (c == kEscape && pos + 1 < length && isAsciiPunctuation(rawTarget.codeUnitAt(pos + 1))) {
        hasEscape = true;
        pos += _kEscapePairLength;
        continue;
      }
      pos++;
    }
    end = pos;
  }

  if (!hasEscape) {
    // ignore: avoid-substring
    return rawTarget.substring(start, end);
  }

  final buffer = StringBuffer();
  int i = start;
  while (i < end) {
    final int c = rawTarget.codeUnitAt(i);
    if (c == kEscape && i + 1 < end && isAsciiPunctuation(rawTarget.codeUnitAt(i + 1))) {
      buffer.writeCharCode(rawTarget.codeUnitAt(i + 1));
      i += _kEscapePairLength;
    } else {
      buffer.writeCharCode(c);
      i++;
    }
  }

  return buffer.toString();
}

bool _isLinkWhitespace(int c) => c == kSpace || c == kTab || c == kNewline || c == kCarriageReturn;

/// Normalizes a link URL so that it is launchable.
///
/// Trims surrounding whitespace, then keeps URLs that already carry a scheme
/// (`https:`, `mailto:`, `tel:`, `file:`, custom schemes), `#` anchors, `/`
/// paths, `.` / `..`, `./` / `../` relative paths and `?` query links
/// unchanged. Anything else is treated as a web address and gets `https://`
/// prepended. Blank input normalizes to the empty string.
String normalizeUrl(String url) {
  final String trimmed = url.trim();

  if (trimmed.isEmpty) return trimmed;
  if (_hasScheme(trimmed)) return trimmed;
  if (trimmed == '.' ||
      trimmed == '..' ||
      trimmed.startsWith('#') ||
      trimmed.startsWith('/') ||
      trimmed.startsWith('./') ||
      trimmed.startsWith('../') ||
      trimmed.startsWith('?')) {
    return trimmed;
  }

  return 'https://$trimmed';
}

/// Whether [url] starts with a URI scheme: a colon that appears before any
/// `/`, `?` or `#` (so `google.com/foo:bar` has none, `mailto:user` has one).
bool _hasScheme(String url) {
  final int colonIndex = url.indexOf(':');
  if (colonIndex == -1) return false;

  for (final String delimiter in const ['/', '?', '#']) {
    final int delimiterIndex = url.indexOf(delimiter);
    if (delimiterIndex != -1 && colonIndex > delimiterIndex) return false;
  }

  return true;
}
