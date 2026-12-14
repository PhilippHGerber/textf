// ignore_for_file: no-magic-number, avoid-late-keyword

/// Inline formatting ends at block boundaries: no inline construct in `Textf`
/// crosses a blank line (empty or spaces/tabs only), an ATX heading, or a
/// thematic break.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/default_styles.dart';
import 'package:textf/src/core/formatting_utils.dart';
import 'package:textf/src/parsing/textf_parser.dart';
import 'package:textf/src/styling/textf_style_resolver.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/textf.dart';

import '../../widgets/pump_textf_widget.dart';

const double _baseFontSize = 14;

/// Renders [spans] as compact markup so tests assert observable output
/// independent of span-splitting internals.
String _describe(List<InlineSpan> spans) {
  final buffer = StringBuffer();
  String? openTag;
  void close() {
    if (openTag != null) buffer.write('</$openTag>');
    openTag = null;
  }

  String? tagFor(TextStyle? style) {
    if (style == null) return null;
    if (style.fontFamily == DefaultStyles.defaultCodeFontFamily) return 'code';
    final bool isHeading = (style.fontSize ?? _baseFontSize) > _baseFontSize;
    final bool isBold = style.fontWeight == FontWeight.bold;
    final bool isItalic = style.fontStyle == FontStyle.italic;
    final bool isStrike = style.decoration?.contains(TextDecoration.lineThrough) ?? false;
    final bool isUnderline = style.decoration?.contains(TextDecoration.underline) ?? false;
    final bool isHighlight = style.backgroundColor != null;

    final tags = <String>[];
    if (isHeading) tags.add('h');
    if (isBold && !isHeading) tags.add('b');
    if (isItalic) tags.add('em');
    if (isStrike) tags.add('s');
    if (isUnderline) tags.add('u');
    if (isHighlight) tags.add('mark');
    return tags.isEmpty ? null : tags.join('+');
  }

  void visit(InlineSpan span) {
    switch (span) {
      case TextSpan(:final text, :final style, :final children):
        if (text != null && text.isNotEmpty) {
          final String? tag = tagFor(style);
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
      case WidgetSpan(child: final Transform transform):
        close();
        // Script spans wrap a Text inside Transform.translate.
        final child = transform.child;
        if (child is Text) {
          final dy = transform.transform.getTranslation().y;
          final tag = dy < 0 ? 'sup' : 'sub';
          buffer.write('<$tag>${child.data ?? ''}</$tag>');
        } else {
          buffer.write('<script>');
        }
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

void main() {
  final resolver = TextfStyleResolver(options: null);

  setUp(TextfParser.clearCache);

  String render(String text) => _describe(
    TextfParser().parse(text, const TextStyle(fontSize: _baseFontSize), resolver),
  );

  group('Formatting markers end at block boundaries', () {
    const lineBreaks = <({String name, String br})>[
      (name: 'LF', br: '\n'),
      (name: 'CR', br: '\r'),
      (name: 'CRLF', br: '\r\n'),
    ];

    const markers = <({String name, String open, String close, String tag})>[
      (name: 'italic *', open: '*', close: '*', tag: 'em'),
      (name: 'bold **', open: '**', close: '**', tag: 'b'),
      (name: 'boldItalic ***', open: '***', close: '***', tag: 'b+em'),
      (name: 'italic _', open: '_', close: '_', tag: 'em'),
      (name: 'bold __', open: '__', close: '__', tag: 'b'),
      (name: 'boldItalic ___', open: '___', close: '___', tag: 'b+em'),
      (name: 'strikethrough ~~', open: '~~', close: '~~', tag: 's'),
      (name: 'subscript ~', open: '~', close: '~', tag: 'sub'),
      (name: 'superscript ^', open: '^', close: '^', tag: 'sup'),
      (name: 'underline ++', open: '++', close: '++', tag: 'u'),
      (name: 'highlight ==', open: '==', close: '==', tag: 'mark'),
    ];

    for (final lb in lineBreaks) {
      final br = lb.br;

      test('ticket example: *Hinweis<br><br># Titel<br><br>Text* b (${lb.name})', () {
        final input = '*Hinweis$br$br# Titel$br${br}Text* b';
        expect(render(input), '*Hinweis$br$br<h>Titel$br</h>${br}Text* b');
        expect(FormattingUtils.stripFormatting(input), '*Hinweis$br${br}Titel$br${br}Text* b');
      });

      test('single line break inside paragraph still formats (${lb.name})', () {
        expect(render('*a${br}b*'), '<em>a${br}b</em>');
        expect(FormattingUtils.stripFormatting('*a${br}b*'), 'a${br}b');
      });

      for (final m in markers) {
        test('${m.name} does not cross empty blank line (${lb.name})', () {
          final input = '${m.open}a$br${br}b${m.close}';
          expect(render(input), input);
          expect(FormattingUtils.stripFormatting(input), input);
        });

        test('${m.name} does not cross whitespace-only blank line (${lb.name})', () {
          final input = '${m.open}a$br \t ${br}b${m.close}';
          expect(render(input), input);
          expect(FormattingUtils.stripFormatting(input), input);
        });

        test('${m.name} does not cross into an ATX heading (${lb.name})', () {
          final input = '${m.open}a$br# T${m.close}';
          expect(render(input), '${m.open}a$br<h>T${m.close}</h>');
          expect(FormattingUtils.stripFormatting(input), '${m.open}a${br}T${m.close}');
        });

        test('${m.name} does not cross out of an ATX heading (${lb.name})', () {
          final input = '# ${m.open}Heading${br}body${m.close}';
          expect(render(input), '<h>${m.open}Heading$br</h>body${m.close}');
          expect(
            FormattingUtils.stripFormatting(input),
            '${m.open}Heading${br}body${m.close}',
          );
        });

        test('${m.name} does not cross a thematic break (${lb.name})', () {
          final input = '${m.open}a$br---${br}b${m.close}';
          expect(render(input), '${m.open}a$br<hr>${br}b${m.close}');
          expect(FormattingUtils.stripFormatting(input), '${m.open}a$br${br}b${m.close}');
        });
      }
    }

    test('formatting inside one heading line still works', () {
      expect(render('# *Heading*\nbody'), '<h+em>Heading</h+em><h>\n</h>body');
      expect(FormattingUtils.stripFormatting('# **Heading**\nbody'), 'Heading\nbody');
    });
  });

  group('Code spans end at block boundaries', () {
    const lineBreaks = <({String name, String br})>[
      (name: 'LF', br: '\n'),
      (name: 'CR', br: '\r'),
      (name: 'CRLF', br: '\r\n'),
    ];

    for (final lb in lineBreaks) {
      final br = lb.br;

      test('code span does not cross empty blank line (${lb.name})', () {
        final input = '`a$br${br}b`';
        expect(render(input), input);
        expect(FormattingUtils.stripFormatting(input), input);
      });

      test('double-backtick code span does not cross whitespace-only blank line (${lb.name})', () {
        final input = '``a$br \t ${br}b``';
        expect(render(input), input);
        expect(FormattingUtils.stripFormatting(input), input);
      });

      test('code span still crosses single line break inside paragraph (${lb.name})', () {
        final input = '`a${br}b`';
        expect(render(input), '<code>a b</code>');
        expect(FormattingUtils.stripFormatting(input), 'a b');
      });

      test('code span does not cross ATX heading or thematic break (${lb.name})', () {
        expect(render('`a$br# T`'), '`a$br<h>T`</h>');
        expect(render('# `Heading${br}body`'), '<h>`Heading$br</h>body`');
        expect(render('`a$br---${br}b`'), '`a$br<hr>${br}b`');
      });

      test(
        'unclosed backtick before blank line does not swallow later formatting or code spans (${lb.name})',
        () {
          expect(render('`a *x*$br$br*y* b`'), '`a <em>x</em>$br$br<em>y</em> b`');
          expect(render('`a$br$br`b`'), '`a$br$br<code>b</code>');
        },
      );
    }
  });

  group('Links end at block boundaries', () {
    const lineBreaks = <({String name, String br})>[
      (name: 'LF', br: '\n'),
      (name: 'CR', br: '\r'),
      (name: 'CRLF', br: '\r\n'),
    ];

    for (final lb in lineBreaks) {
      final br = lb.br;

      test('link text does not cross blank line (${lb.name})', () {
        final empty = '[a$br${br}b](https://u.test)';
        expect(render(empty), empty);
        expect(FormattingUtils.stripFormatting(empty), empty);

        final spaced = '[a$br \t ${br}b](https://u.test)';
        expect(render(spaced), spaced);
        expect(FormattingUtils.stripFormatting(spaced), spaced);
      });

      test('link text still crosses single line break inside paragraph (${lb.name})', () {
        final input = '[a${br}b](https://u.test)';
        expect(render(input), '<a href="https://u.test">a${br}b</a>');
        expect(FormattingUtils.stripFormatting(input), 'a${br}b');
      });

      test('link destination does not cross blank line (${lb.name})', () {
        final empty = '[a](u$br${br}v)';
        expect(render(empty), empty);
        expect(FormattingUtils.stripFormatting(empty), empty);

        final spaced = '[a](u$br \t ${br}v)';
        expect(render(spaced), spaced);
        expect(FormattingUtils.stripFormatting(spaced), spaced);
      });

      test('link destination does not cross ATX heading (${lb.name})', () {
        final input = '[a](u$br# T${br}v)';
        expect(render(input), '[a](u$br<h>T$br</h>v)');
        expect(FormattingUtils.stripFormatting(input), '[a](u${br}T${br}v)');
      });

      test('link destination does not cross thematic break (${lb.name})', () {
        final input = '[a](u$br---${br}v)';
        expect(render(input), '[a](u$br<hr>${br}v)');
        expect(FormattingUtils.stripFormatting(input), '[a](u$br${br}v)');
      });

      test('link does not cross out of an ATX heading (${lb.name})', () {
        final inText = '# [a${br}b](https://u.test)';
        expect(render(inText), '<h>[a$br</h>b](https://u.test)');
        expect(FormattingUtils.stripFormatting(inText), '[a${br}b](https://u.test)');

        final inUrl = '# [a](u${br}v)';
        expect(render(inUrl), '<h>[a](u$br</h>v)');
        expect(FormattingUtils.stripFormatting(inUrl), '[a](u${br}v)');
      });

      test(
        'inner-link paren index stops at blank line, heading, and thematic break (${lb.name})',
        () {
          // Inner `[b]((c` has its outer `(` closed only after a block boundary,
          // so it is not a closed inner link and the outer `[a [b]((c](https://d)` forms.
          expect(
            render('[a [b]((c](https://d)$br$br))'),
            '<a href="https://d">a [b]((c</a>$br$br))',
          );
          expect(
            render('[a [b]((c](https://d)$br# T$br))'),
            '<a href="https://d">a [b]((c</a>$br<h>T$br</h>))',
          );
          expect(
            render('[a [b]((c](https://d)$br---$br))'),
            '<a href="https://d">a [b]((c</a>$br<hr>$br))',
          );
          expect(
            render('# [a [b]((c](https://d)$br))'),
            '<a href="https://d">a [b]((c</a><h>$br</h>))',
          );
        },
      );
    }

    test('link inside one heading line still works', () {
      expect(
        render('# [Title](https://u.test)\nbody'),
        '<a href="https://u.test">Title</a><h>\n</h>body',
      );
      expect(FormattingUtils.stripFormatting('# [Title](https://u.test)\nbody'), 'Title\nbody');
    });

    test('repeated block-boundary link starts stay linear (no O(N^2) rescan)', () {
      const int n = 4000;
      final urlBoundaryInput = '${'[a](u\n\n' * n}${')' * n}';
      final textBoundaryInput = '${'[a\n\n' * n}${'](u)' * n}';

      final sw = Stopwatch()..start();
      expect(render(urlBoundaryInput), urlBoundaryInput);
      expect(render(textBoundaryInput), textBoundaryInput);
      sw.stop();

      // Linear O(N) finishes in a few milliseconds; O(N^2) would take seconds.
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });
  });

  group('Editor preserves 1:1 cursor slots across block boundaries', () {
    int countCursorSlots(InlineSpan span) => switch (span) {
      TextSpan(:final text, :final children) =>
        (text?.length ?? 0) +
            (children?.fold<int>(0, (sum, child) => sum + countCursorSlots(child)) ?? 0),
      WidgetSpan() => 1,
      _ => 0,
    };

    const inputs = <String>[
      '*Hinweis\n\n# Titel\n\nText* b',
      '*a\n\nb*',
      '*a\r\n\r\nb*',
      '*a\r \t \rb*',
      '# **Heading\nbody**',
      '[a\n\nb](https://u.test)',
      '[a](u\n\nv)',
      '[a](u\n# T\nv)',
      '[a](u\n---\nv)',
      '`a\n\nb`',
      '# [a\nb](https://u.test)',
    ];

    for (final input in inputs) {
      testWidgets('1:1 cursor slots for ${input.replaceAll('\n', r'\n').replaceAll('\r', r'\r')}', (
        tester,
      ) async {
        final controller = TextfEditingController(text: input);
        addTearDown(controller.dispose);
        late TextSpan built;
        await tester.pumpWidget(
          neutralTestApp(
            child: Builder(
              builder: (context) {
                built = controller.buildTextSpan(context: context, withComposing: false);
                return const SizedBox();
              },
            ),
          ),
        );
        expect(countCursorSlots(built), input.length);
      });
    }
  });
}
