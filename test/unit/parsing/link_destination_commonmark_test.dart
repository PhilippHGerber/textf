// ignore_for_file: no-magic-number, avoid-late-keyword

/// Link destinations and titles per CommonMark §6.3 (Ticket 07).
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/parsing/textf_parser.dart';
import 'package:textf/src/styling/textf_style_resolver.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/textf.dart';

import '../../widgets/pump_textf_widget.dart';

const double _baseFontSize = 14;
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

/// Counts UTF-16 cursor slots across [span].
int _countSlots(InlineSpan span) {
  if (span is WidgetSpan) return 1;
  if (span is TextSpan) {
    int total = span.text?.length ?? 0;
    final children = span.children;
    if (children != null) {
      for (final child in children) {
        total += _countSlots(child);
      }
    }
    return total;
  }
  return 0;
}

/// Renders the editor's [span] tree as markup: link-colored text as `<a>`,
/// dimmed markers in `{}`, everything else as is.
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

  group('Ticket 07 table', () {
    test('invalid destination stays literal text', () {
      expect(render('siehe [1](vgl. Anhang A)'), 'siehe [1](vgl. Anhang A)');
    });

    test('title is recognized and dropped', () {
      expect(render('[x](http://a.b "Titel")'), '<a href="http://a.b">x</a>');
    });

    test('pointy-bracketed destination keeps spaces unencoded', () {
      expect(render('[x](<http://a.b/c d>)'), '<a href="http://a.b/c d">x</a>');
    });

    test('backslash-escaped parens are unescaped', () {
      expect(render(r'[x](http://a.b/\(y\))'), '<a href="http://a.b/(y)">x</a>');
    });

    test('relative ./ and ? destinations pass through unchanged', () {
      expect(render('[x](./rel)'), '<a href="./rel">x</a>');
      expect(render('[x](?q=1)'), '<a href="?q=1">x</a>');
      expect(render('[x](.)'), '<a href=".">x</a>');
      expect(render('[x](..)'), '<a href="..">x</a>');
      expect(render('[x](../rel)'), '<a href="../rel">x</a>');
    });

    test('invalid destination allows inline formatting inside parens', () {
      expect(render('[1](vgl. *x*)'), '[1](vgl. <em>x</em>)');
    });
  });

  group('CommonMark §6.3 inline-link examples', () {
    test('spec 484-489: basic links, empty link text, empty destination, <>', () {
      expect(render('[link](/uri "title")'), '<a href="/uri">link</a>');
      expect(render('[link](/uri)'), '<a href="/uri">link</a>');
      expect(render('[](./target.md)'), '<a href="./target.md"></a>');
      expect(render('[link]()'), '<a href="">link</a>');
      expect(render('[link](<>)'), '<a href="">link</a>');
      expect(render('[]()'), '<a href=""></a>');
    });

    test('spec 490-496: spaces, line endings, and angle brackets in destinations', () {
      expect(render('[link](/my uri)'), '[link](/my uri)');
      expect(render('[link](</my uri>)'), '<a href="/my uri">link</a>');
      expect(render('[link](foo\nbar)'), '[link](foo\nbar)');
      expect(render('[link](<foo\nbar>)'), '[link](<foo\nbar>)');
      expect(render('[a](<b)c>)'), '<a href="https://b)c">a</a>');
      expect(render(r'[link](<foo\>)'), '[link](<foo>)');
      expect(render('[a](<b)c\n[a](<b)c>\n[a](<b>c)'), '[a](<b)c\n[a](<b)c>\n[a](<b>c)');
    });

    test('spec 497-504: parentheses and backslash escapes in destinations', () {
      expect(render(r'[link](\(foo\))'), '<a href="https://(foo)">link</a>');
      expect(render('[link](foo(and(bar)))'), '<a href="https://foo(and(bar))">link</a>');
      expect(render('[link](foo(and(bar))'), '[link](foo(and(bar))');
      expect(render(r'[link](foo\(and\(bar\))'), '<a href="https://foo(and(bar)">link</a>');
      expect(render('[link](<foo(and(bar)>)'), '<a href="https://foo(and(bar)">link</a>');
      expect(render(r'[link](foo\)\:)'), '<a href="foo):">link</a>');
      expect(render('[link](#fragment)'), '<a href="#fragment">link</a>');
      expect(
        render('[link](https://example.com#fragment)'),
        '<a href="https://example.com#fragment">link</a>',
      );
      expect(
        render('[link](https://example.com?foo=3#frag)'),
        '<a href="https://example.com?foo=3#frag">link</a>',
      );
      expect(render(r'[link](foo\bar)'), r'<a href="https://foo\bar">link</a>');
    });

    test('spec 505: URL-encoding and HTML entities are left untouched', () {
      expect(render('[link](foo%20b&auml;)'), '<a href="https://foo%20b&auml;">link</a>');
    });

    test('spec 506-512: titles (double, single, parens), escapes, whitespace, multiline', () {
      expect(render('[link]("title")'), '<a href="https://"title"">link</a>');
      expect(render('[link](/url "title")'), '<a href="/url">link</a>');
      expect(render("[link](/url 'title')"), '<a href="/url">link</a>');
      expect(render('[link](/url (title))'), '<a href="/url">link</a>');
      expect(render(r'[link](/url "title \"&quot;")'), '<a href="/url">link</a>');
      expect(render('[link](/url\u00A0"title")'), '<a href="/url\u00A0"title"">link</a>');
      expect(render('[link](/url "title "and" title")'), '[link](/url "title "and" title")');
      expect(render('''[link](/url 'title "and" title')'''), '<a href="/url">link</a>');
      expect(render('[link](   /uri\n  "title"  )'), '<a href="/uri">link</a>');
    });

    test('title edge cases: parenthesized title forbids unescaped (, requires ws after <>', () {
      expect(render('[a](/u (bad (paren)))'), '[a](/u (bad (paren)))');
      expect(render(r'[a](/u (ok \(paren\)))'), '<a href="/u">a</a>');
      expect(render('[a](<b>"no-space")'), '[a](<b>"no-space")');
      expect(render('[a](<> "title")'), '<a href="">a</a>');
      expect(render('[a](   )'), '<a href="">a</a>');
      expect(render('[a](\n)'), '<a href="">a</a>');
    });

    test('ASCII control characters are forbidden in bare destinations', () {
      expect(render('[a](/u\x00v)'), '[a](/u\x00v)');
      expect(render('[a](/u\x1Fv)'), '[a](/u\x1Fv)');
      expect(render('[a](/u\x7Fv)'), '[a](/u\x7Fv)');
    });
  });

  group('Block boundaries inside parentheses', () {
    test('blank line, ATX heading, and thematic break reject the link', () {
      expect(render('[a](/u\n\n"t")'), '[a](/u\n\n"t")');
      expect(render('[a](/u "t1\n\nt2")'), '[a](/u "t1\n\nt2")');
      expect(render('[a](/u\n# H\n"t")'), '[a](/u\n<h>H\n</h>"t")');
      expect(render('[a](/u "t\n# H")'), '[a](/u "t\n<h>H")</h>');
      expect(render('[a](/u "t"\n---\n)'), '[a](/u "t"\n<hr>\n)');
      expect(render('[a](\n\n)'), '[a](\n\n)');
      expect(render('# [a](/u\n"t")'), '<h>[a](/u\n</h>"t")');
    });
  });

  group('Inner-link detection uses destination and title rules', () {
    test('invalid inner destination does not reject outer link', () {
      expect(render('[a [b](c d)](u)'), '<a href="https://u">a [b](c d)</a>');
    });

    test('valid inner link with unbalanced ( inside <...> rejects outer link', () {
      expect(render('[a [b](<c(d>)](u)'), '[a <a href="https://c(d">b</a>](u)');
    });

    test('valid inner link with unbalanced ( inside title rejects outer link', () {
      expect(render('[a [b](c "(")](u)'), '[a <a href="https://c">b</a>](u)');
    });
  });

  group('Textf tap and hover receive clean URLs', () {
    testWidgets('onLinkTap and onLinkHover receive cleaned URLs for Ticket 07 table', (
      tester,
    ) async {
      final cases = <(String, String)>[
        ('[x](http://a.b "Titel")', 'http://a.b'),
        ('[x](<http://a.b/c d>)', 'http://a.b/c d'),
        (r'[x](http://a.b/\(y\))', 'http://a.b/(y)'),
        ('[x](./rel)', './rel'),
        ('[x](?q=1)', '?q=1'),
      ];

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(500, 500));
      addTearDown(gesture.removePointer);

      for (final (source, expectedUrl) in cases) {
        String? tappedUrl;
        String? hoveredUrl;

        await gesture.moveTo(const Offset(500, 500));
        await tester.pumpWidget(
          neutralTestApp(
            child: TextfOptions(
              onLinkTap: (url, _) => tappedUrl = url,
              onLinkHover: (url, _, {required isHovering}) {
                if (isHovering) hoveredUrl = url;
              },
              child: Textf(source),
            ),
          ),
        );

        final finder = find.byType(HoverableLinkSpan);
        expect(finder, findsOneWidget, reason: source);

        await gesture.moveTo(tester.getCenter(finder));
        await tester.pump();
        expect(hoveredUrl, expectedUrl, reason: 'hover for $source');

        await tester.tap(finder);
        await tester.pump();
        expect(tappedUrl, expectedUrl, reason: 'tap for $source');
      }
    });
  });

  group('TextfEditingController agreement and 1:1 cursor slots', () {
    testWidgets('editor agrees on validity, shows full source including title, keeps 1:1 slots', (
      tester,
    ) async {
      final cases = <(String, String)>[
        ('siehe [1](vgl. Anhang A)', 'siehe [1](vgl. Anhang A)'),
        ('[x](http://a.b "Titel")', '{[}<a>x</a>{](http://a.b "Titel")}'),
        ('[x](<http://a.b/c d>)', '{[}<a>x</a>{](<http://a.b/c d>)}'),
        (r'[x](http://a.b/\(y\))', r'{[}<a>x</a>{](http://a.b/\(y\))}'),
        ('[x](./rel)', '{[}<a>x</a>{](./rel)}'),
        ('[x](?q=1)', '{[}<a>x</a>{](?q=1)}'),
        ('[a [b](c d)](u)', '{[}<a>a [b](c d)</a>{](u)}'),
        ('[a [b](<c(d>)](u)', '[a {[}<a>b</a>{](<c(d>)}](u)'),
        ('[a [b](c "(")](u)', '[a {[}<a>b</a>{](c "(")}](u)'),
        // Editor never crosses newlines:
        ('[link](   /uri\n  "title"  )', '[link](   /uri\n  "title"  )'),
      ];

      for (final (source, expectedMarkup) in cases) {
        final span = await _buildEditor(tester, source);
        expect(_countSlots(span), source.length, reason: '1:1 slots for $source');
        expect(_describeEditor(span), expectedMarkup, reason: source);
      }
    });
  });

  group('stripFormatting', () {
    test('matches link validity rules', () {
      expect('siehe [1](vgl. Anhang A)'.stripFormatting(), 'siehe [1](vgl. Anhang A)');
      expect('[1](vgl. *x*)'.stripFormatting(), '[1](vgl. x)');
      expect('[x](http://a.b "Titel")'.stripFormatting(), 'x');
      expect('[x](<http://a.b/c d>)'.stripFormatting(), 'x');
      expect('[a [b](c d)](u)'.stripFormatting(), 'a [b](c d)');
      expect('[a [b](<c(d>)](u)'.stripFormatting(), '[a b](u)');
      expect('[a [b](c "(")](u)'.stripFormatting(), '[a b](u)');
    });
  });
}
