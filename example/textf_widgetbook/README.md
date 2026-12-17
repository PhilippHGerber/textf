# Textf Widgetbook

A workspace-only example (not published) providing an interactive [Widgetbook](https://www.widgetbook.io/) catalog for `textf`.

## What's Included

The catalog organizes `Textf` and `TextfEditingController` use cases under `lib/use_cases/`:

- **Basic formatting** (`basic_formatting_use_case.dart`)
- **Headings** (`headings_use_case.dart`)
- **Links** (`link_formatting_use_case.dart`)
- **Nested formatting** (`nested_formatting_use_case.dart`)
- **Overflow handling** (`overflow_use_case.dart`)
- **RTL text** (`rtl_use_case.dart`)
- **Style inheritance** (`style_inheritance_use_case.dart`)
- **Text properties** (`text_properties_use_case.dart`)
- **`TextfEditingController`** (`textf_editing_controller_use_case.dart`)
- **`TextfOptions`** (`textf_options_use_case.dart`)
- **Thematic breaks** (`thematic_break_use_case.dart`)

The Widgetbook shell (`lib/widgetbook.dart`) includes addons for viewports, light/dark and `FlexColorScheme` themes, text scaling, and locales (including RTL).

## Running

Platform folders are not checked in, so generate them before running:

```bash
cd example/textf_widgetbook
flutter create --platforms=macos,web .
flutter run -d chrome   # or -d macos
```

`textf` resolves from the repository root's `pubspec.yaml` via Dart pub workspace resolution (`resolution: workspace`).

## Regenerating Use Cases

If you add or modify `@widgetbook.UseCase` annotations in `lib/use_cases/`, regenerate `lib/widgetbook.directories.g.dart`:

```bash
dart run build_runner build --delete-conflicting-outputs
```
