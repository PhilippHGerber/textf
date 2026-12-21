// ignore_for_file: no-magic-number

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:textf_docs/router/docs_routes.dart';
import 'package:textf_docs/seo/structured_data.dart';

import 'support/index_html.dart';

/// Client-side navigation keeps the route-scoped `FAQPage` JSON-LD on the
/// Overview route only; the static blocks in `web/index.html` are the
/// reference the generated JSON-LD must match.
void main() {
  test('Overview route carries the same FAQPage JSON-LD as the web shell', () {
    final json = StructuredData.faqPageForRoute(DocsRoutes.overview);

    expect(json, isNotNull);
    expect(jsonDecode(json ?? ''), jsonLdBlock('FAQPage'));
  });

  test('other routes carry no FAQPage JSON-LD', () {
    for (final path in [
      DocsRoutes.home,
      DocsRoutes.quickstart,
      DocsRoutes.formatting,
      DocsRoutes.editor,
      '/unknown',
    ]) {
      expect(StructuredData.faqPageForRoute(path), isNull, reason: path);
    }
  });

  test('web shell marks only the FAQPage block as route-managed', () {
    final blocks = jsonLdBlocks().map((b) => (type: b.json['@type'], id: b.id));

    expect(blocks, [
      (type: 'SoftwareApplication', id: null),
      (type: 'FAQPage', id: StructuredData.faqScriptId),
    ]);
  });
}
