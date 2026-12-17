// example/textf_core/lib/screens/basic_formatting_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:textf/textf.dart';

import '../widgets/example_card.dart';

class BasicFormattingScreen extends StatelessWidget {
  const new({
    required this.currentThemeMode,
    required this.toggleThemeMode,
    super.key,
  });
  final ThemeMode currentThemeMode;
  final VoidCallback toggleThemeMode;

  static const double _cardSpacing = 16;

  @override
  Widget build(BuildContext context) {
    // Determine the icon based on the current theme mode
    final Brightness currentBrightness = Theme.of(context).brightness;
    final IconData themeIcon = currentBrightness == Brightness.dark
        ? Icons.light_mode_outlined
        : Icons.dark_mode_outlined;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Basic Formatting'),
        actions: [
          IconButton(
            icon: Icon(themeIcon),
            tooltip: 'Toggle Theme',
            onPressed: toggleThemeMode,
          ),
        ],
      ),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            ExampleCard(
              title: 'Bold',
              description: 'Use ** or __ to make text bold',
              code: "Textf('This is **bold** text')",
              child: Textf('This is **bold** text'),
            ),
            SizedBox(height: _cardSpacing),
            ExampleCard(
              title: 'Italic',
              description: 'Use * or _ to make text italic',
              code: "Textf('This is *italic* text')",
              child: Textf('This is *italic* text'),
            ),
            SizedBox(height: _cardSpacing),
            ExampleCard(
              title: 'Bold and Italic',
              description: 'Use *** or ___ for both bold and italic',
              code: "Textf('This is ***bold and italic*** text')",
              child: Textf('This is ***bold and italic*** text'),
            ),
            SizedBox(height: _cardSpacing),
            ExampleCard(
              title: 'Strikethrough',
              description: 'Use ~~ for strikethrough text',
              code: "Textf('This is ~~strikethrough~~ text')",
              child: Textf('This is ~~strikethrough~~ text'),
            ),
            SizedBox(height: _cardSpacing),
            ExampleCard(
              title: 'Underline',
              description: 'Use ++ for underlined text',
              code: "Textf('This is ++underlined++ text')",
              child: Textf('This is ++underlined++ text'),
            ),
            SizedBox(height: _cardSpacing),
            ExampleCard(
              title: 'Highlight',
              description: 'Use == for highlighted text (translucent yellow by default)',
              code: "Textf('This is ==highlighted== text')",
              child: Textf('This is ==highlighted== text'),
            ),
            SizedBox(height: _cardSpacing),
            ExampleCard(
              title: 'Code',
              description:
                  'Use backticks for inline code (faint tint of the text color by default)',
              code: "Textf('This is `code` text')",
              child: Textf('This is `code` text'),
            ),
            SizedBox(height: _cardSpacing),
            ExampleCard(
              title: 'Escaped Characters',
              description: 'Use backslash to escape formatting characters',
              code: r"Textf('Escape: \*bold\*, \_italic\_, \~\~strike\~\~, \+\+underline\+\+, \=\=highlight\=\=, \`code\`')",
              child: Textf(
                r'Escape: \*bold\*, \_italic\_, \~\~strike\~\~, \+\+underline\+\+, \=\=highlight\=\=, \`code\`',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
