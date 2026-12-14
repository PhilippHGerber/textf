// ignore_for_file: no-magic-number

import 'dart:math' show Random;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/formatting_utils.dart';
import 'package:textf/src/editing/textf_span_builder.dart';
import 'package:textf/src/parsing/textf_parser.dart';
import 'package:textf/src/styling/textf_style_resolver.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/src/widgets/textf_options_data.dart';

// Flanking and CommonMark §6.2 emphasis as observed through `TextfParser.parse()`
// (ADR 0009, ADR 0011). Each span is rendered as its text wrapped in HTML-like
// tags for its formatting, and adjacent identical tags are merged.

String _wrapStyle(String text, TextStyle? style) {
  var piece = text;
  if (style?.fontFamily == 'monospace') piece = '<code>$piece</code>';
  if (style?.fontWeight == FontWeight.bold) piece = '<strong>$piece</strong>';
  if (style?.fontStyle == FontStyle.italic) piece = '<em>$piece</em>';
  final decoration = style?.decoration;
  if (decoration != null && decoration.contains(TextDecoration.lineThrough)) {
    piece = '<del>$piece</del>';
  }
  if (decoration != null && decoration.contains(TextDecoration.underline)) {
    piece = '<u>$piece</u>';
  }
  if (style?.backgroundColor != null && style?.fontFamily != 'monospace') {
    piece = '<mark>$piece</mark>';
  }
  return piece;
}

String _renderSpans(List<InlineSpan> spans, {bool includeUnderline = true}) {
  final out = StringBuffer();
  for (final span in spans) {
    if (span is TextSpan) {
      final style = includeUnderline
          ? span.style
          : span.style?.copyWith(decoration: TextDecoration.none);
      out.write(_wrapStyle(span.text ?? '', style));
    } else if (span is WidgetSpan && span.child is HoverableLinkSpan) {
      final link = span.child as HoverableLinkSpan;
      final inner = link.initialChildrenSpans.isNotEmpty
          ? _renderSpans(link.initialChildrenSpans, includeUnderline: false)
          : _wrapStyle(
              link.initialPlainText ?? '',
              link.normalStyle.copyWith(decoration: TextDecoration.none),
            );
      out.write('<a href="${link.url}">$inner</a>');
    } else if (span is WidgetSpan && span.child is Padding) {
      final paddingWidget = span.child as Padding;
      final insets = paddingWidget.padding as EdgeInsets;
      final child = paddingWidget.child;
      final innerText = child is Text ? child.textSpan : null;
      final tag = insets.bottom > 0 ? 'sup' : 'sub';
      if (innerText is TextSpan) {
        out.write('<$tag>${_wrapStyle(innerText.text ?? '', innerText.style)}</$tag>');
      }
    } else {
      fail('unexpected span ${span.runtimeType}');
    }
  }
  var rendered = out.toString();
  for (final tag in ['em', 'strong', 'del', 'u', 'mark', 'code', 'sup', 'sub']) {
    rendered = rendered.replaceAll('</$tag><$tag>', '');
  }
  return rendered;
}

String _visibleText(List<InlineSpan> spans) {
  final out = StringBuffer();
  for (final span in spans) {
    if (span is TextSpan) {
      out.write(span.text ?? '');
    } else if (span is WidgetSpan && span.child is Padding) {
      final child = (span.child as Padding).child;
      if (child is Text) {
        out.write(child.data ?? (child.textSpan as TextSpan?)?.text ?? '');
      }
    }
  }
  return out.toString();
}

String _render(String text) {
  final spans = TextfParser().parse(
    text,
    const TextStyle(),
    TextfStyleResolver(options: null),
  );
  return _renderSpans(spans);
}

int _cursorSlots(List<InlineSpan> spans) =>
    spans.fold<int>(0, (sum, s) => sum + (s is TextSpan ? (s.text?.length ?? 0) : 1));

void main() {
  group('footnote asterisks (#13)', () {
    test('two footnote asterisks stay literal', () {
      expect(_render('Price*, shipping* and discount'), 'Price*, shipping* and discount');
    });

    test('rows that were already correct stay unchanged', () {
      expect(_render('Price*'), 'Price*');
      expect(_render('Price* online only.\n*Incl. VAT.'), 'Price* online only.\n*Incl. VAT.');
      expect(_render('5 * 3 = 15'), '5 * 3 = 15');
      expect(_render(r'Price\*, shipping\*'), 'Price*, shipping*');
    });

    test('the punctuation rule applies to every flanking-checked marker', () {
      expect(_render('Price~~, cost~~ and fee'), 'Price~~, cost~~ and fee');
      expect(_render('Price==, cost== and fee'), 'Price==, cost== and fee');
      expect(_render('Price++, cost++ and fee'), 'Price++, cost++ and fee');
      expect(_render('Price~, cost~ and fee'), 'Price~, cost~ and fee');
      expect(_render('Price^, cost^ and fee'), 'Price^, cost^ and fee');
    });

    test('single ^ and ~ are exempt from the punctuation flanking check', () {
      expect(_render('Task^✅^'), 'Task<sup>✅</sup>');
      expect(_render('x^-1^'), 'x<sup>-1</sup>');
      expect(_render('Claim^(1)^'), 'Claim<sup>(1)</sup>');
      expect(_render('Note^*^'), 'Note<sup>*</sup>');
      expect(_render('90^°^'), '90<sup>°</sup>');
      expect(_render('A^)^B'), 'A<sup>)</sup>B');

      expect(_render('Task~✅~'), 'Task<sub>✅</sub>');
      expect(_render('x~-1~'), 'x<sub>-1</sub>');
      expect(_render('Claim~(1)~'), 'Claim<sub>(1)</sub>');

      // Strikethrough (~~) still enforces the punctuation flanking rule.
      expect(_render('foo~~!~~bar'), 'foo~~!~~bar');
      expect(_render('foo ~~!~~ bar'), 'foo <del>!</del> bar');
    });

    test('nested emphasis inside punctuation pairs as CommonMark does', () {
      // Example 371 in shape: was <em>(</em>foo<em>)</em>.
      expect(_render('*(*foo*)*'), '<em>(foo)</em>');
    });

    test('markers wrapping punctuated text at word boundaries still format', () {
      expect(_render('say **"hi"** now'), 'say <strong>"hi"</strong> now');
      expect(_render('(**bold**)'), '(<strong>bold</strong>)');
      expect(_render('**bold**, then more'), '<strong>bold</strong>, then more');
      expect(_render('~~gone~~.'), '<del>gone</del>.');
    });

    test('CJK: a closer after punctuation and before a letter no longer closes', () {
      // Accepted consequence in ADR 0009, shared with every CommonMark renderer.
      expect(_render('**重要。**です'), '**重要。**です');
      expect(_render('**重要**です'), '<strong>重要</strong>です');
    });
  });

  group('intraword underscore (#14)', () {
    test('underscores inside words stay literal', () {
      expect(_render('a_b_c and file_name_x'), 'a_b_c and file_name_x');
      expect(_render('snake__case__key'), 'snake__case__key');
    });

    test('underscores at word boundaries still format', () {
      expect(_render('_italic_ and __bold__'), '<em>italic</em> and <strong>bold</strong>');
      expect(_render('___both___'), '<em><strong>both</strong></em>');
    });

    test('asterisk keeps intraword emphasis', () {
      expect(_render('un*frigging*believable'), 'un<em>frigging</em>believable');
    });
  });

  group('extension marker delimiter-run pairing', () {
    test('separator lines and bare runs stay literal in Textf and stripFormatting', () {
      for (final input in ['====', '++++', '~~~~', '^^', 'Titel\n====\nText']) {
        expect(_render(input), input, reason: 'Textf render for "$input"');
        expect(
          FormattingUtils.stripFormatting(input),
          input,
          reason: 'stripFormatting for "$input"',
        );
      }
    });

    test('wrong-length extension runs stay literal as a whole', () {
      expect(_render('~~~x~~~'), '~~~x~~~');
      expect(_render('====x===='), '====x====');
      expect(_render('++++x++++'), '++++x++++');
      expect(_render('~~~~x~~~~'), '~~~~x~~~~');
      expect(_render('^^x^^'), '^^x^^');
      expect(_render('===x==='), '===x===');
      expect(_render('+++x+++'), '+++x+++');
      expect(_render('~~a~~~'), '~~a~~~');
      expect(_render('~~~a~~'), '~~~a~~');
    });

    test('ordinary extension uses and nesting stay unchanged', () {
      expect(_render('~~gone~~'), '<del>gone</del>');
      expect(_render('H~2~O'), 'H<sub>2</sub>O');
      expect(_render('x^2^'), 'x<sup>2</sup>');
      expect(_render('++u++'), '<u>u</u>');
      expect(_render('==h=='), '<mark>h</mark>');
      expect(_render('~~a ~b~ c~~'), '<del>a </del><sub><del>b</del></sub><del> c</del>');
      expect(
        _render('**bold ~~strike~~**'),
        '<strong>bold </strong><del><strong>strike</strong></del>',
      );
      expect(_render('++under ==high==++'), '<u>under </u><mark><u>high</u></mark>');
      expect(_render('_italic ^sup^_'), '<em>italic </em><sup><em>sup</em></sup>');
    });

    test('overlapping pairs follow first-closing-wins for all markers', () {
      expect(_render('*a ~~b* c~~'), '<em>a ~~b</em> c~~');
      expect(_render('~~a *b~~ c*'), '<del>a *b</del> c*');
      expect(_render('~~a ==b~~ c=='), '<del>a ==b</del> c==');
      expect(_render('**a ++b** c++'), '<strong>a ++b</strong> c++');
      expect(_render('~a^b~c^'), '<sub>a^b</sub>c^');
      expect(_render('~a~~b~c~~'), '<sub>a~~b</sub>c~~');
    });

    test('editor preserves literal separator lines, first-closing-wins, and 1:1 cursor slots', () {
      final builder = TextfSpanBuilder();
      final resolver = TextfStyleResolver(options: null);

      for (final input in ['====', '++++', '~~~~', '^^', 'Titel\n====\nText']) {
        final spans = builder.build(input, const TextStyle(), resolver);
        expect(_cursorSlots(spans), input.length, reason: 'cursor slots for "$input"');
        expect(
          spans.whereType<TextSpan>().map((s) => s.text ?? '').join(),
          input,
          reason: 'verbatim text for "$input"',
        );
        for (final span in spans.whereType<TextSpan>()) {
          expect(span.style?.decoration, isNull, reason: 'no decoration for "$input"');
          expect(span.style?.backgroundColor, isNull, reason: 'no highlight for "$input"');
        }
      }

      const overlapInput = '*a ~~b* c~~';
      final overlapSpans = builder.build(overlapInput, const TextStyle(), resolver);
      expect(_cursorSlots(overlapSpans), overlapInput.length);
      expect(
        overlapSpans.whereType<TextSpan>().map((s) => s.text ?? '').join(),
        overlapInput,
      );
      final italicSpan = overlapSpans.whereType<TextSpan>().firstWhere(
        (s) => s.text == 'a ~~b',
      );
      expect(italicSpan.style?.fontStyle, FontStyle.italic);
      expect(italicSpan.style?.decoration, isNot(TextDecoration.lineThrough));
      final trailingSpan = overlapSpans.whereType<TextSpan>().firstWhere(
        (s) => s.text == ' c~~',
      );
      expect(trailingSpan.style?.fontStyle, isNot(FontStyle.italic));
      expect(trailingSpan.style?.decoration, isNot(TextDecoration.lineThrough));
    });
  });

  group('CommonMark §6.2 pairing for * and _', () {
    test('nested emphasis sharing a closer run (**Note: *important***)', () {
      expect(
        _render('**Note: *important***'),
        '<strong>Note: </strong><em><strong>important</strong></em>',
      );
    });

    test('nested emphasis sharing an opener run (***Achtung!* Text**)', () {
      expect(
        _render('***Achtung!* Text**'),
        '<em><strong>Achtung!</strong></em><strong> Text</strong>',
      );
    });

    test('unused delimiters stay literal (*foo**)', () {
      expect(_render('*foo**'), '<em>foo</em>*');
    });

    test('mismatched delimiter characters stay literal (_foo*)', () {
      expect(_render('_foo*'), '_foo*');
    });

    test('adjacent mismatched markers stay literal (*_, __**)', () {
      expect(_render('*_'), '*_');
      expect(_render('__**'), '__**');
    });

    test('runs of 4+ collapse into one styled level (****foo****)', () {
      expect(_render('****foo****'), '<strong>foo</strong>');
      expect(_render('____foo____'), '<strong>foo</strong>');
      expect(_render('_____foo_____'), '<em><strong>foo</strong></em>');
      expect(_render('****foo***'), '*<em><strong>foo</strong></em>');
      expect(_render('____foo___'), '_<em><strong>foo</strong></em>');
    });

    test('boldItalicStyle vs boldStyle + italicStyle', () {
      const boldColor = Color(0xFFAA0000);
      const italicColor = Color(0xFF00AA00);
      const boldItalicColor = Color(0xFF0000AA);

      final resolver = TextfStyleResolver(
        options: const TextfOptionsData(
          boldStyle: TextStyle(color: boldColor),
          italicStyle: TextStyle(color: italicColor),
          boldItalicStyle: TextStyle(color: boldItalicColor),
        ),
      );
      final parser = TextfParser();

      List<TextSpan> parse(String input) =>
          parser.parse(input, const TextStyle(), resolver).whereType<TextSpan>().toList();

      // Single collapsed level with both bold and italic uses boldItalicStyle.
      for (final input in ['***x***', '___x___', '****x***', '____x___', '_____x_____']) {
        final xSpan = parse(input).firstWhere((s) => s.text == 'x');
        expect(xSpan.style?.color, boldItalicColor, reason: '$input should use boldItalicStyle');
        expect(xSpan.style?.fontWeight, FontWeight.bold);
        expect(xSpan.style?.fontStyle, FontStyle.italic);
      }

      // Single collapsed level with bold only uses boldStyle (once).
      for (final input in ['****x****', '____x____', '******x******']) {
        final xSpan = parse(input).firstWhere((s) => s.text == 'x');
        expect(xSpan.style?.color, boldColor, reason: '$input should use boldStyle');
        expect(xSpan.style?.fontWeight, FontWeight.bold);
        expect(xSpan.style?.fontStyle, isNot(FontStyle.italic));
      }

      // Separately opened/closed pairs use boldStyle + italicStyle (NOT boldItalicStyle).
      for (final input in ['**a *x***', '***x* a**', '**Note: *x***']) {
        final xSpan = parse(input).firstWhere((s) => s.text == 'x');
        expect(
          xSpan.style?.color,
          italicColor,
          reason: '$input should merge italicStyle over boldStyle, not use boldItalicStyle',
        );
        expect(xSpan.style?.fontWeight, FontWeight.bold);
        expect(xSpan.style?.fontStyle, FontStyle.italic);
      }
    });

    test('editor styles the same characters and preserves 1:1 cursor slots for ticket table', () {
      final builder = TextfSpanBuilder();
      final resolver = TextfStyleResolver(options: null);

      final cases = <(String, String, FontWeight?, FontStyle?)>[
        ('**Note: *important***', 'Note: ', FontWeight.bold, null),
        ('**Note: *important***', 'important', FontWeight.bold, FontStyle.italic),
        ('***Achtung!* Text**', 'Achtung!', FontWeight.bold, FontStyle.italic),
        ('***Achtung!* Text**', ' Text', FontWeight.bold, null),
        ('*foo**', 'foo', null, FontStyle.italic),
        ('_foo*', '_foo*', null, null),
        ('*_', '*_', null, null),
        ('__**', '__**', null, null),
      ];

      for (final (input, target, expectedWeight, expectedStyle) in cases) {
        final spans = builder.build(input, const TextStyle(), resolver);
        expect(_cursorSlots(spans), input.length, reason: 'cursor slots for $input');
        expect(
          spans.whereType<TextSpan>().map((s) => s.text ?? '').join(),
          input,
          reason: 'verbatim text for $input',
        );
        final targetSpan = spans.whereType<TextSpan>().firstWhere(
          (s) => (s.text ?? '').contains(target),
        );
        expect(targetSpan.style?.fontWeight, expectedWeight, reason: 'weight of $target in $input');
        expect(targetSpan.style?.fontStyle, expectedStyle, reason: 'style of $target in $input');
      }
    });
  });

  group('no character loss on generated inputs (all markers)', () {
    test(
      'every non-marker char and unused delimiter survives in Textf, stripFormatting, and editor',
      () {
        final parser = TextfParser();
        final builder = TextfSpanBuilder();
        final resolver = TextfStyleResolver(options: null);
        final rng = Random(42);
        const atoms = [
          '*',
          '**',
          '***',
          '****',
          '_',
          '__',
          '___',
          '____',
          '~',
          '~~',
          '~~~',
          '~~~~',
          '^',
          '^^',
          '++',
          '+++',
          '++++',
          '==',
          '===',
          '====',
          'a',
          ' ',
          '.',
          '(',
          ')',
        ];

        // Systematic short edge cases + 400 pseudo-random inline strings.
        // Prefix with `x ` on generated strings so a standalone `***` / `___`
        // line is not tokenized as a CommonMark thematic break.
        final inputs = <String>[
          '*',
          '**',
          'x ***',
          'x ****',
          '_',
          '__',
          'x ___',
          'x ____',
          '*_',
          '_*',
          '__**',
          '**__',
          '***___',
          '~',
          '~~',
          '~~~',
          '~~~~',
          '^',
          '^^',
          '++',
          '+++',
          '++++',
          '==',
          '===',
          '====',
          'Titel\n====\nText',
          '*a ~~b* c~~',
          '~~a *b~~ c*',
          '~a ~~b~ c~~',
          '*a*',
          '**a*',
          '*a**',
          '***a**',
          '**a***',
          '****a***',
          '***a****',
          '*a**b***c****',
          '_a__b___c____',
          '*a_b*c_d*',
          '**a *b **c* d**',
          '~~a~~b~~~c~~~~',
          '++a++b+++c++++',
          '==a==b===c====',
          '^a^b^^c^^^',
        ];
        for (int n = 0; n < 400; n++) {
          final len = rng.nextInt(12) + 2;
          final buf = StringBuffer('x');
          for (int k = 0; k < len; k++) {
            buf.write(atoms[rng.nextInt(atoms.length)]);
          }
          inputs.add(buf.toString());
        }

        const delimChars = ['*', '_', '~', '^', '+', '='];
        final delimRegex = RegExp('[*_~^+=]');

        for (final input in inputs) {
          final parsedSpans = parser.parse(input, const TextStyle(), resolver);
          final parsedText = _visibleText(parsedSpans);
          final stripped = FormattingUtils.stripFormatting(input);

          // stripFormatting must match TextfParser's visible text exactly.
          expect(stripped, parsedText, reason: 'stripFormatting mismatch for "$input"');

          // Every non-delimiter character must be preserved in order.
          final nonDelimsIn = input.replaceAll(delimRegex, '');
          final nonDelimsOut = parsedText.replaceAll(delimRegex, '');
          expect(nonDelimsOut, nonDelimsIn, reason: 'non-delimiter char lost for "$input"');

          // Output can never be longer than input, and every character removed
          // must be a paired delimiter (so the count of each removed char is even).
          for (final ch in delimChars) {
            final removed = ch.allMatches(input).length - ch.allMatches(parsedText).length;
            expect(removed, greaterThanOrEqualTo(0), reason: '$ch gained for "$input"');
            expect(removed.isEven, isTrue, reason: 'odd $ch removed for "$input"');
          }

          // Editor must preserve every character verbatim and 1:1 cursor slots.
          final editorSpans = builder.build(input, const TextStyle(), resolver);
          expect(_cursorSlots(editorSpans), input.length, reason: 'cursor slots for "$input"');
          expect(
            _visibleText(editorSpans),
            input,
            reason: 'editor verbatim text for "$input"',
          );
        }
      },
    );
  });

  // CommonMark 0.31.2 §6.2 examples (352–483), by spec example number.
  // Every example within textf's supported subset is tested here:
  // - Excluded (out-of-scope constructs): raw HTML (477–479) and autolinks (482–483).
  // - Two-level nesting limit divergences (420, 434) are tested in their own group below.
  // - Runs of 4+ cut from the same opening and closing runs (419, 466–468, 470)
  //   collapse into one styled level in textf (ADR 0011).
  group('CommonMark §6.2 conformance', () {
    const cases = <(int, String, String)>[
      (352, '*foo bar*', '<em>foo bar</em>'),
      (353, 'a * foo bar*', 'a * foo bar*'),
      (354, 'a*"foo"*', 'a*"foo"*'),
      (355, '*\u00A0a\u00A0*', '*\u00A0a\u00A0*'),
      (356, r'*$*alpha.', r'*$*alpha.'),
      (356, '*£*bravo.', '*£*bravo.'),
      (356, '*€*charlie.', '*€*charlie.'),
      (356, '*\u{1E2FF}*delta.', '*\u{1E2FF}*delta.'),
      (357, 'foo*bar*', 'foo<em>bar</em>'),
      (358, '5*6*78', '5<em>6</em>78'),
      (359, '_foo bar_', '<em>foo bar</em>'),
      (360, '_ foo bar_', '_ foo bar_'),
      (361, 'a_"foo"_', 'a_"foo"_'),
      (362, 'foo_bar_', 'foo_bar_'),
      (363, '5_6_78', '5_6_78'),
      (364, 'пристаням_стремятся_', 'пристаням_стремятся_'),
      (365, 'aa_"bb"_cc', 'aa_"bb"_cc'),
      (366, 'foo-_(bar)_', 'foo-<em>(bar)</em>'),
      (367, '_foo*', '_foo*'),
      (368, '*foo bar *', '*foo bar *'),
      (369, '*foo bar\n*', '*foo bar\n*'),
      (370, '*(*foo)', '*(*foo)'),
      (371, '*(*foo*)*', '<em>(foo)</em>'),
      (372, '*foo*bar', '<em>foo</em>bar'),
      (373, '_foo bar _', '_foo bar _'),
      (374, '_(_foo)', '_(_foo)'),
      (375, '_(_foo_)_', '<em>(foo)</em>'),
      (376, '_foo_bar', '_foo_bar'),
      (377, '_пристаням_стремятся', '_пристаням_стремятся'),
      (378, '_foo_bar_baz_', '<em>foo_bar_baz</em>'),
      (379, '_(bar)_.', '<em>(bar)</em>.'),
      (380, '**foo bar**', '<strong>foo bar</strong>'),
      (381, '** foo bar**', '** foo bar**'),
      (382, 'a**"foo"**', 'a**"foo"**'),
      (383, 'foo**bar**', 'foo<strong>bar</strong>'),
      (384, '__foo bar__', '<strong>foo bar</strong>'),
      (385, '__ foo bar__', '__ foo bar__'),
      (386, '__\nfoo bar__', '__\nfoo bar__'),
      (387, 'a__"foo"__', 'a__"foo"__'),
      (388, 'foo__bar__', 'foo__bar__'),
      (389, '5__6__78', '5__6__78'),
      (390, 'пристаням__стремятся__', 'пристаням__стремятся__'),
      (391, '__foo, __bar__, baz__', '<strong>foo, bar, baz</strong>'),
      (392, 'foo-__(bar)__', 'foo-<strong>(bar)</strong>'),
      (393, '**foo bar **', '**foo bar **'),
      (394, '**(**foo)', '**(**foo)'),
      (395, '*(**foo**)*', '<em>(<strong>foo</strong>)</em>'),
      (
        396,
        '**Gomphocarpus (*Gomphocarpus physocarpus*, syn.\n*Asclepias physocarpa*)**',
        '<strong>Gomphocarpus (</strong><em><strong>Gomphocarpus physocarpus</strong></em><strong>, syn.\n</strong><em><strong>Asclepias physocarpa</strong></em><strong>)</strong>',
      ),
      (
        397,
        '**foo "*bar*" foo**',
        '<strong>foo "</strong><em><strong>bar</strong></em><strong>" foo</strong>',
      ),
      (398, '**foo**bar', '<strong>foo</strong>bar'),
      (399, '__foo bar __', '__foo bar __'),
      (400, '__(__foo)', '__(__foo)'),
      (401, '_(__foo__)_', '<em>(<strong>foo</strong>)</em>'),
      (402, '__foo__bar', '__foo__bar'),
      (403, '__пристаням__стремятся', '__пристаням__стремятся'),
      (404, '__foo__bar__baz__', '<strong>foo__bar__baz</strong>'),
      (405, '__(bar)__.', '<strong>(bar)</strong>.'),
      (406, '*foo [bar](/url)*', '<em>foo </em><a href="/url"><em>bar</em></a>'),
      (407, '*foo\nbar*', '<em>foo\nbar</em>'),
      (408, '_foo __bar__ baz_', '<em>foo <strong>bar</strong> baz</em>'),
      (409, '_foo _bar_ baz_', '<em>foo bar baz</em>'),
      (410, '__foo_ bar_', '<em>foo bar</em>'),
      (411, '*foo *bar**', '<em>foo bar</em>'),
      (412, '*foo **bar** baz*', '<em>foo <strong>bar</strong> baz</em>'),
      (413, '*foo**bar**baz*', '<em>foo<strong>bar</strong>baz</em>'),
      (414, '*foo**bar*', '<em>foo**bar</em>'),
      (415, '***foo** bar*', '<em><strong>foo</strong> bar</em>'),
      (416, '*foo **bar***', '<em>foo <strong>bar</strong></em>'),
      (417, '*foo**bar***', '<em>foo<strong>bar</strong></em>'),
      (418, 'foo***bar***baz', 'foo<em><strong>bar</strong></em>baz'),
      (419, 'foo******bar*********baz', 'foo<strong>bar</strong>***baz'),
      (421, '*foo [*bar*](/url)*', '<em>foo </em><a href="/url"><em>bar</em></a>'),
      (422, '** is not an empty emphasis', '** is not an empty emphasis'),
      (423, '**** is not an empty strong emphasis', '**** is not an empty strong emphasis'),
      (424, '**foo [bar](/url)**', '<strong>foo </strong><a href="/url"><strong>bar</strong></a>'),
      (425, '**foo\nbar**', '<strong>foo\nbar</strong>'),
      (
        426,
        '__foo _bar_ baz__',
        '<strong>foo </strong><em><strong>bar</strong></em><strong> baz</strong>',
      ),
      (427, '__foo __bar__ baz__', '<strong>foo bar baz</strong>'),
      (428, '____foo__ bar__', '<strong>foo bar</strong>'),
      (429, '**foo **bar****', '<strong>foo bar</strong>'),
      (
        430,
        '**foo *bar* baz**',
        '<strong>foo </strong><em><strong>bar</strong></em><strong> baz</strong>',
      ),
      (
        431,
        '**foo*bar*baz**',
        '<strong>foo</strong><em><strong>bar</strong></em><strong>baz</strong>',
      ),
      (432, '***foo* bar**', '<em><strong>foo</strong></em><strong> bar</strong>'),
      (433, '**foo *bar***', '<strong>foo </strong><em><strong>bar</strong></em>'),
      (
        435,
        '**foo [*bar*](/url)**',
        '<strong>foo </strong><a href="/url"><em><strong>bar</strong></em></a>',
      ),
      (436, '__ is not an empty emphasis', '__ is not an empty emphasis'),
      (437, '____ is not an empty strong emphasis', '____ is not an empty strong emphasis'),
      (438, 'foo ***', 'foo ***'),
      (439, r'foo *\**', 'foo <em>*</em>'),
      (440, 'foo *_*', 'foo <em>_</em>'),
      (441, 'foo *****', 'foo *****'),
      (442, r'foo **\***', 'foo <strong>*</strong>'),
      (443, 'foo **_**', 'foo <strong>_</strong>'),
      (444, '**foo*', '*<em>foo</em>'),
      (445, '*foo**', '<em>foo</em>*'),
      (446, '***foo**', '*<strong>foo</strong>'),
      (447, '****foo*', '***<em>foo</em>'),
      (448, '**foo***', '<strong>foo</strong>*'),
      (449, '*foo****', '<em>foo</em>***'),
      (450, 'foo ___', 'foo ___'),
      (451, r'foo _\__', 'foo <em>_</em>'),
      (452, 'foo _*_', 'foo <em>*</em>'),
      (453, 'foo _____', 'foo _____'),
      (454, r'foo __\___', 'foo <strong>_</strong>'),
      (455, 'foo __*__', 'foo <strong>*</strong>'),
      (456, '__foo_', '_<em>foo</em>'),
      (457, '_foo__', '<em>foo</em>_'),
      (458, '___foo__', '_<strong>foo</strong>'),
      (459, '____foo_', '___<em>foo</em>'),
      (460, '__foo___', '<strong>foo</strong>_'),
      (461, '_foo____', '<em>foo</em>___'),
      (462, '**foo**', '<strong>foo</strong>'),
      (463, '*_foo_*', '<em>foo</em>'),
      (464, '__foo__', '<strong>foo</strong>'),
      (465, '_*foo*_', '<em>foo</em>'),
      (466, '****foo****', '<strong>foo</strong>'),
      (467, '____foo____', '<strong>foo</strong>'),
      (468, '******foo******', '<strong>foo</strong>'),
      (469, '***foo***', '<em><strong>foo</strong></em>'),
      (470, '_____foo_____', '<em><strong>foo</strong></em>'),
      (471, '*foo _bar* baz_', '<em>foo _bar</em> baz_'),
      (472, '*foo __bar *baz bim__ bam*', '<em>foo <strong>bar *baz bim</strong> bam</em>'),
      (473, '**foo **bar baz**', '**foo <strong>bar baz</strong>'),
      (474, '*foo *bar baz*', '*foo <em>bar baz</em>'),
      (475, '*[bar*](/url)', '*<a href="/url">bar*</a>'),
      (476, '_foo [bar_](/url)', '_foo <a href="/url">bar_</a>'),
      (480, '*a `*`*', '<em>a <code>*</code></em>'),
      (481, '_a `_`_', '<em>a <code>_</code></em>'),
    ];

    for (final (number, input, expected) in cases) {
      test('example $number: ${input.replaceAll('\n', r'\n')}', () {
        expect(_render(input), expected);
      });
    }
  });

  // CommonMark §6.2 examples that differ only because textf caps nesting at
  // two levels outside-in (TextfLimits.maxNestingDepth == 2).
  group('CommonMark §6.2 two-level nesting limit', () {
    test('example 420: third-level *baz* stays literal inside *foo **bar ...** bop*', () {
      expect(
        _render('*foo **bar *baz* bim** bop*'),
        '<em>foo <strong>bar *baz* bim</strong> bop</em>',
      );
    });

    test('example 434: third-level **baz** stays literal inside **foo *bar ...* bop**', () {
      expect(
        _render('**foo *bar **baz**\nbim* bop**'),
        '<strong>foo </strong><em><strong>bar **baz**\nbim</strong></em><strong> bop</strong>',
      );
    });
  });
}
