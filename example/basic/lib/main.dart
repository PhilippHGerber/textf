// Textf Feature Showcase - A comprehensive code reference
// This file demonstrates all Textf features with concise comments.
// This file is a code reference, not UI showcase.

// ignore_for_file: no-magic-number

import 'package:material_ui/material_ui.dart';
import 'package:textf/textf.dart';

// import 'package:url_launcher/url_launcher.dart'; // Uncomment for real URL handling

void main() => runApp(const TextfShowcaseApp());

class TextfShowcaseApp extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Textf Feature Showcase',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      darkTheme: ThemeData.dark(useMaterial3: true),
      themeMode: ThemeMode.light,
      home: const ShowcaseScreen(),
    );
  }
}

class ShowcaseScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final flutterLogo = Image.asset(
      'assets/flutter.png',
      width: 18,
      height: 18,
    );
    final dartLogo = Image.asset('assets/dart.png', width: 18, height: 18);
    const loveIcon = Icon(Icons.favorite, color: Colors.red);
    const headingStyle = TextStyle(color: Colors.blue);

    return Scaffold(
      appBar: AppBar(title: const Text('Textf Features')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        // One TextfOptions over the whole page: every heading turns blue,
        // and the thematic breaks under the section headers match.
        child: TextfOptions(
          h1Style: headingStyle,
          h2Style: headingStyle,
          h3Style: headingStyle,
          h4Style: headingStyle,
          h5Style: headingStyle,
          h6Style: headingStyle,
          thematicBreakColor: Colors.blue.shade200,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─────────────────────────────────────────────────────────────
              // SECTION 1: Basic Formatting
              // ─────────────────────────────────────────────────────────────
              const Textf('## 1. Basic Formatting\n---'),

              // Bold: Use ** or __
              const Textf('This is **bold** text.'),
              const Textf('This is also __bold__ text.'),

              // Italic: Use * or _
              const Textf('This is *italic* text.'),
              const Textf('This is also _italic_ text.'),

              // Bold + Italic: Use *** or ___
              const Textf('This is ***bold and italic*** text.'),
              const Textf('This is also ___bold and italic___ text.'),

              // Strikethrough: Use ~~
              const Textf('This is ~~strikethrough~~ text.'),

              // Underline: Use ++
              const Textf('This is ++underlined++ text.'),

              // Highlight: Use ==
              const Textf('This is ==highlighted== text.'),

              // Inline code: Use `
              const Textf('Run `flutter pub get` to install.'),

              // Combined in one line
              const Textf(
                '**Bold**, *italic*, ~~strike~~, ++underline++, ==highlight==, `code`.',
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION: Headings (H1–H6)
              // ─────────────────────────────────────────────────────────────
              const Textf('## Headings (H1 – H6)\n---'),

              // ATX-style headings: 1–6 '#' at the start of a line.
              // The style scopes to the end of the line.
              const Textf(
                '# Heading Level 1\n'
                '## Heading Level 2\n'
                '### Heading Level 3\n'
                '#### Heading Level 4\n'
                '##### Heading Level 5\n'
                '###### Heading Level 6\n'
                'This line is normal body text again.',
              ),

              const SizedBox(height: 8),

              // Inline formatting nests inside headings.
              const Textf('# Heading with **bold** and *italic*'),

              const SizedBox(height: 8),

              // Mid-line '#' is NOT a heading — only a line-start run is.
              const Textf('Use C# and #hashtags freely mid-line.'),

              const SizedBox(height: 8),

              // Override heading sizes per-level via TextfOptions.
              const TextfOptions(
                h1Style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Colors.deepPurple,
                ),
                h2Style: TextStyle(
                  fontSize: 24,
                  color: Colors.purple,
                ),
                child: Textf(
                  '# Custom H1\n'
                  '## Custom H2\n'
                  'Default-styled body.',
                ),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 2: Superscript & Subscript
              // ─────────────────────────────────────────────────────────────
              const Textf('## 2. Superscript & Subscript\n---'),

              // Superscript: Use ^
              const Textf('Einstein: E = mc^2^'),
              const Textf('Footnote reference^1^'),
              const Textf('x^2^ + y^2^ = z^2^'),

              // Subscript: Use ~
              const Textf('Water: H~2~O'),
              const Textf('Carbon dioxide: CO~2~'),
              const Textf('Glucose: C~6~H~12~O~6~'),

              // Combined with other formatting
              const Textf('The **first** derivative: f^*prime*^(x)'),
              const Textf('*Important*: H~2~O is **essential**'),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 3: Links
              // ─────────────────────────────────────────────────────────────
              const Textf('## 3. Links\n---'),

              // Basic link syntax: [display text](url)
              const Textf('Visit [Flutter](https://flutter.dev) for docs.'),

              // URL auto-normalization (adds https:// if missing)
              const Textf('Check out [example.com](example.com).'),

              // Formatting inside links
              const Textf(
                'Read the [**official** docs](https://docs.flutter.dev).',
              ),
              const Textf(
                'See the [*getting started* guide](https://flutter.dev/start).',
              ),
              const Textf('View [~~old~~ **new** API](https://api.flutter.dev).'),

              // Multiple links in one text
              const Textf(
                'Learn [Dart](https://dart.dev) and [Flutter](https://flutter.dev).',
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 4: Interactive Links with Callbacks
              // ─────────────────────────────────────────────────────────────
              const Textf('## 4. Interactive Links\n---'),

              // Wrap with TextfOptions to handle taps
              TextfOptions(
                onLinkTap: (url, displayText) {
                  // url: The resolved URL (e.g., 'https://flutter.dev')
                  // displayText: The raw text between [] (e.g., 'Flutter')
                  debugPrint('Tapped: $url (text: $displayText)');
                  // launchUrl(Uri.parse(url)); // Uncomment with url_launcher
                },
                onLinkHover: (url, displayText, {required isHovering}) {
                  // isHovering: true on mouse enter, false on mouse exit
                  debugPrint('Hover $url: $isHovering');
                },
                child: const Textf(
                  'Click [this link](https://flutter.dev) to test.',
                ),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 5: Placeholders for InlineSpans
              // ─────────────────────────────────────────────────────────────
              const Textf('## 5. Placeholders for InlineSpans\n---'),
              Textf(
                'Built with {flutter} and {dart}. Made with {love}.',
                placeholders: {
                  'flutter': WidgetSpan(child: flutterLogo),
                  'dart': WidgetSpan(child: dartLogo),
                  'love': const WidgetSpan(child: loveIcon),
                },
              ),
              const SizedBox(height: 16),

              const Textf(
                'Press the {button} button to add a {user}.',
                placeholders: {
                  'button': WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Icon(Icons.add_circle, color: Colors.blue),
                  ),
                  // Icon of a user
                  'user': WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Icon(Icons.person, color: Colors.green),
                  ),
                },
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 6: Escaped Characters
              // ─────────────────────────────────────────────────────────────
              const Textf('## 6. Escaped Characters\n---'),

              // Use backslash to escape formatting characters
              // Note: Use raw strings (r'...') for cleaner escape syntax
              const Textf(r'Literal asterisks: \*not bold\*'),
              const Textf(r'Literal underscores: \_not italic\_'),
              const Textf(r'Literal tildes: \~\~not strikethrough\~\~'),
              const Textf(r'Literal backtick: \`not code\`'),
              const Textf(r'Literal backslash: \\'),
              const Textf(r'Star rating: \*\*\*\*\* (5 stars)'),

              // Escaping in links
              const Textf(r'Link with \[brackets\] in text'),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 7: Nested Formatting
              // ─────────────────────────────────────────────────────────────
              const Textf('## 7. Nested Formatting\n---'),

              // Use different marker types for nesting (** with _ works best)
              const Textf('**Bold with _nested italic_ inside.**'),
              const Textf('_Italic with **nested bold** inside._'),
              const Textf('**Bold with `code` inside.**'),
              const Textf('==Highlighted with **bold** inside.=='),

              // Maximum nesting depth is 2 levels
              // Third level becomes plain text (by design)
              const Textf('**Level 1 _Level 2_ back to 1.**'),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 8: Custom Styling with TextfOptions
              // ─────────────────────────────────────────────────────────────
              const Textf('## 8. Custom Styling\n---'),

              // Override individual format styles
              TextfOptions(
                boldStyle: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: Colors.deepOrange,
                ),
                italicStyle: const TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.purple,
                ),
                strikethroughStyle: const TextStyle(
                  decoration: TextDecoration.lineThrough,
                  decorationColor: Colors.red,
                  decorationThickness: 2,
                  color: Colors.grey,
                ),
                underlineStyle: const TextStyle(
                  decoration: TextDecoration.underline,
                  decorationColor: Colors.blue,
                  decorationStyle: TextDecorationStyle.wavy,
                ),
                highlightStyle: TextStyle(
                  backgroundColor: Colors.yellow.shade200,
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
                codeStyle: TextStyle(
                  fontFamily: 'monospace',
                  backgroundColor: Colors.grey.shade200,
                  color: Colors.pink.shade700,
                ),
                child: const Textf(
                  '**Bold** *italic* ~~strike~~ ++underline++ ==highlight== `code`',
                ),
              ),

              const SizedBox(height: 16),

              // Custom link styling
              TextfOptions(
                linkStyle: const TextStyle(
                  color: Colors.teal,
                  decoration: TextDecoration.none,
                  fontWeight: FontWeight.w600,
                ),
                linkHoverStyle: const TextStyle(
                  color: Colors.teal,
                  decoration: TextDecoration.underline,
                ),
                linkMouseCursor: SystemMouseCursors.click,
                onLinkTap: (url, _) => debugPrint('Link tapped: $url'),
                child: const Textf('Custom styled [link](https://example.com).'),
              ),

              const SizedBox(height: 16),

              // Custom superscript/subscript styling
              const TextfOptions(
                superscriptStyle: TextStyle(
                  color: Colors.blue,
                  fontWeight: FontWeight.bold,
                ),
                subscriptStyle: TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
                // Adjust size factor (default: 0.6)
                scriptFontSizeFactor: 0.7,
                // Adjust baseline offset (default: 0.4)
                superscriptBaselineFactor: 0.5,
                subscriptBaselineFactor: 0.3,
                child: Textf('Custom: E = mc^2^ and H~2~O'),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 9: Style Inheritance & Nesting
              // ─────────────────────────────────────────────────────────────
              const Textf('## 9. Style Inheritance\n---'),

              // Parent TextfOptions
              TextfOptions(
                boldStyle: const TextStyle(color: Colors.red),
                italicStyle: const TextStyle(color: Colors.blue),
                onLinkTap: (url, _) => debugPrint('Parent handler: $url'),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Inherits red bold and blue italic from parent
                    Textf('**Red bold** and *blue italic* from parent.'),

                    SizedBox(height: 8),

                    // Child overrides only bold, inherits italic from parent
                    TextfOptions(
                      boldStyle: TextStyle(color: Colors.green),
                      child: Textf(
                        '**Green bold** (override) and *blue italic* (inherited).',
                      ),
                    ),

                    SizedBox(height: 8),

                    // Styles MERGE: parent color + child weight
                    TextfOptions(
                      boldStyle: TextStyle(fontWeight: FontWeight.w900),
                      // Color inherited from parent, weight from child
                      child: Textf('**Red + extra bold** (merged styles).'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 10: Theme Colors
              // ─────────────────────────────────────────────────────────────
              const Textf('## 10. Theme Colors\n---'),

              // Textf never reads the theme. Its defaults follow the text:
              // Links: fixed #1A73E8
              // Code background: the text color at 5% (light) / 15% (dark)
              // Code text: the surrounding text color
              const Textf(
                'Links use a [fixed blue](https://example.com) by default.',
              ),
              const Textf('Code uses a `faint tint` of the text color.'),

              const SizedBox(height: 8),

              // Pass theme colors in as color options
              Builder(
                builder: (context) {
                  final colorScheme = Theme.of(context).colorScheme;
                  return TextfOptions(
                    linkColor: colorScheme.primary,
                    codeBackgroundColor: colorScheme.surfaceContainer,
                    child: const Textf(
                      'With color options, [links](https://example.com) and `code` use theme colors.',
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // Brightness-dependent custom styling
              Builder(
                builder: (context) {
                  final isDark = Theme.of(context).brightness == Brightness.dark;
                  return TextfOptions(
                    highlightStyle: TextStyle(
                      backgroundColor:
                          isDark //
                          ? Colors.yellow.shade700.withAlpha(30)
                          : Colors.yellow.shade200,
                    ),
                    child: const Textf(
                      '==Custom== highlight chosen per brightness.',
                    ),
                  );
                },
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 11: Text Widget Properties
              // ─────────────────────────────────────────────────────────────
              const Textf('## 11. Text Widget Properties\n---'),

              // All standard Text properties work
              const Textf(
                'All **standard** Text properties work: style, textAlign, '
                'maxLines, overflow, softWrap, textScaler, locale, '
                'textDirection, semanticsLabel, strutStyle, and more.',
                style: TextStyle(fontSize: 14),
                textAlign: TextAlign.justify,
              ),

              const SizedBox(height: 8),

              // Example with multiple properties
              const Textf(
                'This **long text** demonstrates *maxLines* and overflow. '
                'It will be truncated with an ellipsis because maxLines is set to 2. '
                'Additional content is cut off gracefully.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),

              const SizedBox(height: 8),

              // TextScaler for accessibility
              const Textf(
                '**Scaled** text for accessibility.',
                textScaler: TextScaler.linear(1.5),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 12: Error Handling
              // ─────────────────────────────────────────────────────────────
              const Textf('## 12. Error Handling\n---'),

              // Unclosed and mismatched markers become plain text
              const Textf('**Unclosed bold marker'),
              const Textf('Unclosed italic marker*'),
              const Textf('*Mismatched markers_'),

              // Empty content is handled
              const Textf('[](https://example.com)'), // Empty link text
              const Textf('****'), // Empty bold
              const Textf(''), // Empty string
              // Malformed links become plain text
              const Textf('[No closing paren](https://example.com'),
              const Textf('[Missing URL]()'),

              // App never crashes from malformed input
              const Textf('Malformed input renders **safely**, no crashes.'),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION: Highlight Comparison
              // ─────────────────────────────────────────────────────────────
              const Textf('**Highlight Styling Comparison**'),
              const SizedBox(height: 8),

              // Default highlight: translucent yellow, chosen from the text color
              const Textf('This is ==highlighted== with default styling.'),

              const SizedBox(height: 8),

              // Custom highlight:  Soft blue
              TextfOptions(
                highlightStyle: TextStyle(
                  backgroundColor: Colors.blue.shade50,
                  color: Colors.blue.shade900,
                ),
                child: const Textf('==Soft blue== highlight.'),
              ),

              // Warm orange
              TextfOptions(
                highlightStyle: TextStyle(
                  backgroundColor: Colors.orange.shade100,
                  color: Colors.orange.shade900,
                ),
                child: const Textf('==Warm orange== highlight.'),
              ),

              // Bold highlight with extra styling
              TextfOptions(
                highlightStyle: TextStyle(
                  backgroundColor: Colors.lightGreen.shade100,
                  color: Colors.green.shade900,
                  fontWeight: FontWeight.w600,
                ),
                child: const Textf('==Bold green== highlight with extra weight.'),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION: String.textf() Extension
              // ─────────────────────────────────────────────────────────────
              const Textf('## String.textf() Extension\n---'),

              // Shorthand for Textf(...) with all Text properties forwarded
              'Created with **String.textf()** and *custom* styling.'.textf(
                style: const TextStyle(fontSize: 15),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION: Custom Thematic Breaks
              // ─────────────────────────────────────────────────────────────
              const Textf('## Custom Thematic Breaks\n---'),

              // Default thematic break uses thematicBreakColor from TextfOptions
              const Textf('Above default break\n---\nBelow default break'),

              const SizedBox(height: 8),

              // thematicBreakBuilder replaces the default rule with any widget
              TextfOptions(
                thematicBreakBuilder: (context) => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('✦', style: TextStyle(color: Colors.indigo)),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                ),
                child: const Textf('Above custom break\n---\nBelow custom break'),
              ),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION: Live Editing (TextfEditingController)
              // ─────────────────────────────────────────────────────────────
              const Textf('## Live Editing\n---'),

              // TextfEditingController formats markers live with 1:1 cursor mapping
              const _LiveEditingExample(),

              const SizedBox(height: 24),

              // ─────────────────────────────────────────────────────────────
              // SECTION 13: Real-World Examples
              // ─────────────────────────────────────────────────────────────
              const Textf('## 13. Real-World Examples\n---'),

              // Chat message
              _exampleCard(
                'Chat Message',
                const Textf(
                  'I **really** enjoyed the movie! 🎬 '
                  'Check out the [trailer](https://example.com/trailer).',
                ),
              ),

              // Help tooltip
              _exampleCard(
                'Help Tooltip',
                const Textf(
                  'Press **Ctrl+S** to save. '
                  'Files are stored in `~/Documents`. '
                  'See [shortcuts](https://example.com/help).',
                ),
              ),

              // Product description
              _exampleCard(
                'Product Card',
                const Textf(
                  '**Wireless Headphones**\n'
                  '==50% OFF== — Now *only* \$49^99^\n'
                  '[View details](https://example.com/product)',
                ),
              ),

              // Scientific content
              _exampleCard(
                'Scientific Text',
                const Textf(
                  'The equation E = mc^2^ shows mass-energy equivalence. '
                  'Water (H~2~O) and carbon dioxide (CO~2~) are essential molecules.',
                ),
              ),

              // i18n example
              _exampleCard(
                'Internationalization',
                const Textf(
                  // Imagine this comes from an .arb translation file
                  'Bienvenue sur **Flutter**, la façon *élégante* de créer des apps!',
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // Helper Widgets
  // ───────────────────────────────────────────────────────────────────────

  Widget _exampleCard(String title, Widget content) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 8),
            TextfOptions(
              onLinkTap: (url, _) => debugPrint('Example link: $url'),
              child: content,
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveEditingExample extends StatefulWidget {
  const new();

  @override
  State<_LiveEditingExample> createState() => _LiveEditingExampleState();
}

class _LiveEditingExampleState extends State<_LiveEditingExample> {
  late final TextfEditingController _controller = TextfEditingController(
    text: 'Edit **bold**, *italic*, `code`, or [link](https://example.com)',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      maxLines: null,
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        hintText: 'Type formatted text...',
      ),
    );
  }
}
