// ignore_for_file: no-magic-number, avoid-late-keyword

/// Link text per CommonMark §6.3 (issue #17): a link never contains another
/// link, a heading or a thematic break.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/parsing/textf_parser.dart';
import 'package:textf/src/styling/textf_style_resolver.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/textf.dart';

import '../../widgets/pump_textf_widget.dart';

const double _baseFontSize = 14;

/// The neutral default link color.
const Color _linkColor = Color(0xFF1A73E8);

/// Renders [spans] as a compact markup string: links as `<a href>`, rules as
/// `<hr>`, enlarged (heading) text as `<h>`, italic text as `<em>`.
String _describe(List<InlineSpan> spans) {
  final buffer = StringBuffer();
  void visit(InlineSpan span) {
    switch (span) {
      case TextSpan(:final text, :final style, :final children):
        if (text != null) {
          String out = text;
          if (style?.fontStyle == FontStyle.italic) out = '<em>$out</em>';
          if ((style?.fontSize ?? _baseFontSize) != _baseFontSize) out = '<h>$out</h>';
          buffer.write(out);
        }
        children?.forEach(visit);
      case WidgetSpan(child: final HoverableLinkSpan link):
        buffer.write('<a href="${link.url}">');
        final plain = link.initialPlainText;
        if (plain != null) {
          buffer.write(plain);
        } else {
          link.initialChildrenSpans.forEach(visit);
        }
        buffer.write('</a>');
      case WidgetSpan():
        buffer.write('<hr>');
      default:
        buffer.write('<?>');
    }
  }

  spans.forEach(visit);
  return buffer.toString();
}

/// Renders the editor's [span] tree as markup: link-colored text as `<a>`,
/// dimmed markers in `{}`, everything else as is. Adjacent runs of the same
/// kind merge, so the result does not depend on how text is split into spans.
String _describeEditor(TextSpan span) {
  final buffer = StringBuffer();
  String? openKind;
  void close() {
    if (openKind == 'link') buffer.write('</a>');
    if (openKind == 'marker') buffer.write('}');
    openKind = null;
  }

  void visit(InlineSpan child) {
    if (child is! TextSpan) return;
    final text = child.text;
    if (text != null && text.isNotEmpty) {
      final color = child.style?.color;
      final kind = color == _linkColor
          ? 'link'
          : (color != null && color.a < 1)
          ? 'marker'
          : 'plain';
      if (kind != openKind) {
        close();
        if (kind == 'link') buffer.write('<a>');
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

  group('Textf link text (CommonMark §6.3)', () {
    test('spec 520: the innermost link wins', () {
      expect(
        render('[foo [bar](/uri)](/uri)'),
        '[foo <a href="/uri">bar</a>](/uri)',
      );
    });

    test('spec 521: the innermost link wins at any depth', () {
      expect(
        render('[foo *[bar [baz](/uri)](/uri)*](/uri)'),
        '[foo <em>[bar </em><a href="/uri">baz</a><em>](/uri)</em>](/uri)',
      );
    });

    test('an inner link wins even when its URL ends after the outer link would', () {
      expect(render('[a [b](/c](d))'), '[a <a href="/c](d)">b</a>');
      expect(render(r'[a [b](/c\)](d))'), '[a <a href="/c)](d)">b</a>');
    });

    test('an inner URL that never closes leaves the outer link', () {
      expect(render('[a [b](c](/u)'), '<a href="/u">a [b](c</a>');
      expect(render(r'[a [b](c](/u) \)'), '<a href="/u">a [b](c</a> )');
    });

    test('backticks in an inner URL are URL characters', () {
      expect(render('[a [b](/c`)` d](/u)'), '[a <a href="/c`">b</a>` d](/u)');
    });

    test('balanced brackets that form no link stay inside the link text', () {
      expect(render('[a [b] c](/u)'), '<a href="/u">a [b] c</a>');
    });

    test('an escaped bracket before a paren is not an inner link', () {
      expect(render(r'[a \](b) c](/u)'), '<a href="/u">a ](b) c</a>');
    });

    test('inputs that already match CommonMark are unchanged', () {
      expect(render('*[foo*](/uri)'), '*<a href="/uri">foo*</a>');
      expect(render('[foo *bar](/baz*)'), '<a href="/baz*">foo *bar</a>');
      expect(render('[**a](/u)**'), '<a href="/u">**a</a>**');
      expect(render('[a\nb](/u)'), '<a href="/u">a\nb</a>');
      expect(render('[link with **bold**](/u)'), '<a href="/u">link with bold</a>');
    });

    test('a heading marker at the start of link text is literal', () {
      expect(render('[# a](/u)'), '<a href="/u"># a</a>');
      expect(render('[# **a** #](/u)'), '<a href="/u"># a #</a>');
    });

    test('a thematic break at the start of link text is literal', () {
      expect(render('[---](/u)'), '<a href="/u">---</a>');
    });

    test('a heading line inside link text rejects the link', () {
      expect(render('[a\n# b](/u)'), '[a\n<h>b](/u)</h>');
      expect(render('[a\r\n  # b](/u)'), '[a\r\n<h>b](/u)</h>');
      expect(render('[a\\\n# b](/u)'), '[a\\\n<h>b](/u)</h>');
    });

    test('a thematic break line inside link text rejects the link', () {
      expect(render('[a\n***\nb](/u)'), '[a\n<hr>\nb](/u)');
      expect(render('[a\r- - -\rb](/u)'), '[a\r<hr>\rb](/u)');
    });

    test('a line that is no block construct keeps the link', () {
      expect(render('[a\n---](/u)'), '<a href="/u">a\n---</a>');
      expect(render('[a\n#b](/u)'), '<a href="/u">a\n#b</a>');
      expect(render('[a\n    # b](/u)'), '<a href="/u">a\n    # b</a>');
    });

    test('a bracket opened on a heading line cannot cross the line terminator', () {
      expect(render('# [a\nb](/u)'), '<h>[a\n</h>b](/u)');
      expect(render('# [a](/u)\n[b](/v)'), '<a href="/u">a</a><h>\n</h><a href="/v">b</a>');
      expect(render('plain [x](/y)\n# [a\nb](/u)'), 'plain <a href="/y">x</a>\n<h>[a\n</h>b](/u)');
    });

    test('brackets inside code spans and escaped closing brackets do not pair', () {
      expect(render('[a `[b](/u)` c](/v)'), '<a href="/v">a [b](/u) c</a>');
      expect(render('`[` [a](/u)'), '[ <a href="/u">a</a>');
      expect(render(r'[a \] b](/u)'), '<a href="/u">a ] b</a>');
    });

    test('nested inner link whose target ends past outer bracket (valid vs invalid)', () {
      expect(render('[a [b](/c](d))'), '[a <a href="/c](d)">b</a>');
      expect(render('[a [b](/c](/d) e](/v)'), '<a href="/d">a [b](/c</a> e](/v)');
    });

    test('backticks inside a valid link target do not swallow later links', () {
      expect(
        render('[a](http://x/`) [b](/u) `'),
        '<a href="http://x/`">a</a> <a href="/u">b</a> `',
      );
      expect(render('[a](</u`>) [b](/v) `'), '<a href="/u`">a</a> <a href="/v">b</a> `');
      expect(render('[a](/u "`") [b](/v) `'), '<a href="/u">a</a> <a href="/v">b</a> `');
    });

    test('backticks inside a rejected outer link target open a code span', () {
      expect(
        render('[a [b](/u)](http://x/`) [c](/v) `'),
        '[a <a href="/u">b</a>](http://x/) [c](/v) ',
      );
    });

    test('a bracket before a blank line, heading, or thematic break fails across terminators', () {
      // Blank line
      expect(render('[a\n\nb](u)'), '[a\n\nb](u)');
      expect(render('[a\r\rb](u)'), '[a\r\rb](u)');
      expect(render('[a\r\n\r\nb](u)'), '[a\r\n\r\nb](u)');
      expect(render('[a\\\n\nb](u)'), '[a\\\n\nb](u)');
      // ATX heading
      expect(render('[a\r# b](u)'), '[a\r<h>b](u)</h>');
      expect(render('[a\\\r\n# b](u)'), '[a\\\r\n<h>b](u)</h>');
      // Thematic break
      expect(render('[a\r\n---\r\nb](u)'), '[a\r\n<hr>\r\nb](u)');
      expect(render('[a\\\n---\nb](u)'), '[a\\\n<hr>\nb](u)');
    });
  });
  group('stripFormatting link text (CommonMark §6.3)', () {
    test('keeps block markers at the start of link text', () {
      expect('[# a](/u)'.stripFormatting(), '# a');
      expect('[---](/u)'.stripFormatting(), '---');
    });

    test('keeps the brackets of an outer link that contains a link', () {
      expect('[foo [bar](/uri)](/uri)'.stripFormatting(), '[foo bar](/uri)');
    });
  });

  group('TextfEditingController link text (CommonMark §6.3)', () {
    final cases = <String, String>{
      '[foo [bar](/uri)](/uri)': '[foo {[}<a>bar</a>{](/uri)}](/uri)',
      '[foo *[bar [baz](/uri)](/uri)*](/uri)':
          '[foo {*}[bar {[}<a>baz</a>{](/uri)}](/uri){*}](/uri)',
      '[a [b](c](d))': '[a {[}<a>b</a>{](c](d))}',
      // The inner URL would close only on the next line.
      '[a [b](c](d)\n)': '{[}<a>a [b](c</a>{](d)}\n)',
      '[# a](/u)': '{[}<a># a</a>{](/u)}',
      '[---](/u)': '{[}<a>---</a>{](/u)}',
      '[a [b] c](/u)': '{[}<a>a [b] c</a>{](/u)}',
      '*[foo*](/uri)': '*{[}<a>foo*</a>{](/uri)}',
      '[foo *bar](/baz*)': '{[}<a>foo *bar</a>{](/baz*)}',
      '[**a](/u)**': '{[}<a>**a</a>{](/u)}**',
      // The editor never forms a link across a newline, escaped or not.
      '[a\n# b](/u)': '[a\n{# }b](/u)',
      '[a\n***\nb](/u)': '[a\n{***}\nb](/u)',
      '[a\\\nb](/u)': '[a\\\nb](/u)',
      '[a](/b\\\nc)': '[a](/b\\\nc)',
      // Heading line, backticks in targets, and nested inner targets.
      '# [a\nb](u)': '{# }[a\nb](u)',
      '# [a](u)': '{# [}<a>a</a>{](u)}',
      '[a [b](/c](d) e](v)': '{[}<a>a [b](/c</a>{](d)} e](v)',
      '[a](http://x/`) [b](u) `': '{[}<a>a</a>{](http://x/`)} {[}<a>b</a>{](u)} `',
      '[a](<u`>) [b](v) `': '{[}<a>a</a>{](<u`>)} {[}<a>b</a>{](v)} `',
      '[a](u "`") [b](v) `': '{[}<a>a</a>{](u "`")} {[}<a>b</a>{](v)} `',
      '[a [b](u)](http://x/`) [c](v) `': '[a {[}<a>b</a>{](u)}](http://x/{`}) [c](v) {`}',
    };

    for (final MapEntry(key: input, value: expected) in cases.entries) {
      testWidgets('styles only the innermost link in ${input.replaceAll('\n', r'\n')}', (
        tester,
      ) async {
        final span = await _buildEditor(tester, input);

        expect(_describeEditor(span), expected);
        expect(cursorSlots([span]), input.length);
      });
    }
  });
  group('Textf widget tree', () {
    const inputs = [
      '[foo [bar](/uri)](/uri)',
      '[foo *[bar [baz](/uri)](/uri)*](/uri)',
      '[# a](/u)',
      '[---](/u)',
      '[a\n# b](/u)',
      '[a\n***\nb](/u)',
    ];

    for (final input in inputs) {
      testWidgets('no link widget is inside another for ${input.replaceAll('\n', r'\n')}', (
        tester,
      ) async {
        await pumpTextfWidget(tester, data: input);

        final links = find.byType(HoverableLinkSpan);
        final nested = find.descendant(of: links, matching: links);
        expect(nested, findsNothing);
      });
    }

    testWidgets('spec 520 builds exactly one link widget', (tester) async {
      await pumpTextfWidget(tester, data: '[foo [bar](/uri)](/uri)');

      expect(find.byType(HoverableLinkSpan), findsOneWidget);
    });
  });
}
