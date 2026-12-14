// ignore_for_file: no-magic-number, avoid-non-null-assertion

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold, TextField;
import 'package:textf/textf.dart';

import 'pump_textf_widget.dart';

const String _allSixHeadings =
    '# Level 1\n'
    '## Level 2\n'
    '### Level 3\n'
    '#### Level 4\n'
    '##### Level 5\n'
    '###### Level 6';

const List<double> _expectedSizeFactors = <double>[
  2,
  1.5,
  1.33,
  1.14,
  1.07,
  1,
];

const double _expectedLineHeight = 1.2;

/// Returns the effective [TextStyle] of the first [TextSpan] whose trimmed text
/// equals [needle] inside the [EditableText] rendered in the tree.
TextStyle _editableSpanStyle(WidgetTester tester, String needle) {
  final editable = tester.state<EditableTextState>(find.byType(EditableText));
  final TextSpan root = editable.widget.controller.buildTextSpan(
    context: editable.context,
    style: editable.widget.style,
    withComposing: false,
  );

  TextStyle? found;
  void walk(InlineSpan span, TextStyle inherited) {
    if (found != null) return;
    if (span is TextSpan) {
      final TextStyle merged = span.style == null ? inherited : inherited.merge(span.style);
      if (span.text?.trim() == needle) {
        found = merged;
        return;
      }
      for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
        walk(child, merged);
      }
    }
  }

  walk(root, editable.widget.style);
  expect(found, isNotNull, reason: 'No EditableText span with text "$needle"');
  return found ?? const TextStyle();
}

void main() {
  group('Headings are bold under every design system', () {
    group('under Material ambient text style (material_ui)', () {
      testWidgets('Textf renders all six heading levels bold with expected sizes and line height', (
        tester,
      ) async {
        double ambientFontSize = 14;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  final ambient = DefaultTextStyle.of(context).style;
                  // Sanity check: Material's ambient style explicitly sets normal weight.
                  expect(ambient.fontWeight, FontWeight.w400);
                  ambientFontSize = ambient.fontSize ?? 14.0;
                  return const Textf(_allSixHeadings);
                },
              ),
            ),
          ),
        );

        for (var level = 1; level <= 6; level++) {
          final style = renderedSpanStyle(tester, 'Level $level');
          expect(
            style.fontWeight,
            FontWeight.bold,
            reason: 'H$level should be bold under Material ambient style',
          );
          expect(
            style.fontSize,
            closeTo(ambientFontSize * _expectedSizeFactors[level - 1], 0.001),
            reason: 'H$level font size should remain unchanged',
          );
          expect(
            style.height,
            _expectedLineHeight,
            reason: 'H$level line height should remain unchanged',
          );
        }
      });

      testWidgets(
        'TextfEditingController renders all six heading levels bold in a Material TextField',
        (
          tester,
        ) async {
          final controller = TextfEditingController(text: _allSixHeadings);
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: TextField(controller: controller, maxLines: null),
              ),
            ),
          );

          final editable = tester.widget<EditableText>(find.byType(EditableText));
          // Sanity check: Material TextField's effective style has an explicit normal weight.
          expect(editable.style.fontWeight, FontWeight.w400);
          final double baseSize = editable.style.fontSize ?? 14.0;

          for (var level = 1; level <= 6; level++) {
            final style = _editableSpanStyle(tester, 'Level $level');
            expect(
              style.fontWeight,
              FontWeight.bold,
              reason: 'Editor H$level should be bold under Material TextField',
            );
            expect(
              style.fontSize,
              closeTo(baseSize * _expectedSizeFactors[level - 1], 0.001),
              reason: 'Editor H$level font size should remain unchanged',
            );
            expect(
              style.height,
              _expectedLineHeight,
              reason: 'Editor H$level line height should remain unchanged',
            );
          }
        },
      );

      testWidgets('h1Style with FontWeight.w400 overrides default bold to normal weight', (
        tester,
      ) async {
        const double baseSize = 16;
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: TextfOptions(
                h1Style: TextStyle(fontWeight: FontWeight.w400),
                child: Textf('# Normal Weight Heading', style: TextStyle(fontSize: baseSize)),
              ),
            ),
          ),
        );

        final style = renderedSpanStyle(tester, 'Normal Weight Heading');
        expect(style.fontWeight, FontWeight.w400);
        expect(style.fontSize, closeTo(baseSize * _expectedSizeFactors.first, 0.001));
        expect(style.height, _expectedLineHeight);
      });
    });

    group('without Material (neutralTestApp)', () {
      testWidgets('Textf renders all six heading levels bold even when style sets a weight', (
        tester,
      ) async {
        const double baseSize = 16;
        await tester.pumpWidget(
          neutralTestApp(
            child: const Textf(
              _allSixHeadings,
              style: TextStyle(fontSize: baseSize, fontWeight: FontWeight.w400),
            ),
          ),
        );

        for (var level = 1; level <= 6; level++) {
          final style = renderedSpanStyle(tester, 'Level $level');
          expect(
            style.fontWeight,
            FontWeight.bold,
            reason: 'H$level should be bold without Material even with explicit base weight',
          );
          expect(
            style.fontSize,
            closeTo(baseSize * _expectedSizeFactors[level - 1], 0.001),
            reason: 'H$level font size should remain unchanged',
          );
          expect(
            style.height,
            _expectedLineHeight,
            reason: 'H$level line height should remain unchanged',
          );
        }
      });

      testWidgets('TextfEditingController renders all six heading levels bold in EditableText', (
        tester,
      ) async {
        const double baseSize = 16;
        final controller = TextfEditingController(text: _allSixHeadings);
        final focusNode = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          neutralTestApp(
            child: EditableText(
              controller: controller,
              focusNode: focusNode,
              style: const TextStyle(
                fontSize: baseSize,
                fontWeight: FontWeight.w400,
                color: Color(0xFF000000),
              ),
              cursorColor: const Color(0xFF000000),
              backgroundCursorColor: const Color(0xFF888888),
              maxLines: null,
            ),
          ),
        );

        for (var level = 1; level <= 6; level++) {
          final style = _editableSpanStyle(tester, 'Level $level');
          expect(
            style.fontWeight,
            FontWeight.bold,
            reason: 'Editor H$level should be bold without Material',
          );
          expect(
            style.fontSize,
            closeTo(baseSize * _expectedSizeFactors[level - 1], 0.001),
            reason: 'Editor H$level font size should remain unchanged',
          );
          expect(
            style.height,
            _expectedLineHeight,
            reason: 'Editor H$level line height should remain unchanged',
          );
        }
      });

      testWidgets('h1Style with FontWeight.w400 overrides default bold in Textf and editor', (
        tester,
      ) async {
        const double baseSize = 16;
        final controller = TextfEditingController(text: '# Normal Editor Heading');
        final focusNode = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          neutralTestApp(
            child: TextfOptions(
              h1Style: const TextStyle(fontWeight: FontWeight.w400),
              child: Column(
                children: [
                  const Textf('# Normal Display Heading', style: TextStyle(fontSize: baseSize)),
                  EditableText(
                    controller: controller,
                    focusNode: focusNode,
                    style: const TextStyle(fontSize: baseSize, color: Color(0xFF000000)),
                    cursorColor: const Color(0xFF000000),
                    backgroundCursorColor: const Color(0xFF888888),
                  ),
                ],
              ),
            ),
          ),
        );

        final displayStyle = renderedSpanStyle(tester, 'Normal Display Heading');
        expect(displayStyle.fontWeight, FontWeight.w400);
        expect(displayStyle.fontSize, closeTo(baseSize * _expectedSizeFactors.first, 0.001));
        expect(displayStyle.height, _expectedLineHeight);

        final editorStyle = _editableSpanStyle(tester, 'Normal Editor Heading');
        expect(editorStyle.fontWeight, FontWeight.w400);
        expect(editorStyle.fontSize, closeTo(baseSize * _expectedSizeFactors.first, 0.001));
        expect(editorStyle.height, _expectedLineHeight);
      });
    });
  });
}
