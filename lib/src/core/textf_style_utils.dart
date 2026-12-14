import 'package:flutter/painting.dart';

/// Combines two optional text decorations into one, preventing duplicates
/// and handling null or `TextDecoration.none` gracefully.
TextDecoration? combineTextDecorations(TextDecoration? a, TextDecoration? b) {
  if (a == null || a == TextDecoration.none) return b;
  if (b == null || b == TextDecoration.none) return a;
  return a.contains(b) ? a : TextDecoration.combine([a, b]);
}

/// Merges two [TextStyle] objects with intelligent [TextDecoration] handling.
///
/// Unlike the standard [TextStyle.merge], this function prevents:
/// 1. Accidental removal of decorations: If the base has `underline | lineThrough`
///    and options adds `underline`, the result remains `underline | lineThrough`
///    (instead of being downgraded to just `underline`).
/// 2. Duplicate decorations: It checks if the decoration is already present
///    before combining.
///
/// - [baseStyle]: The style inherited from the parent span or the ambient text style.
/// - [optionsStyle]: The style defined in the current options.
TextStyle mergeTextStyles(TextStyle baseStyle, TextStyle optionsStyle) {
  // Use standard merge for properties like color, fontSize, fontWeight, etc.
  // This lets Flutter handle the heavy lifting for most attributes.
  final TextStyle merged = baseStyle.merge(optionsStyle);

  final TextDecoration? baseDeco = baseStyle.decoration;
  final TextDecoration? optionDeco = optionsStyle.decoration;

  // Case 1: Options explicitly set decoration to 'none'.
  // We want to remove all decorations. 'merged' already has this from the standard merge.
  if (optionDeco == TextDecoration.none) {
    return merged;
  }

  // Case 2: Options don't specify any decoration (null).
  // We want to keep the base decoration. 'merged' already inherited baseDeco.
  if (optionDeco == null) {
    return merged;
  }

  if (baseDeco != null && baseDeco != TextDecoration.none) {
    // Check if the base decoration already "contains" the option's decoration.
    // TextDecoration treats combinations as a bitmask.
    // If true:
    //    The option is adding a decoration that already exists (e.g., adding
    //    'underline' to text that is already 'underline' or 'underline + lineThrough').
    //
    //    Standard merge would overwrite 'baseDeco' with 'optionDeco', potentially
    //    losing other flags (like 'lineThrough').
    //    We must restore 'baseDeco' to preserve those other flags.
    // If false:
    //    The option adds a completely new decoration (e.g., adding 'lineThrough'
    //    to text that is only 'underlined').
    //    Combine them so both appear.
    return merged.copyWith(decoration: combineTextDecorations(baseDeco, optionDeco));
  }

  // Case 4: Base has no decoration, but Option does.
  // 'merged' already has 'optionDeco'.
  return merged;
}

/// Applies a link appearance style onto an inner span's style, with intelligent
/// [TextDecoration] merging.
///
/// This preserves existing decorations on the [spanStyle] (e.g., strikethrough
/// from formatted text inside a link) while adding the link's own decoration
/// (e.g., underline).
TextStyle applyLinkStyleToSpan(TextStyle spanStyle, TextStyle linkAppearance) {
  // 1. Determine Decoration (Merge logic)
  final TextDecoration? finalDecoration = combineTextDecorations(
    spanStyle.decoration,
    linkAppearance.decoration,
  );

  // 2. Determine Decoration Color and Thickness
  final Color? finalDecorationColor = linkAppearance.decorationColor ?? spanStyle.decorationColor;
  final double? finalDecorationThickness =
      linkAppearance.decorationThickness ?? spanStyle.decorationThickness;

  // 3. Construct the merged style
  return spanStyle.copyWith(
    color: linkAppearance.foreground == null ? (linkAppearance.color ?? spanStyle.color) : null,
    foreground: linkAppearance.foreground,
    decoration: finalDecoration,
    decorationColor: finalDecorationColor,
    decorationThickness: finalDecorationThickness,
  );
}
