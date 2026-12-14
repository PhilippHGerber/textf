# Changelog

All notable changes to the `textf` package will be documented in this file.

## 3.0.0

### Breaking changes

* **Link destinations follow CommonMark (§6.3):** `[text](…)` now forms a link only when the parentheses hold a valid CommonMark destination (bare with balanced parentheses and no spaces/ASCII controls, or pointy-bracketed `<…>` without line endings) and an optional title (`"…"`, `'…'`, or `(…)`), without crossing a block boundary. `TextfEditingController` (showing the full source including titles with 1:1 cursor slots) and `stripFormatting` follow the same rules:
  * **Invalid destinations stay literal inline text:** `siehe [1](vgl. Anhang A)` and `[1](vgl. *x*)` no longer turn into links (the latter renders italic `x`).
  * **Titles, angle brackets, and escapes:** optional titles are recognized and dropped (`[x](http://a.b "Titel")` delivers `http://a.b`), angle brackets are stripped without percent-encoding (`[x](<http://a.b/c d>)` delivers `http://a.b/c d`), and backslash-escaped ASCII punctuation in destinations is unescaped (`[x](http://a.b/\(y\))` delivers `http://a.b/(y)`). Empty destinations (`[x]()`, `[x](<>)`) remain valid with an empty URL.
  * **Relative URLs pass through unchanged:** `.`, `..`, and destinations starting with `./`, `../`, or `?` no longer get `https://` prepended (matching `/` and `#`).
  * **Inner-link detection uses the same rules:** invalid inner targets do not reject an outer link (`[a [b](c d)](u)` links `a [b](c d)`), while valid inner links with unbalanced `(` inside `<…>` or a title do (`[a [b](<c(d>)](u)` and `[a [b](c "(")](u)`).
* **Inline formatting ends at block boundaries:** no inline construct in `Textf` (formatting markers, code spans, link text, or link `(...)`) now crosses a blank line (empty or spaces/tabs only), an ATX heading, or a thematic break, matching CommonMark's block-before-inline parsing. A single line break inside a paragraph still allows formatting across it (`*a\nb*` stays italic), and formatting inside one heading line works as before. `stripFormatting` follows the same rule; `TextfEditingController` (which never pairs across line breaks) is unchanged:
  * **Unclosed markers no longer bleed across paragraphs or headings:** `*Hinweis\n\n# Titel\n\nText* b` leaves both `*` literal and renders `Titel` as a normal heading, `*a\n\nb*` stays literal, and `# **Heading\nbody**` leaves both `**` literal instead of bolding across the heading line break.
  * **Code spans and links stop at blank lines and block lines:** `` `a\n\nb` ``, `[a\n\nb](u)`, and `[a](u\n\nv)` stay literal; `[a](u\n# T\nv)` renders literal `[a](u`, heading `T`, then `v)`.
* **Emphasis pairing for `*` and `_` follows CommonMark (§6.2, 0.31.2):** flanking is judged over each maximal delimiter run, `*` pairs only with `*` and `_` only with `_`, the multiple-of-3 rule applies on original run lengths, and unused delimiters stay literal. `TextfEditingController` and `stripFormatting` follow the same rules:
  * **No cross-character pairing:** `_foo*` stays literal (was: italic `foo`), and adjacent mismatched markers such as `*_` and `__**` stay literal instead of disappearing; `foo *_*` renders `foo ` followed by italic `_` (was: `foo *`).
  * **Shared opener/closer runs:** `**Note: *important***`, `***Achtung!* Text**`, `*foo **bar***`, `***foo** bar*`, `**foo *bar***`, `***foo* bar**`, `*foo *bar**`, and `**foo **bar****` now format as nested bold/italic instead of staying literal.
  * **Uneven runs:** `*foo**` renders italic `foo` followed by `*`, `**foo*` renders `*` followed by italic `foo`, `***foo**` renders `*` followed by bold `foo`, and `**foo***` renders bold `foo` followed by `*` (and the `_` equivalents) instead of staying literal.
  * **Runs of 4 or more collapse into one nesting level:** `****foo****`, `____foo____`, and `******foo******` render bold `foo` (with `boldStyle` applied once), `_____foo_____` renders bold italic `foo` (with `boldItalicStyle`), and `foo******bar*********baz` renders `foo`, bold `bar`, `***baz`. Nesting remains capped at two levels outside-in (`boldItalicStyle` applies when a single collapsed level is both bold and italic; separately opened/closed pairs like `**a *b***` combine `boldStyle` and `italicStyle`).
  * **Overlapping `*` and `_` pairs:** first-closing wins, so `*foo _bar* baz_` renders italic `foo _bar` followed by ` baz_` and `*foo __bar *baz bim__ bam*` formats both outer italic and inner bold.
* **Extension markers (`~~`, `~`, `^`, `++`, `==`) pair by whole delimiter runs:** all markers now share one unified delimiter stack, with exact-length matching for extensions (`2` for `~~`/`++`/`==`, `1` for `~`/`^`), no empty pairs, and first-closing-wins for overlapping pairs. `TextfEditingController` and `stripFormatting` follow the same rules:
  * **Separator lines and bare runs stay literal:** `====`, `++++`, `~~~~`, `^^`, and `Titel\n====\nText` stay literal instead of disappearing.
  * **Wrong-length runs stay literal as a whole:** `====x====`, `++++x++++`, `~~~~x~~~~`, `^^x^^`, and `~~~x~~~` stay literal instead of formatting `x` or splitting markers.
  * **Overlapping pairs across all markers:** first-closing wins instead of cancelling both pairs, so `*a ~~b* c~~` renders italic `a ~~b` followed by ` c~~`, and `~~**text~~**` renders strikethrough `**text` followed by `**`.
* **Superscript (`^...^`) and subscript (`~...~`) hold no whitespace:** scripts now form only when there is no space, tab, or line break (` `, `\t`, `\n`, `\r`) between their markers (as in Pandoc). `TextfEditingController` and `stripFormatting` follow the same rule:
  * **Ordinary text stays literal:** `x^2 + y^2` and `10~20 und 30~40` stay literal instead of raising `2 + y` or lowering `20 und 30`; `x^2 + y^2^` renders literal `x^2 + y` followed by raised `2`.
  * **Nested constructs:** whitespace inside a nested code span (`` ^`a b`^ ``) or a link's text (`^[a b](u)^`) disqualifies the script; whitespace inside a link's destination or title does not (`^[1](http://a.b "Quelle eins")^` stays a superscript link).
* **Code spans follow CommonMark (§6.1):** a code span is one atomic unit from its opening backtick run to the next run of the same length, and everything inside is literal (#18):
  * **Backslashes inside code are literal:** `` `\*` `` shows `\*` (was: `*`), and `` `foo\`bar` `` is the code `foo\` followed by ``bar` `` (was: the code ``foo`bar``). To show a backtick inside code, use a longer run around it: ``` ``a`b`` ``` shows ``a`b``.
  * **Backtick runs:** a run of n backticks closes only at a run of exactly n. ``` ``foo`bar`` ``` is the code ``foo`bar`` (was: `foo`, the code `bar` and a stray backtick). A run with no closer is literal as a whole, so ```` ```foo`` ```` stays literal.
  * **Nothing forms inside code:** links, formatting markers, and `{key}` placeholders inside a code span are literal text. `` `[a](u)` `` is code, not a link, and `` `{icon}` `` shows `{icon}`.
  * **Code spans bind more tightly than links:** in ``[foo`](/uri)` ``, the code span wins and no link forms.
  * **Spaces and line breaks in `Textf`:** one space is stripped from each side when both are present (`` ` a ` `` shows `a`), and line breaks inside a code span render as spaces. A fenced block such as ```` ```⏎code⏎``` ```` therefore renders as one inline code span. `TextfEditingController` keeps showing the source, and its code spans never cross a newline.
  * **`stripFormatting`:** returns a code span's content as `Textf` displays it.
* **Backslash escapes follow CommonMark (§2.4):** a backslash before any ASCII punctuation character (`!`..`/`, `:`..`@`, `[`..`` ` ``, `{`..`~`) disappears and the character renders literally, not only before textf's own markers (`1\.` shows `1.`, `a \| b` shows `a | b`, `\"x\"` shows `"x"`). Before any other character (`\d`) and inside code spans, the backslash stays literal. Link text (including screen-reader labels), `stripFormatting`, and `TextfEditingController` (dimming the backslash while preserving its cursor slot) follow the same rule.
* **Headings are always bold by default:** ATX headings (`#`–`######`) now always set `FontWeight.bold` by default, even when the ambient text style (such as Material's normal `w400` weight) or `Textf.style` sets a font weight. Previously, headings were bold only when the effective root style set no font weight.
* **Style options merge onto built-in defaults:** `boldStyle`, `italicStyle`, `boldItalicStyle`, `strikethroughStyle`, `underlineStyle`, `highlightStyle`, `codeStyle`, `linkStyle`, and `linkHoverStyle` now merge onto their built-in defaults (matching headings and scripts), changing only the properties they set. Precedence is per property (style option → color option → built-in default), and `strikethroughThickness` applies unless `strikethroughStyle` sets `decorationThickness`. For `linkStyle`, `strikethroughStyle`, `underlineStyle`, and `linkHoverStyle`, setting `color` without `decorationColor` also recolors the decoration line (an explicit `linkStyle.decorationColor` wins over a hover `color`).

### Migration

When upgrading from 2.x, check for these patterns in your strings and `TextfOptions`:

* **Removing a link underline or code chip background:** pass `linkStyle: TextStyle(decoration: TextDecoration.none)` to drop the link underline, and `codeStyle: TextStyle(backgroundColor: Color(0x00000000))` to drop the code chip background. Previously, setting `linkStyle` or `codeStyle` without those properties dropped them automatically.
* **Non-bold headings:** override per level via `TextfOptions`, for example `h1Style: TextStyle(fontWeight: FontWeight.w400)`.
* **Literal backslashes before ASCII punctuation:** double the backslash (`C:\.config` now renders as `C:.config`; write `C:\\.config`).
* **Multi-word superscripts or subscripts:** replace regular spaces inside `^…^` or `~…~` with a no-break space (`\u00A0`, e.g. `^a\u00A0b^`).
* **Backticks inside code spans:** wrap with a longer backtick run (``` ``a`b`` ```) instead of backslash-escaping (`` `a\`b` ``).
* **Link destinations with spaces or unbalanced parentheses:** wrap the destination in angle brackets (`[file](<https://example.com/a b>)`) or escape punctuation with `\` (`[page](https://example.com/\(1\))`).
* **Cross-character emphasis or cross-paragraph markers:** match delimiter characters (`_foo*` → `*foo*` or `_foo_`) and close/reopen formatting around blank lines, headings, or thematic breaks.

### Fixed

* **Link text:** a link no longer contains another link, a heading or a rule, as in CommonMark. In `[foo [bar](/uri)](/uri)` only `bar` is a link, and `[# a](u)` keeps the literal text `# a`. The inner link wins even when its URL ends after the outer link would: in `[a [b](c](d))` the link is `b`. (#17, thanks @babyakd for #20)

## 2.1.0

### Behavior change

Flanking now follows CommonMark's punctuation and intraword rules, so markers in ordinary text no longer format by accident. Strings that relied on the old behavior render differently:

* **Markers next to punctuation:** a marker followed by punctuation can open only after whitespace or punctuation, and a marker preceded by punctuation can close only before whitespace or punctuation. This applies to `*`, `_`, `~~`, `~`, `^`, `++` and `==`. Punctuation includes Unicode punctuation and symbols.
  * `Price*, shipping* and discount` stays literal (was: `, shipping` in italic). (#13)
  * `Price~~, cost~~`, `Price^, cost^` and `a==(b)==` stay literal.
  * `a*"foo"*`, `a**"foo"**`, `*(*foo)` and `*$*alpha.` stay literal, as in CommonMark.
  * `*(*foo*)*` and `_(_foo_)_` render as italic `(foo)` (was: italic `(` and `)` around a plain `foo`).
  * `*_foo_*` and `_*foo*_` render as italic `foo` (was: plain `foo` with the markers removed).
  * Long marker runs pair differently: `******foo******` renders as bold italic `foo` (was: plain `foo`), and `foo******bar*********baz` as `foo***`, bold italic `bar`, `******baz` (was: `foobar***baz`).
  * `**重要。**です` stays literal: the closer follows `。` and precedes a letter. Move the punctuation outside the markers or escape them.
* **Underscores inside words:** `_`, `__` and `___` no longer open or close inside a word. `*`, `~` and `^` are unchanged. (#14)
  * `a_b_c and file_name_x` keeps its underscores (was: `b` and `name` in italic).
  * `foo__bar__`, `5_6_78` and `_foo_bar` stay literal; `_foo_bar_baz_` renders as italic `foo_bar_baz` and `__foo__bar__baz__` as bold `foo__bar__baz`.

`TextfEditingController` follows the same rules.

### Documentation

* **Escaping for translated strings:** the README lists the characters translators may need to escape (`*`, `_`, `[`, `#`) and how to write the backslash in `.arb` files.

## 2.0.2

### Fixed

* **Cursor slots in link text in the editor:** in a `TextfEditingController` field, every character of link text now keeps exactly one cursor slot, so the cursor no longer drifts from the text in links like `[# a](u)`, `[---](u)` or `[foo [bar](/uri)](/uri)`. As in CommonMark, `#`, `---` and nested link brackets inside link text render as plain link-styled text, not as a heading, a rule or dimmed markers. Inline markers inside link text (`**`, `` ` ``, `\`) stay dimmed as before.
* **Reversed composing range in the editor:** a composing range on `TextfEditingController` whose start lies after its end is now ignored instead of duplicating text in the field.

### Performance

* **Link text is tokenized once:** a link's display text now goes through the shared token cache, and its nested parse reuses that entry instead of tokenizing the text a second time.
* **Links reuse the resolved `TextfOptions`:** a link's text is styled with the `TextfOptions` the enclosing `Textf` already resolved, instead of looking them up in the widget tree again for every link.
* **Text-scale changes no longer re-parse `Textf`:** changing `Textf.textScaler` or the platform text-scale setting re-lays out the text at the new scale without re-parsing it, since no span depends on the scaler.

### Removed

* **`TextfEditingController.computeRenderMode`:** the `@visibleForTesting` static is removed; it exposed an internal type and only forwarded to internal logic.

### Chore

* **Flutter 3.50:** examples and tests use `material_ui`/`cupertino_ui` instead of the deprecated SDK libraries.

## 2.0.1

### Fixed

* **Link semantics for screen readers:** TalkBack and VoiceOver now read every link as exactly one link node, in its place in the sentence. (#11, #12, #16)
  * The label is the visible link text: `[**Terms of Service**](…)` is announced as "Terms of Service", not with its asterisks, escape backslashes are removed, and placeholders and superscripts are read as the text they show. `onLinkTap` and `onLinkHover` still receive the raw display text.
  * A link no longer has a duplicate child node, so activating it through accessibility calls `onLinkTap` once.
  * Text around a link is read before and after it, not as one block followed by the links. A paragraph with a single link no longer turns into one sentence-long link.
  * The semantics tree of paragraphs with links changes; see Migration.

### Migration

The semantics tree of a paragraph that contains a link changes: it now has one node per text run and per link instead of one node for the whole sentence. App tests that match such a sentence by its semantics label (for example `find.bySemanticsLabel('I agree to the Terms.')`) must match the individual parts instead. Paragraphs without links are unchanged.

## 2.0.0

**Ready for Flutter's decoupled future.** In support of Flutter's [Material and Cupertino decoupling](https://flutter.dev/blog/decoupling-material-cupertino), Textf 2.0 is now completely design-system neutral. Built purely on Flutter's foundational `widgets` layer, Textf runs identically across legacy SDK Material, `material_ui`, Cupertino, `cupertino_ui`, custom design systems, or a bare `WidgetsApp`.

### Breaking Changes

* **Design-system-neutral styling:** Built-in link, code, highlight, and thematic-break colors now derive from ambient text rather than `ThemeData` / `ColorScheme`. Links default to `#1A73E8`, code chips to a contextual tint of text color, and thematic breaks to a 1px rule in the ambient text color at 20% opacity. The package no longer imports `material.dart` or `cupertino.dart`.
  * **Migrating from 1.x:** To keep your theme's colors, pass them to `TextfOptions` once in `MaterialApp.builder`. See [Using Your App's Theme Colors](https://github.com/PhilippHGerber/textf#using-your-apps-theme-colors) in the README.
* **SDK floor:** Raised to `sdk: ^3.13.0` / `flutter: ">=3.47.0"`.

### Added

* **ATX headings:** `#` through `######` render as headings with per-level default and custom styles (`h1Style`–`h6Style`), consistently in both read-only and editor rendering. Full CommonMark conformance for ATX headings (up to 3 leading spaces, trailing `#` runs, tab separators, and empty headings). (#10, thanks @davidlondono)
* **Thematic breaks (horizontal rules):** Lines of three or more `-`, `*`, or `_` render as a full-width rule in the ambient text color at 20% opacity. Fully customizable via `TextfOptions.thematicBreakColor` and `TextfOptions.thematicBreakBuilder`. In `TextfEditingController`, the raw markers stay visible as dimmed marker text (or hidden when active), preserving the 1:1 cursor invariant.
* **Color options on `TextfOptions`:** Added `linkColor`, `codeBackgroundColor`, `highlightColor`, and `thematicBreakColor` to `TextfOptions` and `TextfOptionsData` for effortless brand adaptation without overriding typography.
* **Extended diagnostics:** `TextfOptions.debugFillProperties` now reports `h1Style`–`h6Style`, `thematicBreakBuilder`, and all four color options for the Flutter Widget Inspector.

### Fixed

* **Link display-text escapes:** Plain link display text strips escape backslashes for all tokenizer-recognized escapable characters (`\+`, `\=`, `\^`, `\#`, `\-`, etc.) in both `Textf` and `stripFormatting()`.
* **Line-ending pairing rejection:** `PairValidator` with `allowNewlineCrossing: false` rejects marker pairs separated by lone-CR (`\r`) or CRLF (`\r\n`), matching CommonMark line-ending conformance.

## 1.2.4

### Added

* Added `debugFillProperties` support to `Textf` and `TextfOptions` for better Flutter Widget Inspector integration.

## 1.2.3

### Changed

* Rewrote `skills/textf-usage/SKILL.md`: added trigger section, component decision table, common recipes, and a dedicated pitfalls section.

### Internal

* Merged `PairingResolver` and `NestingValidator` into a single `PairValidator` class; public API unchanged.
* Encapsulated `ParserState`'s format stack; `FormatHandler` inlined into `TextfParser`. No public API changes.

## 1.2.2

### Fixed

* **Fix workspace issue:** Move workspace to pubspec_overrides.yaml to fix resolution errors in consumers  (#8)

## 1.2.1

### Fixed

* Screenshot for “TextfEditingController” in README.md has been corrected.

## 1.2.0

### Breaking Changes

* **Strict Formatting Rules (Flanking):** Formatting markers now follow CommonMark-style flanking rules (e.g. `*text*` vs `* text *`). This avoids accidental formatting in bullet points or math expressions.

### Added

* **`TextfEditingController`**: A `TextEditingController` providing live-formatted text inside `TextField`. Supports `MarkerVisibility` modes, IME composing, and performance-tuned background processing.
* **String Extensions**:
  * `textf()`: Create `Textf` widgets directly from strings.
  * `stripFormatting()`: Extract clean, unformatted text from formatted strings.
* **Performance Optimizations**:
  * Implemented static LRU caching for tokenization/pairing results.
  * Improved ancestor walk efficiency in `TextfRendererState`.

### Fixed

* Fixed a bug where leading bullet-points could corrupt the rendered output.

## 1.1.2

* Extensions of dartdoc in multiple files.
* Code cleanup.

## 1.1.1

### Changed

* **SDK Constraint:** Tightened environment constraints to `sdk: >=3.5.0` / `flutter: >=3.27.0` to accurately reflect the minimum versions required.

## 1.1.0

### Breaking Changes

* **Style Inheritance Refactor:** Refactored `TextfOptions` and `DefaultStyles` to correctly merge styles down the widget tree by passing the `baseStyle` through the resolution chain. This ensures that properties like `fontSize` or `decoration` are correctly inherited and merged, fixing issues where child styles might blindly override parent styles or miss context.

### Added

* **Named Widget Placeholders:** You can now insert arbitrary Flutter widgets (via `InlineSpan`) into formatted text using `{key}` syntax and the `placeholders` map. (based on PR #5, thanks @admin-kinora)

### Improved

* **Smart Caching System:** Implemented a robust internal caching layer within the renderer. `Textf` now retains previously parsed `InlineSpan` trees across widget rebuilds, preventing expensive re-parsing when the text content hasn't changed.
* **Performance Optimization:** The widget now intelligently detects changes in `TextfOptions`, `ThemeData`, and `TextScaler`. It re-uses cached results even when parent widgets rebuild, provided the actual formatting configuration remains logically equivalent. This drastically reduces CPU overhead during animations and list scrolling.
* **Internal Optimization:** Refactored `TextfParser` to use `StringBuffer` for text accumulation, improving performance for large text blocks.

## 1.0.0

### BREAKING CHANGES

* **API Renaming:** Renamed all `TextfOptions` properties and callbacks related to links to use the term `link` instead of `url` for better consistency with Markdown terminology and improved API clarity. For example, `urlStyle` is now `linkStyle` and `onUrlTap` is now `onLinkTap`.

### Added

* **Superscript & Subscript:** Added support for `^superscript^` and `~subscript~` formatting.
* **Accessibility Enhancements:** Improved link semantics in `HoverableLinkSpan` for better screen reader support.

### Changed

* **URL Normalization:** Updated the default fallback for scheme-less URLs (e.g., google.com) to prepend https:// instead of http:// .
* **Internal Refactoring:** Major refactoring of the `TextfTokenizer` for improved maintainability and performance.
* **RTL Support:** Verified and enhanced Right-to-Left (RTL) support throughout the widget and its components.
* **Performance:** Refactored the internal parsing loop to improve performance and reduce memory allocation, especially with complex formatted text.
* **Optimization:** Minor optimizations to internal link rendering logic and widget instantiation for better efficiency.

### Fixed

* **Link Handling:** Fixed an issue in the URL normalization logic that would incorrectly prepend `http://` to non-HTTP schemes like `mailto:` or `tel:`.
* **Styling:** Corrected an issue where nested `TextfOptions` could improperly combine `TextDecoration` styles, potentially leading to visual duplication. The style merging logic is now more robust.

## 0.6.3

### Fixed

* Dart format code: analysis_options

## 0.6.2

### Added

* Multi-byte Character Tests
* Dart code: added trailing commas

## 0.6.1

### Changed

* Formatted codebase for consistency and readability
* Updated documentation for clarity and completeness

## 0.6.0

### BREAKING CHANGES

* **Style Inheritance Logic:** The logic for inheriting `TextStyle` properties from nested `TextfOptions` has been completely refactored to be more intuitive and powerful.
  * **Previous Behavior:** A `TextStyle` property (like `boldStyle`) in a child `TextfOptions` would completely overwrite the style from a parent. For example, a child's `decoration` would replace the parent's `decoration`.
  * **New Behavior:** `TextStyle` properties are now merged down the tree. Decorations from parent and child `TextfOptions` are intelligently combined, allowing for layering (e.g., adding a strikethrough to text that is already underlined by a parent).

### Fixed

* TextfOptions does not combine decorations from nested widgets (#3)

## 0.5.1

### Added

* Example for pub.dev

## 0.5.0

### Breaking Changes

* **Hover Callbacks:** Changed hover callback parameters from positional to named parameters for improved API clarity. The `onUrlHover` callback now uses `isHovering` as a named parameter:

  ```dart
  // Before:
  onUrlHover: (url, displayText, true)

  // After:
  onUrlHover: (url, displayText, isHovering: true)
  ```

### Added

* **Enhanced Code Analysis:** Integrated `very_good_analysis` and `dart_code_metrics` for improved code quality and consistency
* **Unit Tests:** Added comprehensive unit tests for `NestingValidator` class

## 0.4.1

### Removed

* Removed unnecessary files

## 0.4.0

2025-05-18

### Added

* **Underline Formatting:** Implemented support for underline formatting with `++text++` syntax.

* **Highlight Formatting:** Implemented support for highlight formatting with `==text==` syntax.

* **Improved Decoration Handling:** Default styles for strikethrough and underline now attempt to combine with existing decorations on the base style, allowing for concurrent `++~~underline and strikethrough~~++`. `decorationColor` and `decorationThickness` from the most recently applied default decoration or `TextfOptions` will take precedence for the combined decoration.

### Changed

* **TextfOptions:** Extended with `underlineStyle` and `highlightStyle` properties.
* **Link Formatting:**
  * Nested text decorations within link display text (e.g., `[~~strikethrough~~](url)`) are now correctly combined with the link's own decoration (e.g., underline), ensuring both are visually applied.
  * Improved application of `TextfOptions.urlHoverStyle`, ensuring hover-specific styles correctly merge with the link's resolved normal appearance, preserving properties like color and font size unless explicitly overridden by the hover style.
* **Internal Refactoring:** Enhanced `TokenType` enum to directly indicate if a token is for links or formatting. This improves internal parsing logic in `PairingResolver` and `TextfParser` for minor performance gains and better code clarity. (Thanks @timmaffett!)

## 0.3.0

2025-04-18

### Added

* **Theme-Aware Default Styling:** Implemented theme-aware default styling for inline code (`` `code` ``) and links (`[text](url)`). Their appearance now automatically adapts to the application's `ThemeData` (e.g., using `colorScheme.primary` for links, theme-appropriate background/text for code) unless overridden by `TextfOptions`.
* **`strikethroughThickness` Option:** Added the `strikethroughThickness` property to `TextfOptions` to allow customizing the line thickness for `~~strikethrough~~` text when not providing a full `strikethroughStyle`.
* **`TextScaler` Support:** Added support for the `textScaler` property, allowing `Textf` to respect system font scaling settings and custom `TextScaler` instances, similar to the standard `Text` widget.

### Changed

* **Documentation:** Significantly enhanced `README.md` with detailed explanations of all `TextfOptions` properties, their inheritance behavior, and added styling recommendations.
* **Code Font Defaults:** Improved default font family fallbacks for inline code (`code`) for better cross-platform rendering when a specific `codeStyle` is not provided (uses `RobotoMono`, `Menlo`, `Courier New`, `monospace`).

### Removed

* **Internal Caching:** Removed the internal caching mechanism for parsed results to simplify the parsing logic and resolve potential inconsistencies during hot reload. Performance remains optimized through efficient algorithms.

### Fixed

* **Internal:** Updated internal tests to correctly account for the new theme-aware default styles.

## 0.2.1

2025-04-12

### Fixed

* **Hot Reload Reliability:** Fixed an issue where changes made to `TextfOptions` (e.g., custom colors, styles) or internal formatting logic might not render correctly immediately after using hot reload during development. The internal parser cache is now properly invalidated only in debug mode during `reassemble`, ensuring UI consistency and improving the development workflow without affecting release build performance.

## 0.2.0

2025-04-12

### Added

* **Link Support**: Implemented full support for Markdown-style links with `[text](url)` syntax
  * Added interactive link styling with customizable colors and decorations
  * Created hover effects for links with mouse cursor changes
  * Enabled nested formatting within link text (e.g., `[**bold** link](url)`)
  * Added `onUrlTap` and `onUrlHover` callbacks for link interaction

* **TextfOptions**: Introduced a new widget to customize text formatting styles
  * Global styling options for all formatting types (bold, italic, code, etc.)
  * Configurable link appearance and behavior
  * Inheritance-based configuration through the widget tree

* **Enhanced Styling**: Added support for more detailed text styling
  * Font family customization for code blocks
  * Expanded default styles for each formatting type

### Fixed

* Updated default font family for inline code text to RobotoMono for better readability
* Enabled trailing commas in analysis options for code consistency

## 0.1.1

2025-04-05

### Changed

* Updated pubspec.yaml with simpler description to meet pub.dev guidelines
* Added publisher information to pubspec.yaml
* Removed example directory from .pubignore for better documentation

### Fixed

* Formatted code for tests to meet Dart style guidelines

## 0.1.0

2025-04-04

### Added

* Initial release of Textf lightweight text formatting widget
* Support for bold formatting with `**text**` or `__text__`
* Support for italic formatting with `*text*` or `_text_`
* Support for combined bold+italic with `***text***` or `___text___`
* Support for strikethrough with `~~text~~`
* Support for inline code with `` `code` ``
* Escape character support with backslash
* Performance optimization with caching
* Nested formatting support (up to 2 levels deep)

## 0.0.1

* Initial release of Textf widget.
