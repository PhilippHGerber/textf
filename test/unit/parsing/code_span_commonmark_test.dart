// ignore_for_file: no-magic-number, avoid-late-keyword

/// Code spans per CommonMark §6.1 (issue #18): a backtick run opens a code
/// span that closes at the next run of the same length, and its content is
/// literal.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/default_styles.dart';
import 'package:textf/src/parsing/textf_parser.dart';
import 'package:textf/src/styling/textf_style_resolver.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/textf.dart';

import '../../widgets/pump_textf_widget.dart';

const double _baseFontSize = 14;

/// Renders [spans] as compact markup: code as `<code>`, links as `<a href>`,
/// italic text as `<em>`, enlarged (heading) text as `<h>`, rules as `<hr>`.
/// Adjacent runs of the same markup merge, so the result does not depend on
/// how text is split into spans.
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
              : (style?.fontSize ?? _baseFontSize) != _baseFontSize
              ? 'h'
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
        buffer.write('<hr>');
      default:
        buffer.write('<?>');
    }
  }

  spans.forEach(visit);
  close();
  return buffer.toString();
}

/// Renders the editor's [span] tree as markup: dimmed markers in `{}`, code
/// in `<code>`, everything else as is. Adjacent runs of the same kind merge.
String _describeEditor(TextSpan span) {
  final buffer = StringBuffer();
  String? openKind;
  void close() {
    if (openKind == 'code') buffer.write('</code>');
    if (openKind == 'marker') buffer.write('}');
    openKind = null;
  }

  void visit(InlineSpan child) {
    if (child is! TextSpan) return;
    final text = child.text;
    if (text != null && text.isNotEmpty) {
      final style = child.style;
      final color = style?.color;
      final kind = (color != null && color.a < 1)
          ? 'marker'
          : style?.fontFamily == DefaultStyles.defaultCodeFontFamily
          ? 'code'
          : 'plain';
      if (kind != openKind) {
        close();
        if (kind == 'code') buffer.write('<code>');
        if (kind == 'marker') buffer.write('{');
        openKind = kind;
      }
      buffer.write(text);
    }
    child.children?.forEach(visit);
  }

  visit(span);
  close();
  return buffer.toString();
}

Future<TextSpan> _buildEditor(WidgetTester tester, String text) async {
  final controller = TextfEditingController(text: text);
  addTearDown(controller.dispose);
  late TextSpan result;
  await tester.pumpWidget(
    neutralTestApp(
      child: Builder(
        builder: (context) {
          result = controller.buildTextSpan(context: context, withComposing: false);
          return const SizedBox();
        },
      ),
    ),
  );
  return result;
}

void main() {
  final resolver = TextfStyleResolver(options: null);

  setUp(TextfParser.clearCache);

  String render(String text) => _describe(
    TextfParser().parse(text, const TextStyle(fontSize: _baseFontSize), resolver),
  );

  group('Textf code spans (CommonMark §6.1)', () {
    test('spec 341: a run closes only at a run of the same length', () {
      expect(render('``foo`bar``'), '<code>foo`bar</code>');
    });

    test('backslash escapes do not work inside a code span', () {
      expect(render(r'`\*`'), r'<code>\*</code>');
      expect(render(r'`foo\`bar`'), r'<code>foo\</code>bar`'); // spec 340
    });

    test('markers, links and placeholders inside a code span are literal', () {
      expect(render('`[a](u)`'), '<code>[a](u)</code>');
      expect(render('*foo`*`'), '*foo<code>*</code>'); // spec 343
      final spans = TextfParser().parse(
        '`{icon}`',
        const TextStyle(fontSize: _baseFontSize),
        resolver,
        placeholders: {'icon': const TextSpan(text: 'ICON')},
      );
      expect(_describe(spans), '<code>{icon}</code>');
    });

    test('one space is stripped from each side when both are present', () {
      expect(render('`foo`'), '<code>foo</code>'); // spec 330
      expect(render('`` foo ` bar ``'), '<code>foo ` bar</code>'); // spec 331
      expect(render('` `` `'), '<code>``</code>'); // spec 332
      expect(render('`  ``  `'), '<code> `` </code>'); // spec 333
      expect(render('` a`'), '<code> a</code>'); // spec 334
      expect(render('` b `'), '<code> b </code>'); // spec 335
      expect(render('` `\n`  `'), '<code> </code>\n<code>  </code>'); // spec 336
      expect(render('` foo `` bar `'), '<code>foo `` bar</code>'); // spec 342
    });

    test('line endings become spaces', () {
      expect(render('``\nfoo\nbar  \nbaz\n``'), '<code>foo bar   baz</code>'); // spec 337
      expect(render('``\nfoo \n``'), '<code>foo </code>'); // spec 338
      expect(render('`foo   bar \nbaz`'), '<code>foo   bar  baz</code>'); // spec 339
      expect(render('`a\r\nb\rc`'), '<code>a b c</code>');
    });

    test('an escaped first backtick leaves a run one shorter', () {
      expect(render(r'\``foo`'), '`<code>foo</code>');
      expect(render(r'\``foo``'), '``foo``');
      expect(render(r'[\``a](u)`'), '[`<code>a](u)</code>');
      expect(render(r'[a \`](/u)`'), '<a href="/u">a `</a>`');
    });

    test('a run without a closer is literal text, all of it', () {
      expect(render('```foo``'), '```foo``'); // spec 349
      expect(render('`foo'), '`foo'); // spec 350
      expect(render('`foo``bar``'), '`foo<code>bar</code>'); // spec 351
      expect(render('``a`'), '``a`');
    });

    test('code spans bind more tightly than link brackets', () {
      expect(render('[foo`](/uri)`'), '[foo<code>](/uri)</code>'); // spec 527
      expect(render('[not a `link](/foo`)'), '[not a <code>link](/foo</code>)'); // spec 344
      expect(render('`<https://foo.bar.`baz>`'), '<code><https://foo.bar.</code>baz>`'); // spec 347
    });

    test('a code span never crosses a heading or thematic-break line', () {
      expect(render('`a\n# b`'), '`a\n<h>b`</h>');
      expect(render('# `a\nb`'), '<h>`a\n</h>b`');
      expect(render('`a\n***\nb`'), '`a\n<hr>\nb`');
      expect(render('`a\r\n# b` `c`'), '`a\r\n<h>b</h><code> </code><h>c`</h>');
      expect(render('# `a` b\n`c\nd`'), '<code>a</code><h> b\n</h><code>c d</code>');
    });

    test('a code span on a heading line stays on it', () {
      expect(render('# a `b` c'), '<h>a </h><code>b</code><h> c</h>');
    });

    test('a code span inside link text stays inside the link', () {
      expect(render('[`a` b](/u)'), '<a href="/u"><code>a</code> b</a>');
      expect(render('[`a]` b](/u)'), '<a href="/u"><code>a]</code> b</a>');
      expect(render('[a](/u`)`'), '<a href="/u`">a</a>`');
    });
  });

  group('stripFormatting code spans (CommonMark §6.1)', () {
    test('keeps the displayed content of a code span', () {
      expect('`` a`b ``'.stripFormatting(), 'a`b');
      expect(r'`\*` and `**x**`'.stripFormatting(), r'\* and **x**');
      expect('`a\nb`'.stripFormatting(), 'a b');
    });
  });

  group('TextfEditingController code spans (CommonMark §6.1)', () {
    final cases = <String, String>{
      '``foo`bar``': '{``}<code>foo`bar</code>{``}',
      '`` foo ` bar ``': '{``}<code> foo ` bar </code>{``}',
      r'`\*`': r'{`}<code>\*</code>{`}',
      '`[a](u)`': '{`}<code>[a](u)</code>{`}',
      '[foo`](/uri)`': '[foo{`}<code>](/uri)</code>{`}',
      '*foo`*`': '*foo{`}<code>*</code>{`}',
      '`foo``bar``': '`foo{``}<code>bar</code>{``}',
      '`{icon}`': '{`}<code>{icon}</code>{`}',
      r'\``foo`': r'{\}`{`}<code>foo</code>{`}',
      // The editor never pairs markers across a newline.
      '`a\nb`': '`a\nb`',
      '`a\nb` `c`': '`a\nb{`}<code> </code>{`}c`',
    };

    for (final MapEntry(key: input, value: expected) in cases.entries) {
      testWidgets('shows the source of ${input.replaceAll('\n', r'\n')}', (tester) async {
        final span = await _buildEditor(tester, input);

        expect(_describeEditor(span), expected);
        expect(cursorSlots([span]), input.length);
      });
    }
  });
}
