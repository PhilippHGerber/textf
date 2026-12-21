import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:textf_docs/seo/faq_entry.dart';

/// The web shell must serve the same Q&As as the Overview page, so crawlers
/// that skip JavaScript see exactly what visitors see.
void main() {
  final html = File('web/index.html').readAsStringSync();

  List<Map<String, Object?>> jsonLdBlocks() => RegExp(
    r'<script type="application/ld\+json"[^>]*>(.*?)</script>',
    dotAll: true,
  ).allMatches(html).map((m) => jsonDecode(m.group(1) ?? '') as Map<String, Object?>).toList();

  String collapse(String s) => s.replaceAll(RegExp(r'\s+'), ' ');

  String escapeHtml(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');

  test('FAQPage JSON-LD lists the FAQ entries in order', () {
    final faqPage = jsonLdBlocks().singleWhere((b) => b['@type'] == 'FAQPage');
    final questions = (faqPage['mainEntity'] as List<Object?>?)?.cast<Map<String, Object?>>() ?? [];

    expect(faqPage['@context'], 'https://schema.org');
    expect(questions.map((q) => q['@type']), everyElement('Question'));
    expect(questions.map((q) => q['name']), faqEntries.map((e) => e.question));
    final answers = questions.map((q) => q['acceptedAnswer'] as Map<String, Object?>?);
    expect(answers.map((a) => a?['@type']), everyElement('Answer'));
    expect(answers.map((a) => a?['text']), faqEntries.map((e) => e.answer));
  });

  test('SoftwareApplication JSON-LD is still present', () {
    expect(jsonLdBlocks().where((b) => b['@type'] == 'SoftwareApplication'), hasLength(1));
  });

  test('noscript fallback contains every FAQ question and answer', () {
    final noscript = collapse(
      RegExp('<noscript>(.*?)</noscript>', dotAll: true).firstMatch(html)?.group(1) ?? '',
    );
    for (final entry in faqEntries) {
      expect(noscript, contains(escapeHtml(entry.question)));
      expect(noscript, contains(escapeHtml(entry.answer)));
    }
  });
}
