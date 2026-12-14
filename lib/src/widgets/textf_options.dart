import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/textf_style_utils.dart';
import 'textf_options_data.dart';

/// An internal InheritedWidget that securely passes the O(1) pre-merged data down the tree.
class _TextfOptionsScope extends InheritedWidget {
  const new({
    required this.data,
    required super.child,
  });

  final TextfOptionsData data;

  @override
  bool updateShouldNotify(_TextfOptionsScope oldWidget) => data != oldWidget.data;
}

/// Configuration options for Textf widgets within a specific scope.
///
/// This widget pre-merges its properties with any ancestor `TextfOptions`
/// when it is built. This guarantees O(1) style resolution for all descendant
/// `Textf` widgets, preventing list-scrolling jank.
///
/// ## Inheritance Logic
/// - **Styles** are merged (Parent styles are kept, but overridden by child properties).
/// - **Callbacks and values** use a "nearest ancestor wins" strategy.
/// - **Color options** ([linkColor], [codeBackgroundColor], [highlightColor],
///   [thematicBreakColor]) also use "nearest ancestor wins". They tint the built-in
///   defaults; any property set on the matching style option (or
///   [thematicBreakBuilder]) takes precedence over them.
class TextfOptions extends StatelessWidget {
  /// Creates a new TextfOptions instance to provide configuration down the tree.
  /// All properties are optional and will be merged with ancestors if not null.
  const new({
    required this.child,
    super.key,
    this.onLinkTap,
    this.onLinkHover,
    this.linkMouseCursor,
    this.linkStyle,
    this.linkAlignment,
    this.linkHoverStyle,
    this.boldStyle,
    this.italicStyle,
    this.boldItalicStyle,
    this.strikethroughStyle,
    this.codeStyle,
    this.strikethroughThickness,
    this.underlineStyle,
    this.highlightStyle,
    this.superscriptStyle,
    this.subscriptStyle,
    this.superscriptBaselineFactor,
    this.subscriptBaselineFactor,
    this.scriptFontSizeFactor,
    this.h1Style,
    this.h2Style,
    this.h3Style,
    this.h4Style,
    this.h5Style,
    this.h6Style,
    this.thematicBreakBuilder,
    this.linkColor,
    this.codeBackgroundColor,
    this.highlightColor,
    this.thematicBreakColor,
  });

  /// The child subtree that will have access to the merged TextfOptions configuration.
  final Widget child;

  /// Callback function executed when tapping or clicking on a link.
  /// Provides the resolved `url` and the raw `displayText` including any
  /// original formatting markers (e.g., `**bold link**`).
  final void Function(String url, String displayText)? onLinkTap;

  /// Callback function executed when the mouse pointer enters or exits a link.
  /// Provides the resolved `url`, the raw `displayText`, and the hover state
  /// (`isHovering` is `true` on enter, `false` on exit).
  final void Function(String url, String displayText, {required bool isHovering})? onLinkHover;

  /// The [MouseCursor] to display when hovering over a link.
  final MouseCursor? linkMouseCursor;

  /// Custom alignment for link widgets.
  ///
  /// Defaults to [PlaceholderAlignment.baseline] if not specified.
  final PlaceholderAlignment? linkAlignment;

  /// A specific thickness for the strikethrough line decoration.
  ///
  /// Applies unless [strikethroughStyle] sets `decorationThickness`.
  final double? strikethroughThickness;

  /// Custom baseline offset factor for superscript text.
  ///
  /// Determines the vertical offset magnitude relative to the font size.
  /// The value is treated as an absolute offset; superscript is always raised.
  ///
  /// If null, defaults to 0.4.
  final double? superscriptBaselineFactor;

  /// Custom baseline offset factor for subscript text.
  ///
  /// Determines the vertical offset magnitude relative to the font size.
  /// The value is treated as an absolute offset; subscript is always lowered.
  ///
  /// If null, defaults to 0.4.
  final double? subscriptBaselineFactor;

  /// Custom font size scaling factor for both superscript and subscript text.
  ///
  /// Multiplies the base font size by this factor.
  /// For example, `0.6` means the script text will be 60% the size of the body text.
  ///
  /// If null, defaults to 0.6.
  final double? scriptFontSizeFactor;

  /// The [TextStyle] for link text (`[text](url)`) in its normal (non-hovered) state.
  ///
  /// Merged onto the built-in link style (default link color or [linkColor], and
  /// underline). Setting `color` without `decorationColor` also updates the
  /// underline color. Pass `decoration: TextDecoration.none` to remove the underline.
  final TextStyle? linkStyle;

  /// The [TextStyle] for link text when hovered.
  ///
  /// Merged on top of the link's resolved normal style. Setting `color` without
  /// `decorationColor` also updates the underline color unless [linkStyle] sets
  /// an explicit `decorationColor`.
  final TextStyle? linkHoverStyle;

  /// The [TextStyle] for bold text (`**bold**` or `__bold__`).
  /// Merged onto the built-in bold default if provided.
  final TextStyle? boldStyle;

  /// The [TextStyle] for italic text (`*italic*` or `_italic_`).
  /// Merged onto the built-in italic default if provided.
  final TextStyle? italicStyle;

  /// The [TextStyle] for bold and italic text (`***both***` or `___both___`).
  /// Merged onto the built-in bold-italic default if provided.
  final TextStyle? boldItalicStyle;

  /// The [TextStyle] for strikethrough text (`~~strike~~`).
  ///
  /// Merged onto the built-in strikethrough default if provided. Setting `color`
  /// without `decorationColor` also updates the strikethrough line color.
  final TextStyle? strikethroughStyle;

  /// The [TextStyle] for inline code text (`` `code` ``).
  ///
  /// Merged onto the built-in code default (monospace font and chip background)
  /// if provided. Pass a transparent `backgroundColor` to remove the chip.
  final TextStyle? codeStyle;

  /// The [TextStyle] for underlined text (`++underline++`).
  ///
  /// Merged onto the built-in underline default if provided. Setting `color`
  /// without `decorationColor` also updates the underline color.
  final TextStyle? underlineStyle;

  /// The [TextStyle] for highlighted text (`==highlight==`).
  /// Merged onto the built-in highlight default if provided.
  final TextStyle? highlightStyle;

  /// The [TextStyle] for superscript text (`^superscript^`).
  /// Merged onto the built-in superscript default if provided.
  final TextStyle? superscriptStyle;

  /// The [TextStyle] for subscript text (`~subscript~`).
  /// Merged onto the built-in subscript default if provided.
  final TextStyle? subscriptStyle;

  /// The [TextStyle] for level-1 headings (`# H1`). Merged onto the built-in heading default.
  final TextStyle? h1Style;

  /// The [TextStyle] for level-2 headings (`## H2`). Merged onto the built-in heading default.
  final TextStyle? h2Style;

  /// The [TextStyle] for level-3 headings (`### H3`). Merged onto the built-in heading default.
  final TextStyle? h3Style;

  /// The [TextStyle] for level-4 headings (`#### H4`). Merged onto the built-in heading default.
  final TextStyle? h4Style;

  /// The [TextStyle] for level-5 headings (`##### H5`). Merged onto the built-in heading default.
  final TextStyle? h5Style;

  /// The [TextStyle] for level-6 headings (`###### H6`). Merged onto the built-in heading default.
  final TextStyle? h6Style;

  /// Builds the widget rendered for a thematic break (`---`, `***`, `___`).
  ///
  /// Supplying a builder overrides the guarded full-width default rule. The
  /// builder owns the widget's appearance and its own width behaviour, so —
  /// unlike the default — it carries no unbounded-width guard.
  ///
  /// Resolved with a "nearest ancestor wins" strategy, like the other callbacks
  /// and values.
  final Widget Function(BuildContext context)? thematicBreakBuilder;

  /// {@template textf.options.linkColor}
  /// The color of link text (`[text](url)`).
  ///
  /// This is a color option: it tints the built-in link style while keeping
  /// link typography and the default underline, and the underline takes on
  /// this color too. [linkStyle] and [linkHoverStyle] merge on top of it.
  ///
  /// Precedence is per property: if [linkStyle] sets `color` (or `foreground`),
  /// that takes precedence over `linkColor`, while a [linkStyle] that sets only
  /// non-color properties (such as `fontWeight`) combines with `linkColor`.
  ///
  /// The color is used verbatim, including its alpha channel. If null, links use the
  /// built-in accessible link blue, which does not depend on the surrounding colors.
  ///
  /// Resolved with a "nearest ancestor wins" strategy.
  /// {@endtemplate}
  final Color? linkColor;

  /// {@template textf.options.codeBackgroundColor}
  /// The background color of inline code (`` `code` ``).
  ///
  /// This is a color option: it tints the built-in code chip while keeping the
  /// monospace font family, its fallback font list, and the code text color.
  ///
  /// Precedence is per property: if [codeStyle] sets `backgroundColor` (or
  /// `background`), that takes precedence over `codeBackgroundColor`, while a
  /// [codeStyle] that omits the background combines with `codeBackgroundColor`.
  ///
  /// The color is used verbatim, including its alpha channel. If null, code gets a
  /// faint tint of the surrounding text color, stronger on dark surfaces than on light
  /// ones. The surface is assumed from the text color, so set this option where that
  /// guess is wrong, such as on mid-tone or gradient backgrounds.
  ///
  /// Resolved with a "nearest ancestor wins" strategy.
  /// {@endtemplate}
  final Color? codeBackgroundColor;

  /// {@template textf.options.highlightColor}
  /// The background color of highlighted text (`==highlight==`).
  ///
  /// This is a color option: it tints the built-in highlight background while
  /// keeping the built-in highlight text color and typography.
  ///
  /// Precedence is per property: if [highlightStyle] sets `backgroundColor` (or
  /// `background`), that takes precedence over `highlightColor`, while a
  /// [highlightStyle] that omits the background combines with `highlightColor`.
  ///
  /// The color is used verbatim, including its alpha channel. If null, highlights get
  /// a translucent yellow, chosen for light or dark surfaces from the surrounding text
  /// color.
  ///
  /// Resolved with a "nearest ancestor wins" strategy.
  /// {@endtemplate}
  final Color? highlightColor;

  /// {@template textf.options.thematicBreakColor}
  /// The color of the default rule drawn for a thematic break (`---`, `***`, `___`).
  ///
  /// This is a color option: it recolors the built-in rule only. The rule's thickness
  /// and full-width layout are kept.
  ///
  /// [thematicBreakBuilder] takes precedence. When it is set, it replaces the default
  /// rule and this color is not applied.
  ///
  /// The color is used verbatim, including its alpha channel. If null, the rule uses
  /// the surrounding text color at 20% opacity.
  ///
  /// Resolved with a "nearest ancestor wins" strategy.
  /// {@endtemplate}
  final Color? thematicBreakColor;

  /// Finds the nearest pre-merged [TextfOptionsData] ancestor in the widget tree.
  static TextfOptionsData? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_TextfOptionsScope>()?.data;
  }

  /// Finds the nearest pre-merged [TextfOptionsData] ancestor and establishes a dependency.
  static TextfOptionsData of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_TextfOptionsScope>();
    if (scope == null) {
      throw FlutterError(
        'No TextfOptions found in context. To use TextfOptions.of, a TextfOptions widget must be an ancestor of the calling widget.',
      );
    }
    return scope.data;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ObjectFlagProperty<void Function(String, String)?>.has(
          'onLinkTap',
          onLinkTap,
        ),
      )
      ..add(
        ObjectFlagProperty<void Function(String, String, {required bool isHovering})?>.has(
          'onLinkHover',
          onLinkHover,
        ),
      )
      ..add(
        DiagnosticsProperty<MouseCursor?>(
          'linkMouseCursor',
          linkMouseCursor,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<PlaceholderAlignment?>(
          'linkAlignment',
          linkAlignment,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<TextStyle?>('boldStyle', boldStyle, defaultValue: null))
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'italicStyle',
          italicStyle,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'boldItalicStyle',
          boldItalicStyle,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'strikethroughStyle',
          strikethroughStyle,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<TextStyle?>('codeStyle', codeStyle, defaultValue: null))
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'underlineStyle',
          underlineStyle,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'highlightStyle',
          highlightStyle,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'superscriptStyle',
          superscriptStyle,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'subscriptStyle',
          subscriptStyle,
          defaultValue: null,
        ),
      )
      ..add(DiagnosticsProperty<TextStyle?>('h1Style', h1Style, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle?>('h2Style', h2Style, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle?>('h3Style', h3Style, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle?>('h4Style', h4Style, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle?>('h5Style', h5Style, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle?>('h6Style', h6Style, defaultValue: null))
      ..add(DiagnosticsProperty<TextStyle?>('linkStyle', linkStyle, defaultValue: null))
      ..add(
        DiagnosticsProperty<TextStyle?>(
          'linkHoverStyle',
          linkHoverStyle,
          defaultValue: null,
        ),
      )
      ..add(
        DoubleProperty(
          'scriptFontSizeFactor',
          scriptFontSizeFactor,
          defaultValue: null,
        ),
      )
      ..add(
        DoubleProperty(
          'superscriptBaselineFactor',
          superscriptBaselineFactor,
          defaultValue: null,
        ),
      )
      ..add(
        DoubleProperty(
          'subscriptBaselineFactor',
          subscriptBaselineFactor,
          defaultValue: null,
        ),
      )
      ..add(
        DoubleProperty(
          'strikethroughThickness',
          strikethroughThickness,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<Widget Function(BuildContext)?>.has(
          'thematicBreakBuilder',
          thematicBreakBuilder,
        ),
      )
      ..add(ColorProperty('linkColor', linkColor, defaultValue: null))
      ..add(ColorProperty('codeBackgroundColor', codeBackgroundColor, defaultValue: null))
      ..add(ColorProperty('highlightColor', highlightColor, defaultValue: null))
      ..add(ColorProperty('thematicBreakColor', thematicBreakColor, defaultValue: null));
  }

  @override
  Widget build(BuildContext context) {
    // 1. Fetch the parent's already-merged data in O(1) time
    final parent = maybeOf(context);

    // 2. Pre-merge styles and properties (This happens only once when this widget builds)
    final mergedData = TextfOptionsData(
      // Nearest wins for non-styles
      onLinkTap: onLinkTap ?? parent?.onLinkTap,
      onLinkHover: onLinkHover ?? parent?.onLinkHover,
      linkMouseCursor: linkMouseCursor ?? parent?.linkMouseCursor,
      linkAlignment: linkAlignment ?? parent?.linkAlignment,
      strikethroughThickness: strikethroughThickness ?? parent?.strikethroughThickness,
      superscriptBaselineFactor: superscriptBaselineFactor ?? parent?.superscriptBaselineFactor,
      subscriptBaselineFactor: subscriptBaselineFactor ?? parent?.subscriptBaselineFactor,
      scriptFontSizeFactor: scriptFontSizeFactor ?? parent?.scriptFontSizeFactor,
      thematicBreakBuilder: thematicBreakBuilder ?? parent?.thematicBreakBuilder,
      linkColor: linkColor ?? parent?.linkColor,
      codeBackgroundColor: codeBackgroundColor ?? parent?.codeBackgroundColor,
      highlightColor: highlightColor ?? parent?.highlightColor,
      thematicBreakColor: thematicBreakColor ?? parent?.thematicBreakColor,

      // Intelligent merge for styles (Child overrides parent)
      linkStyle: _merge(parent?.linkStyle, linkStyle),
      linkHoverStyle: _merge(parent?.linkHoverStyle, linkHoverStyle),
      boldStyle: _merge(parent?.boldStyle, boldStyle),
      italicStyle: _merge(parent?.italicStyle, italicStyle),
      boldItalicStyle: _merge(parent?.boldItalicStyle, boldItalicStyle),
      strikethroughStyle: _merge(parent?.strikethroughStyle, strikethroughStyle),
      codeStyle: _merge(parent?.codeStyle, codeStyle),
      underlineStyle: _merge(parent?.underlineStyle, underlineStyle),
      highlightStyle: _merge(parent?.highlightStyle, highlightStyle),
      superscriptStyle: _merge(parent?.superscriptStyle, superscriptStyle),
      subscriptStyle: _merge(parent?.subscriptStyle, subscriptStyle),
      h1Style: _merge(parent?.h1Style, h1Style),
      h2Style: _merge(parent?.h2Style, h2Style),
      h3Style: _merge(parent?.h3Style, h3Style),
      h4Style: _merge(parent?.h4Style, h4Style),
      h5Style: _merge(parent?.h5Style, h5Style),
      h6Style: _merge(parent?.h6Style, h6Style),
    );

    // 3. Provide the pre-merged O(1) object down the tree
    return _TextfOptionsScope(
      data: mergedData,
      child: child,
    );
  }

  static TextStyle? _merge(TextStyle? parentStyle, TextStyle? childStyle) {
    if (parentStyle == null) return childStyle;
    if (childStyle == null) return parentStyle;
    return mergeTextStyles(parentStyle, childStyle);
  }
}
