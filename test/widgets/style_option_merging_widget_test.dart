// ignore_for_file: no-magic-number

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/default_styles.dart';
import 'package:textf/src/styling/textf_palette.dart';
import 'package:textf/src/widgets/internal/hoverable_link_span.dart';
import 'package:textf/textf.dart';

import 'pump_textf_widget.dart';

const Color _black = Color(0xFF000000);
const Color _red = Color(0xFFF44336);
const Color _blue = Color(0xFF2196F3);
const Color _green = Color(0xFF4CAF50);
const Color _purple = Color(0xFF9C27B0);
const TextStyle _ambient = TextStyle(fontSize: 16, color: _black);

TextStyle _requireSpanStyleInTree(InlineSpan root, String text) {
  TextStyle? found;
  root.visitChildren((span) {
    if (span is TextSpan && span.text?.trim() == text) {
      found = span.style;
      return false;
    }
    return true;
  });
  final style = found;
  if (style == null) {
    fail('Expected styled TextSpan with text "$text"');
  }
  return style;
}

TextStyle _requireTextWidgetSpanStyle(WidgetTester tester, String text) {
  final textWidget = tester.widget<Text>(find.text(text));
  final span = textWidget.textSpan;
  if (span == null) {
    fail('Expected Text.rich widget for "$text"');
  }
  return _requireSpanStyleInTree(span, text);
}

void main() {
  final palette = TextfPalette(_ambient);

  group('Textf widget: color-only style options preserve built-in defaults', () {
    testWidgets('all inline markers and headings keep built-in defaults in Textf', (tester) async {
      await tester.pumpWidget(
        neutralTestApp(
          child: const DefaultTextStyle(
            style: _ambient,
            child: TextfOptions(
              boldStyle: TextStyle(color: _red),
              italicStyle: TextStyle(color: _red),
              boldItalicStyle: TextStyle(color: _red),
              strikethroughStyle: TextStyle(color: _red),
              underlineStyle: TextStyle(color: _blue),
              highlightStyle: TextStyle(color: _red),
              codeStyle: TextStyle(color: _red),
              linkStyle: TextStyle(color: _green),
              superscriptStyle: TextStyle(color: _red),
              subscriptStyle: TextStyle(color: _red),
              h1Style: TextStyle(color: _purple),
              child: Textf(
                '# head\n'
                '**bold** *ital* ***both*** ~~strike~~ ++under++ ==mark== `code` '
                '[link](https://example.com) ^sup^ ~sub~',
              ),
            ),
          ),
        ),
      );

      final head = renderedSpanStyle(tester, 'head');
      expect(head.color, _purple);
      expect(head.fontSize, 32);
      expect(head.fontWeight, FontWeight.bold);

      final bold = renderedSpanStyle(tester, 'bold');
      expect(bold.color, _red);
      expect(bold.fontWeight, FontWeight.bold);

      final ital = renderedSpanStyle(tester, 'ital');
      expect(ital.color, _red);
      expect(ital.fontStyle, FontStyle.italic);

      final both = renderedSpanStyle(tester, 'both');
      expect(both.color, _red);
      expect(both.fontWeight, FontWeight.bold);
      expect(both.fontStyle, FontStyle.italic);

      final strike = renderedSpanStyle(tester, 'strike');
      expect(strike.color, _red);
      expect(strike.decoration, TextDecoration.lineThrough);
      expect(strike.decorationColor, _red);
      expect(strike.decorationThickness, DefaultStyles.defaultStrikethroughThickness);

      final under = renderedSpanStyle(tester, 'under');
      expect(under.color, _blue);
      expect(under.decoration, TextDecoration.underline);
      expect(under.decorationColor, _blue);

      final mark = renderedSpanStyle(tester, 'mark');
      expect(mark.color, _red);
      expect(mark.backgroundColor, palette.highlightBackground);

      final code = renderedSpanStyle(tester, 'code');
      expect(code.color, _red);
      expect(code.fontFamily, DefaultStyles.defaultCodeFontFamily);
      expect(code.backgroundColor, palette.codeBackground);

      final link = tester.widget<HoverableLinkSpan>(find.byType(HoverableLinkSpan)).normalStyle;
      expect(link.color, _green);
      expect(link.decoration, TextDecoration.underline);
      expect(link.decorationColor, _green);

      final supStyle = _requireTextWidgetSpanStyle(tester, 'sup');
      expect(supStyle.color, _red);
      expect(supStyle.fontSize, DefaultStyles.scriptFontSizeFactor * 16);

      final subStyle = _requireTextWidgetSpanStyle(tester, 'sub');
      expect(subStyle.color, _red);
      expect(subStyle.fontSize, DefaultStyles.scriptFontSizeFactor * 16);
    });

    testWidgets('nested ~~ inside ++ uses inner strikethroughStyle color for decorationColor', (
      tester,
    ) async {
      await tester.pumpWidget(
        neutralTestApp(
          child: const DefaultTextStyle(
            style: _ambient,
            child: TextfOptions(
              underlineStyle: TextStyle(color: _blue),
              strikethroughStyle: TextStyle(color: _red),
              child: Textf('++outer ~~inner~~++'),
            ),
          ),
        ),
      );

      final inner = renderedSpanStyle(tester, 'inner');
      expect(inner.color, _red);
      expect(inner.decorationColor, _red);
      expect(
        inner.decoration,
        TextDecoration.combine([TextDecoration.underline, TextDecoration.lineThrough]),
      );
    });

    testWidgets('linkHoverStyle with only color updates underline color on hover', (tester) async {
      await tester.pumpWidget(
        neutralTestApp(
          child: const Center(
            child: DefaultTextStyle(
              style: _ambient,
              child: TextfOptions(
                linkHoverStyle: TextStyle(color: _red),
                child: Textf('[hover me](https://example.com)'),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(find.text('hover me')));
      await tester.pump();

      final hoveredStyle = _requireTextWidgetSpanStyle(tester, 'hover me');
      expect(hoveredStyle.color, _red);
      expect(hoveredStyle.decoration, TextDecoration.underline);
      expect(hoveredStyle.decorationColor, _red);
    });

    testWidgets('linkHoverStyle with foreground Paint renders on hover without error', (
      tester,
    ) async {
      final hoverFg = Paint()..color = _red;

      await tester.pumpWidget(
        neutralTestApp(
          child: Center(
            child: DefaultTextStyle(
              style: _ambient,
              child: TextfOptions(
                linkHoverStyle: TextStyle(foreground: hoverFg),
                child: const Textf('[hover paint](https://example.com)'),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      await gesture.moveTo(tester.getCenter(find.text('hover paint')));
      await tester.pump();

      final hoveredStyle = _requireTextWidgetSpanStyle(tester, 'hover paint');
      expect(hoveredStyle.foreground, hoverFg);
      expect(hoveredStyle.color, isNull);
      expect(hoveredStyle.decoration, TextDecoration.underline);
    });
  });

  group('TextfEditingController: color-only style options preserve built-in defaults', () {
    testWidgets('all markers keep built-in defaults in the editor', (tester) async {
      final controller = TextfEditingController(
        text:
            '# head\n'
            '**bold** *ital* ***both*** ~~strike~~ ++under++ ==mark== `code` '
            '[link](https://example.com) ^s^ ~b~',
      );
      addTearDown(controller.dispose);

      TextSpan? captured;

      await tester.pumpWidget(
        neutralTestApp(
          child: DefaultTextStyle(
            style: _ambient,
            child: TextfOptions(
              boldStyle: const TextStyle(color: _red),
              italicStyle: const TextStyle(color: _red),
              boldItalicStyle: const TextStyle(color: _red),
              strikethroughStyle: const TextStyle(color: _red),
              underlineStyle: const TextStyle(color: _blue),
              highlightStyle: const TextStyle(color: _red),
              codeStyle: const TextStyle(color: _red),
              linkStyle: const TextStyle(color: _green),
              superscriptStyle: const TextStyle(color: _red),
              subscriptStyle: const TextStyle(color: _red),
              h1Style: const TextStyle(color: _purple),
              child: Builder(
                builder: (context) {
                  captured = controller.buildTextSpan(
                    context: context,
                    style: _ambient,
                    withComposing: false,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );

      final built = captured;
      if (built == null) {
        fail('Expected controller.buildTextSpan to run');
      }

      final head = _requireSpanStyleInTree(built, 'head');
      expect(head.color, _purple);
      expect(head.fontSize, 32);
      expect(head.fontWeight, FontWeight.bold);

      final bold = _requireSpanStyleInTree(built, 'bold');
      expect(bold.color, _red);
      expect(bold.fontWeight, FontWeight.bold);

      final ital = _requireSpanStyleInTree(built, 'ital');
      expect(ital.color, _red);
      expect(ital.fontStyle, FontStyle.italic);

      final both = _requireSpanStyleInTree(built, 'both');
      expect(both.color, _red);
      expect(both.fontWeight, FontWeight.bold);
      expect(both.fontStyle, FontStyle.italic);

      final strike = _requireSpanStyleInTree(built, 'strike');
      expect(strike.color, _red);
      expect(strike.decoration, TextDecoration.lineThrough);
      expect(strike.decorationColor, _red);
      expect(strike.decorationThickness, DefaultStyles.defaultStrikethroughThickness);

      final under = _requireSpanStyleInTree(built, 'under');
      expect(under.color, _blue);
      expect(under.decoration, TextDecoration.underline);
      expect(under.decorationColor, _blue);

      final mark = _requireSpanStyleInTree(built, 'mark');
      expect(mark.color, _red);
      expect(mark.backgroundColor, palette.highlightBackground);

      final code = _requireSpanStyleInTree(built, 'code');
      expect(code.color, _red);
      expect(code.fontFamily, DefaultStyles.defaultCodeFontFamily);
      expect(code.backgroundColor, palette.codeBackground);

      final link = _requireSpanStyleInTree(built, 'link');
      expect(link.color, _green);
      expect(link.decoration, TextDecoration.underline);
      expect(link.decorationColor, _green);

      // Script spans in the editor are WidgetSpans containing Padding -> Text.
      final scriptTexts = <String, TextStyle>{};
      built.visitChildren((span) {
        if (span case WidgetSpan(child: Padding(child: Text(:final data?, :final style?)))) {
          scriptTexts[data] = style;
        }
        return true;
      });
      expect(scriptTexts['s']?.color, _red);
      expect(scriptTexts['s']?.fontSize, DefaultStyles.scriptFontSizeFactor * 16);
      expect(scriptTexts['b']?.color, _red);
      expect(scriptTexts['b']?.fontSize, DefaultStyles.scriptFontSizeFactor * 16);
    });
  });
}
