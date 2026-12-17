// example/lib/screens/home_screen.dart
import 'package:material_ui/material_ui.dart';

import 'basic_formatting_screen.dart';
import 'chat_example_screen.dart';
import 'complex_formatting_screen.dart';
import 'editing_controller_screen.dart';
import 'headings_screen.dart';
import 'nested_formatting_screen.dart';
import 'notification_example_screen.dart';
import 'placeholder_example_screen.dart';
import 'theme_example_screen.dart';
import 'url_example_screen.dart';

class HomeScreen extends StatelessWidget {
  const new({
    required this.currentThemeMode,
    required this.toggleThemeMode,
    super.key,
  });
  final ThemeMode currentThemeMode;
  final VoidCallback toggleThemeMode;

  @override
  Widget build(BuildContext context) {
    // Determine the icon based on the current theme mode
    final Brightness currentBrightness = Theme.of(context).brightness;
    final IconData themeIcon = currentBrightness == Brightness.dark
        ? Icons
              .light_mode_outlined // Icon to show when it's dark (will switch to light)
        : Icons.dark_mode_outlined; // Icon to show when it's light (will switch to dark)

    return Scaffold(
      appBar: AppBar(
        title: const Text('Textf Examples'),
        actions: [
          IconButton(
            icon: Icon(themeIcon),
            tooltip: 'Toggle Theme',
            onPressed: toggleThemeMode, // Use the callback passed down
          ),
        ],
      ),
      body: SelectionArea(
        child: ListView(
          children: [
            _buildExampleTile(
              context,
              const Text('TextfEditingController'),
              const Text('Live formatting in TextField & TextFormField'),
              EditingControllerScreen(
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Theme Examples'),
              const Text('Neutral link/code defaults in light and dark mode'),
              ThemeExampleScreen(
                // Pass down theme info
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Headings'),
              const Text('ATX-style H1–H6 headings with # at line start'),
              HeadingsScreen(
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Basic Formatting'),
              const Text('Simple examples of bold, italic, strikethrough, and code formatting'),
              BasicFormattingScreen(
                // Pass down theme info
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Nested Formatting'),
              const Text('Examples of nested formatting styles'),
              NestedFormattingScreen(
                // Pass down theme info
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Complex Formatting'),
              const Text('More advanced text formatting combinations'),
              ComplexFormattingScreen(
                // Pass down theme info
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('URL Examples'),
              const Text('Examples of URL formatting and interaction'),
              UrlExampleScreen(
                // Pass down theme info
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Placeholder Example'),
              const Text('Inject widgets like Icons and Images inline'),
              PlaceholderExampleScreen(
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Chat Bubble Example'),
              const Text('Formatted text inside chat bubbles'),
              ChatExampleScreen(
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
            _buildExampleTile(
              context,
              const Text('Notification Example'),
              const Text('Formatted text in notification cards'),
              NotificationExampleScreen(
                currentThemeMode: currentThemeMode,
                toggleThemeMode: toggleThemeMode,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExampleTile(
    BuildContext context,
    Widget title,
    Widget subtitle,
    Widget destination, // Destination now already has theme info
  ) {
    return Card(
      // Use theme card settings
      // margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), // Reduced vertical margin
      child: ListTile(
        title: title,
        subtitle: subtitle,
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () async {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(builder: (context) => destination),
          );
        },
      ),
    );
  }
}
