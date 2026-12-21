import 'dart:convert';

import '../router/docs_routes.dart';
import 'faq_entry.dart';

/// Route-scoped JSON-LD structured data.
///
/// The `SoftwareApplication` block in `web/index.html` is global and never
/// changes. The `FAQPage` block describes the FAQ that only the Overview page
/// renders, so it belongs to that route alone.
abstract final class StructuredData {
  /// The `id` of the `FAQPage` `<script type="application/ld+json">` element
  /// in the document head.
  static const faqScriptId = 'faq-jsonld';

  /// Returns the `FAQPage` JSON-LD for [path], or null if the route does not
  /// show the FAQ.
  static String? faqPageForRoute(String path) => path == DocsRoutes.overview ? _faqPageJson : null;

  static final String _faqPageJson = jsonEncode({
    '@context': 'https://schema.org',
    '@type': 'FAQPage',
    'mainEntity': [
      for (final entry in faqEntries)
        {
          '@type': 'Question',
          'name': entry.question,
          'acceptedAnswer': {'@type': 'Answer', 'text': entry.answer},
        },
    ],
  });
}
