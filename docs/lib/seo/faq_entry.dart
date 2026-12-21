/// A single question and answer shown in the Overview FAQ.
///
/// Answers are plain text: the same strings appear verbatim in the visible
/// FAQ section, in the `FAQPage` JSON-LD of `web/index.html` and in its
/// `<noscript>` fallback, and `test/faq_parity_test.dart` keeps them in sync.
final class FaqEntry {
  const new({required this.question, required this.answer});

  final String question;
  final String answer;
}

/// The FAQ shown on the Overview page, in display order.
const List<FaqEntry> faqEntries = [
  FaqEntry(
    question: 'What is Textf?',
    answer:
        'Textf is a Flutter package for markdown-like inline text formatting. The Textf widget '
        "is a drop-in replacement for Flutter's Text widget: pass it a string with markers such "
        'as **bold**, *italic* or `code` and it renders the formatted text.',
  ),
  FaqEntry(
    question: 'How is Textf different from a full Markdown package?',
    answer:
        'Textf is built for short inline text such as labels, chat messages and notifications, '
        'not for documents. It parses a string in linear time and renders it through a Text '
        'widget. Of the block-level syntax it supports only ATX headings and thematic breaks; '
        'lists, tables, blockquotes and raw HTML are not rendered.',
  ),
  FaqEntry(
    question: 'Can Textf format text live in a TextField?',
    answer:
        'Yes. TextfEditingController is a drop-in replacement for TextEditingController that '
        'styles the formatting while the user types. Every character, markers included, stays '
        'a cursor position, so editing and selection work as in a plain text field.',
  ),
  FaqEntry(
    question: 'Does Textf have any dependencies?',
    answer:
        'No. Textf depends only on the Flutter SDK and uses no third-party packages. It builds '
        "on Flutter's widgets layer, so it works with Material, Cupertino or a custom design "
        'system.',
  ),
  FaqEntry(
    question: 'Which formatting does Textf support?',
    answer:
        'Bold, italic, strikethrough, underline, highlight, inline code, superscript, '
        'subscript, links and widget placeholders, plus ATX headings (# to ######) and '
        'thematic breaks (---, *** or ___) on their own line.',
  ),
  FaqEntry(
    question: 'How deeply can formatting be nested?',
    answer:
        'Two levels. For example, **bold _italic_** renders italic text inside bold text. '
        'Markers nested deeper render as plain text instead of breaking the surrounding output.',
  ),
];
