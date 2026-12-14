// ignore_for_file: no-magic-number

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/default_styles.dart';
import 'package:textf/src/models/textf_token.dart';
import 'package:textf/src/styling/textf_palette.dart';
import 'package:textf/src/styling/textf_style_resolver.dart';
import 'package:textf/src/widgets/textf_options_data.dart';

void main() {
  const baseStyle = TextStyle(
    fontSize: 16,
    color: Color(0xFF000000),
    fontFamily: 'Roboto',
  );
  final palette = TextfPalette(baseStyle);

  const red = Color(0xFFF44336);
  const blue = Color(0xFF2196F3);
  const green = Color(0xFF4CAF50);
  const teal = Color(0xFF009688);
  const transparent = Color(0x00000000);

  group('Style options merge onto built-in defaults', () {
    group('bold, italic, boldItalic', () {
      test('boldStyle with only color keeps bold weight', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(boldStyle: TextStyle(color: red)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.bold, baseStyle, palette);

        expect(resolved.color, red);
        expect(resolved.fontWeight, FontWeight.bold);
        expect(resolved.fontSize, baseStyle.fontSize);
      });

      test('italicStyle with only color keeps italic slant', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(italicStyle: TextStyle(color: green)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.italic, baseStyle, palette);

        expect(resolved.color, green);
        expect(resolved.fontStyle, FontStyle.italic);
        expect(resolved.fontSize, baseStyle.fontSize);
      });

      test('boldItalicStyle with only color keeps bold weight and italic slant', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(boldItalicStyle: TextStyle(color: blue)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.boldItalic, baseStyle, palette);

        expect(resolved.color, blue);
        expect(resolved.fontWeight, FontWeight.bold);
        expect(resolved.fontStyle, FontStyle.italic);
        expect(resolved.fontSize, baseStyle.fontSize);
      });
    });

    group('code', () {
      test('codeStyle with only color keeps monospace font and neutral background', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(codeStyle: TextStyle(color: red)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.code, baseStyle, palette);

        expect(resolved.color, red);
        expect(resolved.fontFamily, DefaultStyles.defaultCodeFontFamily);
        expect(resolved.fontFamilyFallback, DefaultStyles.defaultCodeFontFamilyFallback);
        expect(resolved.backgroundColor, palette.codeBackground);
      });

      test('codeBackgroundColor applies with codeStyle that omits backgroundColor', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            codeBackgroundColor: teal,
            codeStyle: TextStyle(color: red),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.code, baseStyle, palette);

        expect(resolved.color, red);
        expect(resolved.backgroundColor, teal);
        expect(resolved.fontFamily, DefaultStyles.defaultCodeFontFamily);
      });

      test('codeStyle backgroundColor wins over codeBackgroundColor', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            codeBackgroundColor: teal,
            codeStyle: TextStyle(backgroundColor: red),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.code, baseStyle, palette);

        expect(resolved.backgroundColor, red);
        expect(resolved.fontFamily, DefaultStyles.defaultCodeFontFamily);
      });

      test('transparent backgroundColor removes the default code chip', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(codeStyle: TextStyle(backgroundColor: transparent)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.code, baseStyle, palette);

        expect(resolved.backgroundColor, transparent);
        expect(resolved.fontFamily, DefaultStyles.defaultCodeFontFamily);
      });
    });

    group('highlight', () {
      test('highlightStyle with only color keeps neutral highlight background', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(highlightStyle: TextStyle(color: red)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.highlight, baseStyle, palette);

        expect(resolved.color, red);
        expect(resolved.backgroundColor, palette.highlightBackground);
      });

      test('highlightColor applies with highlightStyle that omits backgroundColor', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            highlightColor: teal,
            highlightStyle: TextStyle(fontWeight: FontWeight.bold),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.highlight, baseStyle, palette);

        expect(resolved.backgroundColor, teal);
        expect(resolved.fontWeight, FontWeight.bold);
      });

      test('highlightStyle backgroundColor wins over highlightColor', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            highlightColor: teal,
            highlightStyle: TextStyle(backgroundColor: red),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.highlight, baseStyle, palette);

        expect(resolved.backgroundColor, red);
      });
    });

    group('foreground and background Paint options', () {
      test('boldStyle with foreground Paint clears color and keeps bold weight', () {
        final fg = Paint()..color = red;
        final resolver = TextfStyleResolver(
          options: TextfOptionsData(boldStyle: TextStyle(foreground: fg)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.bold, baseStyle, palette);

        expect(resolved.foreground, fg);
        expect(resolved.color, isNull);
        expect(resolved.fontWeight, FontWeight.bold);
      });

      test('codeStyle with background Paint clears default backgroundColor and keeps font', () {
        final bg = Paint()..color = teal;
        final resolver = TextfStyleResolver(
          options: TextfOptionsData(codeStyle: TextStyle(background: bg)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.code, baseStyle, palette);

        expect(resolved.background, bg);
        expect(resolved.backgroundColor, isNull);
        expect(resolved.fontFamily, DefaultStyles.defaultCodeFontFamily);
      });

      test('highlightStyle with foreground and background Paint clears colors', () {
        final fg = Paint()..color = red;
        final bg = Paint()..color = teal;
        final resolver = TextfStyleResolver(
          options: TextfOptionsData(
            highlightStyle: TextStyle(foreground: fg, background: bg),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.highlight, baseStyle, palette);

        expect(resolved.foreground, fg);
        expect(resolved.color, isNull);
        expect(resolved.background, bg);
        expect(resolved.backgroundColor, isNull);
      });
    });

    group('strikethrough and underline', () {
      test('strikethroughStyle with only color keeps lineThrough and follows color', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(strikethroughStyle: TextStyle(color: red)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.strikethrough, baseStyle, palette);

        expect(resolved.color, red);
        expect(resolved.decoration, TextDecoration.lineThrough);
        expect(resolved.decorationColor, red);
        expect(resolved.decorationThickness, DefaultStyles.defaultStrikethroughThickness);
      });

      test('strikethroughThickness applies unless strikethroughStyle sets decorationThickness', () {
        final resolverWithoutThickness = TextfStyleResolver(
          options: const TextfOptionsData(
            strikethroughThickness: 3,
            strikethroughStyle: TextStyle(color: red),
          ),
        );
        final resolvedWithout = resolverWithoutThickness.resolveStyle(
          FormatMarkerType.strikethrough,
          baseStyle,
          palette,
        );
        expect(resolvedWithout.decorationThickness, 3);
        expect(resolvedWithout.color, red);
        expect(resolvedWithout.decorationColor, red);

        final resolverWithThickness = TextfStyleResolver(
          options: const TextfOptionsData(
            strikethroughThickness: 3,
            strikethroughStyle: TextStyle(decorationThickness: 5),
          ),
        );
        final resolvedWith = resolverWithThickness.resolveStyle(
          FormatMarkerType.strikethrough,
          baseStyle,
          palette,
        );
        expect(resolvedWith.decorationThickness, 5);
      });

      test('strikethroughStyle explicit decorationColor wins over color', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            strikethroughStyle: TextStyle(color: red, decorationColor: green),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.strikethrough, baseStyle, palette);

        expect(resolved.color, red);
        expect(resolved.decorationColor, green);
      });

      test('strikethroughStyle color wins over inherited decorationColor (~~ inside ++)', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            underlineStyle: TextStyle(color: blue),
            strikethroughStyle: TextStyle(color: red),
          ),
        );

        final outer = resolver.resolveStyle(FormatMarkerType.underline, baseStyle, palette);
        expect(outer.decorationColor, blue);

        final inner = resolver.resolveStyle(FormatMarkerType.strikethrough, outer, palette);
        expect(inner.color, red);
        expect(inner.decorationColor, red);
        expect(
          inner.decoration,
          TextDecoration.combine([TextDecoration.underline, TextDecoration.lineThrough]),
        );
      });

      test('strikethroughStyle TextDecoration.none removes lineThrough', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            strikethroughStyle: TextStyle(decoration: TextDecoration.none),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.strikethrough, baseStyle, palette);

        expect(resolved.decoration, TextDecoration.none);
      });

      test('strikethroughStyle adds another decoration to lineThrough', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            strikethroughStyle: TextStyle(decoration: TextDecoration.overline),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.strikethrough, baseStyle, palette);

        expect(
          resolved.decoration,
          TextDecoration.combine([TextDecoration.lineThrough, TextDecoration.overline]),
        );
      });

      test('underlineStyle with only color keeps underline and follows color', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(underlineStyle: TextStyle(color: blue)),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.underline, baseStyle, palette);

        expect(resolved.color, blue);
        expect(resolved.decoration, TextDecoration.underline);
        expect(resolved.decorationColor, blue);
      });

      test('underlineStyle explicit decorationColor wins over color', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            underlineStyle: TextStyle(color: blue, decorationColor: green),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.underline, baseStyle, palette);

        expect(resolved.color, blue);
        expect(resolved.decorationColor, green);
      });

      test('underlineStyle color wins over inherited decorationColor (++ inside ~~)', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            strikethroughStyle: TextStyle(color: green),
            underlineStyle: TextStyle(color: blue),
          ),
        );

        final outer = resolver.resolveStyle(FormatMarkerType.strikethrough, baseStyle, palette);
        final inner = resolver.resolveStyle(FormatMarkerType.underline, outer, palette);

        expect(inner.color, blue);
        expect(inner.decorationColor, blue);
        expect(
          inner.decoration,
          TextDecoration.combine([TextDecoration.lineThrough, TextDecoration.underline]),
        );
      });

      test('underlineStyle TextDecoration.none removes underline', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            underlineStyle: TextStyle(decoration: TextDecoration.none),
          ),
        );

        final resolved = resolver.resolveStyle(FormatMarkerType.underline, baseStyle, palette);

        expect(resolved.decoration, TextDecoration.none);
      });

      test(
        'strikethroughStyle with foreground Paint keeps lineThrough and default decorationColor',
        () {
          final fg = Paint()..color = red;
          final resolver = TextfStyleResolver(
            options: TextfOptionsData(strikethroughStyle: TextStyle(foreground: fg)),
          );

          final resolved = resolver.resolveStyle(
            FormatMarkerType.strikethrough,
            baseStyle,
            palette,
          );

          expect(resolved.foreground, fg);
          expect(resolved.color, isNull);
          expect(resolved.decoration, TextDecoration.lineThrough);
          expect(resolved.decorationColor, baseStyle.color);
        },
      );
    });

    group('links and linkHoverStyle', () {
      const purple = Color(0xFF9C27B0);
      const orange = Color(0xFFFF9800);

      test('linkStyle with only color keeps underline and recolors it', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(linkStyle: TextStyle(color: red)),
        );

        final style = resolver.resolveLinkConfiguration(baseStyle).style;

        expect(style.color, red);
        expect(style.decoration, TextDecoration.underline);
        expect(style.decorationColor, red);
      });

      test('linkColor applies alongside linkStyle that sets only fontWeight', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkColor: teal,
            linkStyle: TextStyle(fontWeight: FontWeight.bold),
          ),
        );

        final style = resolver.resolveLinkConfiguration(baseStyle).style;

        expect(style.color, teal);
        expect(style.decoration, TextDecoration.underline);
        expect(style.decorationColor, teal);
        expect(style.fontWeight, FontWeight.bold);
      });

      test('linkStyle color wins over linkColor for both text and underline', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkColor: teal,
            linkStyle: TextStyle(color: red),
          ),
        );

        final style = resolver.resolveLinkConfiguration(baseStyle).style;

        expect(style.color, red);
        expect(style.decoration, TextDecoration.underline);
        expect(style.decorationColor, red);
      });

      test('linkStyle explicit decorationColor wins over linkStyle color', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkStyle: TextStyle(color: red, decorationColor: purple),
          ),
        );

        final style = resolver.resolveLinkConfiguration(baseStyle).style;

        expect(style.color, red);
        expect(style.decoration, TextDecoration.underline);
        expect(style.decorationColor, purple);
      });

      test('linkStyle TextDecoration.none removes underline and keeps link color', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkStyle: TextStyle(decoration: TextDecoration.none),
          ),
        );

        final style = resolver.resolveLinkConfiguration(baseStyle).style;

        expect(style.color, DefaultStyles.defaultLinkColor);
        expect(style.decoration, TextDecoration.none);
      });

      test('linkStyle another decoration combines with default underline', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkStyle: TextStyle(decoration: TextDecoration.overline),
          ),
        );

        final style = resolver.resolveLinkConfiguration(baseStyle).style;

        expect(
          style.decoration,
          TextDecoration.combine([TextDecoration.underline, TextDecoration.overline]),
        );
      });

      test('linkStyle color wins over inherited decorationColor (link inside ++)', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            underlineStyle: TextStyle(color: green),
            linkStyle: TextStyle(color: red),
          ),
        );

        final outer = resolver.resolveStyle(FormatMarkerType.underline, baseStyle, palette);
        final link = resolver.resolveLinkConfiguration(outer).style;

        expect(link.color, red);
        expect(link.decorationColor, red);
      });

      test('linkHoverStyle with only color updates underline color when no linkStyle', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(linkHoverStyle: TextStyle(color: red)),
        );

        final config = resolver.resolveLinkConfiguration(baseStyle);

        expect(config.style.color, DefaultStyles.defaultLinkColor);
        expect(config.style.decorationColor, DefaultStyles.defaultLinkColor);
        expect(config.hoverStyle.color, red);
        expect(config.hoverStyle.decoration, TextDecoration.underline);
        expect(config.hoverStyle.decorationColor, red);
      });

      test('linkHoverStyle with only color updates underline color when linkStyle omits decorationColor', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkStyle: TextStyle(color: orange),
            linkHoverStyle: TextStyle(color: red),
          ),
        );

        final config = resolver.resolveLinkConfiguration(baseStyle);

        expect(config.style.decorationColor, orange);
        expect(config.hoverStyle.color, red);
        expect(config.hoverStyle.decorationColor, red);
      });

      test('explicit linkStyle decorationColor wins over linkHoverStyle color', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkStyle: TextStyle(color: orange, decorationColor: purple),
            linkHoverStyle: TextStyle(color: red),
          ),
        );

        final config = resolver.resolveLinkConfiguration(baseStyle);

        expect(config.style.decorationColor, purple);
        expect(config.hoverStyle.color, red);
        expect(config.hoverStyle.decorationColor, purple);
      });

      test('explicit linkHoverStyle decorationColor wins over linkStyle decorationColor', () {
        final resolver = TextfStyleResolver(
          options: const TextfOptionsData(
            linkStyle: TextStyle(color: orange, decorationColor: purple),
            linkHoverStyle: TextStyle(color: red, decorationColor: green),
          ),
        );

        final config = resolver.resolveLinkConfiguration(baseStyle);

        expect(config.hoverStyle.color, red);
        expect(config.hoverStyle.decorationColor, green);
      });

      test('linkStyle with foreground Paint clears default color and keeps underline', () {
        final fg = Paint()..color = red;
        final resolver = TextfStyleResolver(
          options: TextfOptionsData(linkStyle: TextStyle(foreground: fg)),
        );

        final style = resolver.resolveLinkConfiguration(baseStyle).style;

        expect(style.foreground, fg);
        expect(style.color, isNull);
        expect(style.decoration, TextDecoration.underline);
        expect(style.decorationColor, DefaultStyles.defaultLinkColor);
      });

      test('linkHoverStyle with foreground Paint clears normal color and keeps underline', () {
        final hoverFg = Paint()..color = red;
        final resolver = TextfStyleResolver(
          options: TextfOptionsData(linkHoverStyle: TextStyle(foreground: hoverFg)),
        );

        final hover = resolver.resolveLinkConfiguration(baseStyle).hoverStyle;

        expect(hover.foreground, hoverFg);
        expect(hover.color, isNull);
        expect(hover.decoration, TextDecoration.underline);
      });
    });
  });
}
