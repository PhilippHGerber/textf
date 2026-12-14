// ignore_for_file: no-magic-number

/// Backslash escapes per CommonMark §2.4: a backslash before any ASCII
/// punctuation character disappears and the character is literal. Before any
/// other character, and inside code spans, the backslash stays literal.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/default_styles.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/textf.dart';

import '../../widgets/pump_textf_widget.dart';

/// All 32 ASCII punctuation characters defined by CommonMark §2.4.
const String _asciiPunctuation = r'''!"#$%&'()*+,-./:;<=>?@[\]^_`{|}~''';

/// Renders [spans] as compact markup so formatting and plain text can be
/// checked without coupling to span boundaries.
String _describe(List<InlineSpan> spans) {
  final buffer = StringBuffer();
  String? openTag;
  void close() {
    if (openTag != null) buffer.write('</$openTag>');
    openTag = null;
  }

  void visit(InlineSpan span) {
    switch (span) {
      case TextSpan(:final text, :final style, :final children):
        if (text != null && text.isNotEmpty) {
          final String? tag = style?.fontFamily == DefaultStyles.defaultCodeFontFamily
              ? 'code'
              : style?.fontStyle == FontStyle.italic
              ? 'em'
              : style?.fontWeight == FontWeight.bold
              ? 'strong'
              : null;
          if (tag != openTag) {
            close();
            if (tag != null) buffer.write('<$tag>');
            openTag = tag;
          }
          buffer.write(text);
        }
        children?.forEach(visit);
      case WidgetSpan(child: final HoverableLinkSpan link):
      case WidgetSpan(child: Semantics(child: final HoverableLinkSpan link)):
        close();
        buffer.write('<a href="${link.url}">');
        final plain = link.initialPlainText;
        if (plain != null) {
          buffer.write(plain);
        } else {
          link.initialChildrenSpans.forEach(visit);
          close();
        }
        buffer.write('</a>');
      case WidgetSpan():
        close();
        buffer.write('<widget/>');
    }
  }

  spans.forEach(visit);
  close();
  return buffer.toString();
}

Future<String> _renderTextf(WidgetTester tester, String input) async {
  Textf.clearCache();
  await tester.pumpWidget(
    neutralTestApp(
      child: Textf(input, style: const TextStyle(fontSize: 14)),
    ),
  );
  final textWidget = tester.widget<Text>(find.byType(Text).first);
  final InlineSpan? span = textWidget.textSpan;
  expect(span, isNotNull);
  return _describe(span == null ? const [] : [span]);
}

void main() {
  group('CommonMark §2.4 Backslash escapes', () {
    testWidgets('Example 12: every ASCII punctuation character is escapable', (tester) async {
      final escaped = _asciiPunctuation.split('').map((c) => '\\$c').join();
      expect(await _renderTextf(tester, escaped), _asciiPunctuation);
      expect(escaped.stripFormatting(), _asciiPunctuation);
    });

    testWidgets('Example 13: backslash before non-ASCII-punctuation stays literal', (tester) async {
      const input = '\\\t\\A\\a\\ \\3\\φ\\«';
      expect(await _renderTextf(tester, input), input);
      expect(input.stripFormatting(), input);
    });

    testWidgets('Example 14: escaped constructs render as literal text', (tester) async {
      const cases = {
        r'\*not emphasized*': '*not emphasized*',
        r'\<br/> not a tag': '<br/> not a tag',
        r'\[not a link](/foo)': '[not a link](/foo)',
        r'\`not code`': '`not code`',
        r'1\. not a list': '1. not a list',
        r'\* not a list': '* not a list',
        r'\# not a heading': '# not a heading',
        r'\[foo]: /url "not a reference"': '[foo]: /url "not a reference"',
        r'\&ouml; not a character entity': '&ouml; not a character entity',
      };

      for (final MapEntry(key: input, value: expected) in cases.entries) {
        expect(await _renderTextf(tester, input), expected, reason: input);
        expect(input.stripFormatting(), expected, reason: input);
      }
    });

    testWidgets('Example 15: escaped backslash before emphasis allows emphasis', (tester) async {
      const input = r'\\*emphasis*';
      expect(await _renderTextf(tester, input), r'\<em>emphasis</em>');
      expect(input.stripFormatting(), r'\emphasis');
    });

    testWidgets('Example 17: backslashes inside code spans stay literal', (tester) async {
      const input = r'`` \[\` ``';
      expect(await _renderTextf(tester, input), r'<code>\[\`</code>');
      expect(input.stripFormatting(), r'\[\`');
    });

    testWidgets('ticket examples: punctuation, non-punctuation, Windows paths', (tester) async {
      const cases = {
        r'1\.': '1.',
        r'a \| b': 'a | b',
        r'\"x\"': '"x"',
        r'\d': r'\d',
        r'C:\.config': 'C:.config',
        r'C:\\.config': r'C:\.config',
      };

      for (final MapEntry(key: input, value: expected) in cases.entries) {
        expect(await _renderTextf(tester, input), expected, reason: input);
        expect(input.stripFormatting(), expected, reason: input);
      }
    });

    testWidgets('backslash before line break stays literal (hard line break out of scope)', (
      tester,
    ) async {
      const input = 'foo\\\nbar';
      expect(await _renderTextf(tester, input), 'foo\\\nbar');
      expect(input.stripFormatting(), 'foo\\\nbar');
    });

    testWidgets('link text escapes all ASCII punctuation and keeps non-punctuation', (
      tester,
    ) async {
      const input = r'[1\. a \| b \"x\" \d](https://example.com)';
      expect(
        await _renderTextf(tester, input),
        r'<a href="https://example.com">1. a | b "x" \d</a>',
      );
      expect(input.stripFormatting(), r'1. a | b "x" \d');
    });

    testWidgets('formatted link text escapes all ASCII punctuation', (tester) async {
      const input = r'[**1\.** a \| b](https://example.com)';
      expect(
        await _renderTextf(tester, input),
        '<a href="https://example.com"><strong>1.</strong> a | b</a>',
      );
      expect(input.stripFormatting(), '1. a | b');
    });
  });
}
