import 'package:flutter/widgets.dart';

import '../core/constants.dart';
import '../styling/textf_style_resolver.dart';

/// Shared ATX-heading line logic for the read path (`TextfParser`'s parse run) and the edit
/// path (the span builder's build state).
///
/// Both pipelines consume the identical token stream and must end a heading
/// region the same way, so the begin/end/append logic lives here once — the two
/// pipelines cannot drift. Hosts provide the small set of state hooks below.
mixin HeadingRegion {
  /// Width in code units of a `\r\n` terminator.
  static const int _crLfLength = 2;

  TextStyle? _headingStyle;

  /// The active heading style while inside a heading line, else `null`.
  TextStyle? get headingStyle => _headingStyle;

  /// The base (non-heading) text style.
  TextStyle get baseStyle;

  /// Resolver used for heading styles.
  TextfStyleResolver get headingResolver;

  /// The host's text accumulation buffer.
  StringBuffer get textBuffer;

  /// Flushes [textBuffer] into the host's span list with the current style.
  void flushText();

  /// Begins a heading region for [level]. Subsequent content uses the resolved
  /// heading style as its root until [endHeading] is called.
  void beginHeading(int level) {
    _headingStyle = headingResolver.resolveHeadingStyle(level, baseStyle);
  }

  /// Ends the active heading region.
  ///
  /// Because inline formatting never crosses a block boundary, no inline pair
  /// can be open when a heading ends.
  void endHeading() {
    _headingStyle = null;
  }

  /// Appends [value] to [textBuffer], terminating an active heading at the
  /// first line terminator — `\n`, a lone `\r`, or `\r\n` (the terminator and
  /// preceding text keep the heading style; anything after resumes the base
  /// style). Every character — including the terminator — is still emitted
  /// exactly once via [flushText], preserving the 1:1 invariant.
  void appendText(String value) {
    if (_headingStyle == null) {
      textBuffer.write(value);
      return;
    }
    final int terminatorStart = _lineTerminatorStart(value);
    if (terminatorStart < 0) {
      textBuffer.write(value);
      return;
    }
    // `\r\n` is a single terminator; a lone `\r` or `\n` is one code unit. All
    // three cases are single BMP code units (or a pair of them), never half of
    // a surrogate pair, so these substrings never bisect an emoji.
    final bool isCrLf =
        value.codeUnitAt(terminatorStart) == kCarriageReturn &&
        terminatorStart + 1 < value.length &&
        value.codeUnitAt(terminatorStart + 1) == kNewline;
    final int terminatorEnd = terminatorStart + (isCrLf ? _crLfLength : 1);
    // ignore: avoid-substring
    textBuffer.write(value.substring(0, terminatorEnd));
    flushText();
    endHeading();
    if (terminatorEnd < value.length) {
      // ignore: avoid-substring
      appendText(value.substring(terminatorEnd));
    }
  }

  /// Index of the first `\n` or `\r` in [value], or -1 if neither is present.
  int _lineTerminatorStart(String value) {
    final int nl = value.indexOf('\n');
    final int cr = value.indexOf('\r');
    if (nl < 0) return cr;
    if (cr < 0) return nl;
    return nl < cr ? nl : cr;
  }
}
