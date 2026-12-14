// ignore_for_file: avoid-late-keyword, avoid-non-null-assertion, no-magic-number

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/default_styles.dart';
import 'package:textf/src/core/formatting_utils.dart';
import 'package:textf/src/editing/marker_render_mode.dart';
import 'package:textf/src/editing/textf_span_builder.dart';
import 'package:textf/src/parsing/textf_parser.dart';
import 'package:textf/src/styling/textf_style_resolver.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/src/widgets/textf_options_data.dart';

void main() {
  group('Script (Superscript/Subscript) Parsing Tests', () {
    late TextfParser parser;
    final resolver = TextfStyleResolver(options: null);

    setUp(() {
      parser = TextfParser();
    });

    group('Superscript (^text^)', () {
      test('renders using Padding (Bottom) + Alignment.middle', () {
        // Use a known font size to verify padding calculation exists
        const baseStyle = TextStyle(fontSize: 20, color: Color(0xFF000000));

        final spans = parser.parse('^super^', baseStyle, resolver);

        // 1. Check structure
        expect(spans.length, 1);
        expect(spans.first, isA<WidgetSpan>());

        final widgetSpan = spans.first as WidgetSpan;

        // CRITICAL check for Selection Sort Order Fix:
        expect(
          widgetSpan.alignment,
          PlaceholderAlignment.middle,
          reason: 'Must use Alignment.middle to keep widget anchored to line center for correct selection sorting',
        );

        // 2. Check Padding Structure
        expect(widgetSpan.child, isA<Padding>());
        final paddingWidget = widgetSpan.child as Padding;
        final padding = paddingWidget.padding as EdgeInsets;

        // 3. Check Padding Direction (Superscript needs Bottom padding to push text UP relative to center)
        expect(
          padding.bottom,
          greaterThan(0),
          reason: 'Superscript requires bottom padding to visually rise',
        );
        expect(padding.top, 0.0);

        // 4. Check Inner Text
        expect(paddingWidget.child, isA<Text>());
        final innerText = (paddingWidget.child! as Text).textSpan as TextSpan?;
        expect(innerText?.text, 'super');

        // Verify font size is reduced
        const expectedFontSize = DefaultStyles.scriptFontSizeFactor * 20;
        expect(innerText?.style?.fontSize, closeTo(expectedFontSize, 0.01));
      });

      test('integrates with surrounding text', () {
        const baseStyle = TextStyle(fontSize: 16);

        final spans = parser.parse('E = mc^2^', baseStyle, resolver);

        expect(spans.length, 2);

        // "E = mc"
        expect(spans.first, isA<TextSpan>());
        expect((spans.first as TextSpan).text, 'E = mc');

        // "^2^"
        expect(spans[1], isA<WidgetSpan>());
        final widgetSpan = spans[1] as WidgetSpan;
        final padding = widgetSpan.child as Padding;
        final innerText = (padding.child! as Text).textSpan as TextSpan?;
        expect(innerText?.text, '2');
      });
    });

    group('Subscript (~text~)', () {
      test('renders using Padding (Top) + Alignment.middle', () {
        const baseStyle = TextStyle(fontSize: 20, color: Color(0xFF000000));

        final spans = parser.parse('~sub~', baseStyle, resolver);

        expect(spans.first, isA<WidgetSpan>());
        final widgetSpan = spans.first as WidgetSpan;

        // CRITICAL check for Selection Sort Order Fix:
        expect(widgetSpan.alignment, PlaceholderAlignment.middle);

        expect(widgetSpan.child, isA<Padding>());
        final paddingWidget = widgetSpan.child as Padding;
        final padding = paddingWidget.padding as EdgeInsets;

        // Check Padding Direction (Subscript needs Top padding to push text DOWN relative to center)
        expect(
          padding.top,
          greaterThan(0),
          reason: 'Subscript requires top padding to visually sink',
        );
        expect(padding.bottom, 0.0);

        // Check Font Size
        final textSpan = (paddingWidget.child! as Text).textSpan as TextSpan?;
        const expectedFontSize = DefaultStyles.scriptFontSizeFactor * 20;
        expect(textSpan?.style?.fontSize, closeTo(expectedFontSize, 0.01));
      });

      test('H~2~O example renders correctly', () {
        const baseStyle = TextStyle(fontSize: 16);

        final spans = parser.parse('H~2~O', baseStyle, resolver);

        // Expect 3 spans: H, 2, O
        expect(spans.length, 3);
        expect((spans.first as TextSpan).text, 'H');
        expect(spans[1], isA<WidgetSpan>()); // The '2'
        expect((spans.last as TextSpan).text, 'O');
      });
    });

    group('Complex & Nested Formatting', () {
      test('Bold inside Superscript (^**bold**^)', () {
        const baseStyle = TextStyle(fontSize: 16);

        final spans = parser.parse('^**bold**^', baseStyle, resolver);

        expect(spans.first, isA<WidgetSpan>());
        final widgetSpan = spans.first as WidgetSpan;
        final padding = widgetSpan.child as Padding;
        final innerText = (padding.child! as Text).textSpan as TextSpan?;

        expect(innerText?.text, 'bold');
        expect(
          innerText?.style?.fontWeight,
          FontWeight.bold,
          reason: 'Inner text should retain bold formatting',
        );
        // Size should still be scaled
        expect(innerText?.style?.fontSize, closeTo(DefaultStyles.scriptFontSizeFactor * 16, 0.01));
      });

      test('Superscript inside Bold (**^super^**)', () {
        const baseStyle = TextStyle(fontSize: 16);

        // Input: **^super^**
        final spans = parser.parse('**^super^**', baseStyle, resolver);

        expect(spans.first, isA<WidgetSpan>());
        final widgetSpan = spans.first as WidgetSpan;
        final padding = widgetSpan.child as Padding;
        final innerText = (padding.child! as Text).textSpan as TextSpan?;

        expect(innerText?.text, 'super');
        expect(
          innerText?.style?.fontWeight,
          FontWeight.bold,
          reason: 'Script should inherit surrounding bold style',
        );
      });

      test('Adjacent Superscript and Subscript', () {
        final validSpans = parser.parse('^up^~down~', const TextStyle(), resolver);
        expect(validSpans.length, 2);

        // 1. Up (Padding Bottom)
        final upSpan = validSpans.first as WidgetSpan;
        final upPadding = (upSpan.child as Padding).padding as EdgeInsets;
        expect(upPadding.bottom, greaterThan(0));

        // 2. Down (Padding Top)
        final downSpan = validSpans.last as WidgetSpan;
        final downPadding = (downSpan.child as Padding).padding as EdgeInsets;
        expect(downPadding.top, greaterThan(0));
      });
    });

    group('Customization via TextfOptions', () {
      test('Superscript uses custom style from options', () {
        const customStyle = TextStyle(color: Color(0xFFF44336));
        final spans = parser.parse(
          '^super^',
          const TextStyle(color: Color(0xFF000000)),
          TextfStyleResolver(
            options: const TextfOptionsData(superscriptStyle: customStyle),
          ),
        );

        final widgetSpan = spans.first as WidgetSpan;
        final padding = widgetSpan.child as Padding;
        final innerText = (padding.child! as Text).textSpan as TextSpan?;

        expect(innerText?.style?.color, const Color(0xFFF44336));
      });
    });

    group('No-whitespace rule', () {
      int cursorSlots(List<InlineSpan> spans) =>
          spans.fold(0, (sum, span) => sum + (span is TextSpan ? (span.text?.length ?? 0) : 1));

      test('ordinary text with two carets or tildes stays literal', () {
        const baseStyle = TextStyle(fontSize: 16);

        final caretSpans = parser.parse('x^2 + y^2', baseStyle, resolver);
        expect(caretSpans.length, 1);
        expect(caretSpans.single, isA<TextSpan>());
        expect((caretSpans.single as TextSpan).text, 'x^2 + y^2');

        final tildeSpans = parser.parse('10~20 und 30~40', baseStyle, resolver);
        expect(tildeSpans.length, 1);
        expect(tildeSpans.single, isA<TextSpan>());
        expect((tildeSpans.single as TextSpan).text, '10~20 und 30~40');
      });

      test('x^2 + y^2^ keeps leading literal and raises trailing 2', () {
        const baseStyle = TextStyle(fontSize: 16);

        final spans = parser.parse('x^2 + y^2^', baseStyle, resolver);
        expect(spans.length, 2);
        expect(spans.first, isA<TextSpan>());
        expect((spans.first as TextSpan).text, 'x^2 + y');
        expect(spans.last, isA<WidgetSpan>());
        final padding = (spans.last as WidgetSpan).child as Padding;
        expect(((padding.child! as Text).textSpan as TextSpan?)?.text, '2');
      });

      test('space, tab, LF, CR, and CRLF disqualify superscript and subscript', () {
        const baseStyle = TextStyle(fontSize: 16);
        const inputs = [
          '^a b^',
          '^a\tb^',
          '^a\nb^',
          '^a\rb^',
          '^a\r\nb^',
          '~a b~',
          '~a\tb~',
          '~a\nb~',
          '~a\rb~',
          '~a\r\nb~',
        ];

        for (final input in inputs) {
          final spans = parser.parse(input, baseStyle, resolver);
          expect(spans.whereType<WidgetSpan>(), isEmpty, reason: 'disqualified: $input');
          expect(
            spans.whereType<TextSpan>().map((s) => s.text).join(),
            input,
            reason: 'literal text: $input',
          );
        }
      });

      test('no-break space (U+00A0) inside a script is allowed', () {
        const baseStyle = TextStyle(fontSize: 16);

        for (final input in ['^a\u00A0b^', '~a\u00A0b~']) {
          final spans = parser.parse(input, baseStyle, resolver);
          expect(spans.length, 1, reason: 'single script span for $input');
          expect(spans.single, isA<WidgetSpan>(), reason: 'WidgetSpan for $input');
          final padding = (spans.single as WidgetSpan).child as Padding;
          expect(((padding.child! as Text).textSpan as TextSpan?)?.text, 'a\u00A0b');
        }
      });

      test('whitespace in link destination or title does not disqualify script', () {
        const baseStyle = TextStyle(fontSize: 20);
        final spans = parser.parse('^[1](http://a.b "Quelle eins")^', baseStyle, resolver);

        expect(spans.length, 1);
        expect(spans.single, isA<WidgetSpan>());
        final link = (spans.single as WidgetSpan).child;
        expect(link, isA<HoverableLinkSpan>());
        final hoverable = link as HoverableLinkSpan;
        expect(hoverable.initialPlainText, '1');
        expect(
          hoverable.normalStyle.fontSize,
          closeTo(DefaultStyles.scriptFontSizeFactor * 20, 0.01),
        );
      });

      test('whitespace inside nested code span or link text disqualifies script', () {
        const baseStyle = TextStyle(fontSize: 20);

        final codeSpans = parser.parse('^`a b`^', baseStyle, resolver);
        expect(codeSpans.whereType<WidgetSpan>(), isEmpty);
        expect(codeSpans.length, 3);
        expect((codeSpans.first as TextSpan).text, '^');
        expect((codeSpans[1] as TextSpan).text, 'a b');
        expect((codeSpans.last as TextSpan).text, '^');

        final linkSpans = parser.parse('^[a b](u)^', baseStyle, resolver);
        expect(linkSpans.length, 3);
        expect((linkSpans.first as TextSpan).text, '^');
        expect(linkSpans[1], isA<WidgetSpan>());
        final hoverable = (linkSpans[1] as WidgetSpan).child as HoverableLinkSpan;
        expect(hoverable.initialPlainText, 'a b');
        expect(hoverable.normalStyle.fontSize, 20);
        expect((linkSpans.last as TextSpan).text, '^');
      });

      test('whitespace inside nested bold disqualifies outer script but keeps bold', () {
        const baseStyle = TextStyle(fontSize: 16);
        final spans = parser.parse('^**a b**^', baseStyle, resolver);

        expect(spans.whereType<WidgetSpan>(), isEmpty);
        expect(spans.length, 3);
        expect((spans.first as TextSpan).text, '^');
        expect((spans[1] as TextSpan).text, 'a b');
        expect((spans[1] as TextSpan).style?.fontWeight, FontWeight.bold);
        expect((spans.last as TextSpan).text, '^');
      });

      test('stripFormatting follows the no-whitespace rule', () {
        expect(FormattingUtils.stripFormatting('x^2 + y^2'), 'x^2 + y^2');
        expect(FormattingUtils.stripFormatting('10~20 und 30~40'), '10~20 und 30~40');
        expect(FormattingUtils.stripFormatting('x^2 + y^2^'), 'x^2 + y2');
        expect(FormattingUtils.stripFormatting('H~2~O'), 'H2O');
        expect(FormattingUtils.stripFormatting('x^2^'), 'x2');
        expect(FormattingUtils.stripFormatting('^**a**^'), 'a');
        expect(FormattingUtils.stripFormatting('^a\u00A0b^'), 'a\u00A0b');
        expect(FormattingUtils.stripFormatting('^[1](http://a.b "Quelle eins")^'), '1');
        expect(FormattingUtils.stripFormatting('^`a b`^'), '^a b^');
        expect(FormattingUtils.stripFormatting('^[a b](u)^'), '^a b^');
      });

      test('editor span builder follows the rule and keeps 1:1 cursor slots', () {
        const baseStyle = TextStyle(fontSize: 16, color: Color(0xFF000000));
        final builder = TextfSpanBuilder();

        const cases = [
          'x^2 + y^2',
          '10~20 und 30~40',
          'x^2 + y^2^',
          'H~2~O',
          'x^2^',
          '^**a**^',
          '^a\u00A0b^',
          '^[1](http://a.b "Quelle eins")^',
          '^`a b`^',
          '^[a b](u)^',
        ];

        for (final input in cases) {
          for (final mode in const [MarkerRenderMode.always, MarkerRenderMode.active(0)]) {
            final spans = builder.build(input, baseStyle, resolver, renderMode: mode);
            expect(
              cursorSlots(spans),
              input.length,
              reason: '1:1 cursor slots for "$input" in $mode',
            );
          }
        }

        // Literal cases produce no script-sized spans in editor.
        for (final literal in const ['x^2 + y^2', '10~20 und 30~40']) {
          final spans = builder.build(literal, baseStyle, resolver);
          expect(spans.length, 1);
          expect((spans.single as TextSpan).text, literal);
          expect((spans.single as TextSpan).style?.fontSize, 16);
        }

        // x^2 + y^2^ keeps `x^2 + y` at base size and raises `2` as a script WidgetSpan.
        final trailingSpans = builder.build('x^2 + y^2^', baseStyle, resolver);
        expect((trailingSpans.first as TextSpan).text, 'x^2 + y');
        expect((trailingSpans.first as TextSpan).style?.fontSize, 16);
        final scriptWidgets = trailingSpans.whereType<WidgetSpan>().toList();
        expect(scriptWidgets.length, 1);
        final innerText = (scriptWidgets.single.child as Padding).child! as Text;
        expect(innerText.data, '2');
        expect(
          innerText.style?.fontSize,
          closeTo(DefaultStyles.scriptFontSizeFactor * 16, 0.01),
        );
      });
    });
  });
}
