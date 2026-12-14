---
name: "textf-usage"
description: "textf: inline Markdown-like text formatting for Flutter. Use when writing code with `Textf`, `TextfEditingController` or `TextfOptions`, or when a string needs bold, links or headings without a full Markdown renderer."
---

# textf

`import 'package:textf/textf.dart';` is the whole public API. textf is design-system neutral: it builds on Flutter's `widgets` layer and never reads a `Theme`.

| Goal | Use |
|---|---|
| Display formatted text | `Textf(data, …)`: every `Text` parameter, plus `placeholders`. `'…'.textf(…)` is the same call. |
| Live formatting in a text field | `TextfEditingController` as the `controller` of any `TextField` |
| Styles, colors, link callbacks | a `TextfOptions` ancestor, which configures both of the above |
| Plain text from a formatted string | `'…'.stripFormatting()`, `controller.plainText` |

## Syntax

| Format | Syntax |
|---|---|
| Bold | `**bold**` or `__bold__` |
| Italic | `*italic*` or `_italic_` |
| Bold + italic | `***both***` or `___both___` |
| Strikethrough | `~~strike~~` |
| Underline | `++underline++` |
| Highlight | `==highlight==` |
| Inline code | `` `code` `` |
| Superscript, subscript | `^super^`, `~sub~` |
| Link | `[label](url)`; CommonMark §6.3 destinations (`<…>`, balanced parens, `\`-escapes) and optional titles (`"…"`, `'…'`, `(…)`, dropped); schemes, `#`, `/`, `.`, `..`, `./`, `../`, `?` pass through unchanged, others get `https://` |
| Widget placeholder | `{key}`, with keys of letters, digits and underscores |
| Heading | `# ` through `###### ` at the start of a line (always bold by default; override via `h1Style`–`h6Style`) |
| Thematic break | a line of three or more `-`, `*` or `_` |

Any other Markdown (lists, tables, images, fenced code, HTML) renders as plain text (blockquotes are planned); a document that needs it calls for a full Markdown package.

- **Flanking**: a marker hugs its text. `*italic*` formats, `* italic *` stays literal, so `2 * 3` and `* item` are safe.
- **Scripts (`^…^`, `~…~`)**: hold no spaces, tabs or line breaks (`x^2 + y^2` and `10~20 und 30~40` stay literal). Use a no-break space (`\u00A0`) for multi-word scripts; whitespace in a link's destination or title is allowed (`^[1](https://example.com "Note 1")^`).
- **Nesting** goes two levels deep (`**bold _italic_**`); a third level renders its markers as plain text.
- **Unpaired & block boundaries**: unpaired markers render as plain text and the rest of the string still formats. Inline constructs (markers, code spans, links) also end at blank lines, ATX headings, and thematic breaks.
- **Escape** (CommonMark §2.4): a backslash before any ASCII punctuation character disappears and the character is literal (`r'\*literal\* \{not_a_key} 1\. a \| b'`); before any other character (`\d`) or inside code spans, the backslash stays. Double backslashes before punctuation in literal paths: `C:\.config` renders as `C:.config` and needs `C:\\.config`.
- **Code spans** are literal: nothing formats inside `` `…` `` and backslashes stay. Wrap a backtick in a longer run: ``` ``a`b`` ```.

## `Textf`

```dart
Textf(
  'Tap {icon} or read the [docs](https://dart.dev)',
  placeholders: {'icon': WidgetSpan(child: Icon(Icons.star, size: 16))},
)
```

- Links render as `WidgetSpan`s, so a text selection stops at them.
- Parsed spans are cached (LRU) and invalidate on their own; `Textf.clearCache()` frees the memory.

## `TextfEditingController`

```dart
final controller = TextfEditingController(
  text: 'Hello **bold**',
  markerVisibility: MarkerVisibility.whenActive, // default: always
  maxLiveFormattingLength: 5000, // the default; longer text renders plain
);
```

- `controller.text` keeps the raw markers; `controller.plainText` strips them.
- `MarkerVisibility.always` shows every marker dimmed; `whenActive` shows only the markers around the cursor. It is settable at runtime.
- The editor styles text and substitutes nothing: `{key}` stays literal, a link shows its full `[label](url)` and is not tappable, a thematic break stays dimmed marker text.
- Markers pair within one line.
- Headings need a strut that lets a line grow: `strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: false)` on the `TextField`.

## `TextfOptions`

| Group | Properties |
|---|---|
| Style options (`TextStyle?`) | `boldStyle`, `italicStyle`, `boldItalicStyle`, `strikethroughStyle`, `underlineStyle`, `highlightStyle`, `codeStyle`, `superscriptStyle`, `subscriptStyle`, `linkStyle`, `linkHoverStyle`, `h1Style`–`h6Style` |
| Color options (`Color?`) | `linkColor`, `codeBackgroundColor`, `highlightColor`, `thematicBreakColor` |
| Links | `onLinkTap(url, displayText)`, `onLinkHover(url, displayText, {required bool isHovering})`, `linkMouseCursor`, `linkAlignment` |
| Scripts (`double?`) | `scriptFontSizeFactor` (0.6), `superscriptBaselineFactor` (0.4), `subscriptBaselineFactor` (0.4) |
| Other | `strikethroughThickness` (applies unless `strikethroughStyle` sets `decorationThickness`), `thematicBreakBuilder(context)` (owns its own width) |

A **style option merges onto** the built-in default for its marker, changing only the properties it sets: `boldStyle: TextStyle(color: Colors.red)` keeps the bold weight, and `codeStyle: TextStyle(color: Colors.pink)` keeps the monospace font and chip background. For `linkStyle`, `strikethroughStyle` and `underlineStyle`, setting `color` without `decorationColor` also recolors the decoration line (`linkHoverStyle` follows the same rule unless `linkStyle` sets an explicit `decorationColor`). Pass `decoration: TextDecoration.none` to remove a link underline, or `backgroundColor: Color(0x00000000)` to remove a code chip. A **color option** is a shorthand for tinting a built-in default color.

Precedence is **per property**, highest first: style option (or `thematicBreakBuilder`) → color option → built-in default.

Nested `TextfOptions`: style options **merge** down the tree, so set only the properties that differ. Callbacks, cursors, color options and the builder take the **nearest** ancestor that sets them.

`TextfOptions.of(context)` and `maybeOf` return the merged `TextfOptionsData`.

## Colors and theme

Built-in colors derive from the surrounding text style: links are a fixed `#1A73E8` with an underline, code and highlight backgrounds are tints, code text keeps the surrounding text color. textf infers a dark surface from a light text color, so on mid-tone or gradient backgrounds set `codeBackgroundColor` and `highlightColor` yourself.

To use the app theme's colors (the 1.x behaviour), pass them once below the theme:

```dart
MaterialApp(
  builder: (context, child) {
    final theme = Theme.of(context);
    return TextfOptions(
      linkColor: theme.colorScheme.primary,
      codeBackgroundColor: theme.colorScheme.surfaceContainer,
      thematicBreakColor: theme.dividerColor,
      child: child ?? const SizedBox.shrink(),
    );
  },
)
```

With `material_ui`, import `Theme` from that package: the SDK's `Theme` class is a different one and silently returns the fallback theme.
