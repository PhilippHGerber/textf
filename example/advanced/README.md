# Textf Example App

This example app demonstrates various use cases of the Textf widget, showcasing its formatting capabilities and real-world applications.

## Getting Started

1. **Navigate to the example directory:**

    ```bash
    cd example/advanced
    ```

2. **Ensure Full Project Structure:**
    Run the following command within the `advanced` directory. This ensures all necessary platform-specific directories (`android`, `ios`, `web`, etc.) and files are present, even if they were missing (e.g., after cloning). It will *not* overwrite your existing code in `lib/` or your `pubspec.yaml`.

    ```bash
    flutter create .
    ```

3. **Ensure Dependencies are Installed:**

    Fetch the packages:

    ```bash
    flutter pub get
    ```

4. **Run the app:**

    ```bash
    flutter run
    ```

## What's Included

The example app contains:

- **TextfEditingController** - Live formatting in `TextField` and `TextFormField`
- **Theme Examples** - Neutral link/code defaults in light and dark mode
- **Headings** - ATX-style H1–H6 headings with `#` at line start
- **Basic Formatting** - Bold, italic, strikethrough, and code formatting examples
- **Nested Formatting** - Demonstration of proper nesting with different marker types
- **Complex Formatting** - Unicode support, custom styling, and overflow handling
- **URL Examples** - URL formatting and callback examples
- **Placeholder Example** - Inject widgets like `Icon` and `Image` inline
- **Chat Bubbles** - Interactive chat interface with formatted messages
- **Notifications** - System notification examples with formatted text

## Directory Structure

```bash
advanced
├── lib
│   ├── main.dart
│   ├── screens
│   │   ├── basic_formatting_screen.dart
│   │   ├── chat_example_screen.dart
│   │   ├── complex_formatting_screen.dart
│   │   ├── editing_controller_screen.dart
│   │   ├── headings_screen.dart
│   │   ├── home_screen.dart
│   │   ├── nested_formatting_screen.dart
│   │   ├── notification_example_screen.dart
│   │   ├── placeholder_example_screen.dart
│   │   ├── theme_example_screen.dart
│   │   └── url_example_screen.dart
│   └── widgets
│       └── example_card.dart
├── README.md
├── analysis_options.yaml
├── assets
│   └── fonts
│       ├── RobotoMono-Italic-VariableFont_wght.ttf
│       └── RobotoMono-VariableFont_wght.ttf
└── pubspec.yaml
```
