// ignore_for_file: no-magic-number

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:textf_docs/router/docs_routes.dart';
import 'package:textf_docs/seo/structured_data.dart';

/// Client-side navigation keeps the route-scoped `FAQPage` JSON-LD on the
/// Overview route only; the static blocks in `web/index.html` are the
/// reference the generated JSON-LD must match.
void main() {
  final html = File('web/index.html').readAsStringSync();

  Map<String, Object?> staticBlock(String type) =>
      RegExp(
            r'<script type="application/ld\+json"[^>]*>(.*?)</script>',
            dotAll: true,
          )
          .allMatches(html)
          .map((m) => jsonDecode(m.group(1) ?? '') as Map<String, Object?>)
          .singleWhere(
            (b) => b['@type'] == type,
          );

  test('Overview route carries the same FAQPage JSON-LD as the web shell', () {
    final json = StructuredData.faqPageForRoute(DocsRoutes.overview);

    expect(json, isNotNull);
    expect(jsonDecode(json ?? ''), staticBlock('FAQPage'));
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
    final ids = {
      for (final m in RegExp(
        r'<script type="application/ld\+json"( id="([^"]*)")?>(.*?)</script>',
        dotAll: true,
      ).allMatches(html))
        (jsonDecode(m.group(3) ?? '') as Map<String, Object?>)['@type']: m.group(2),
    };

    expect(ids, {'SoftwareApplication': null, 'FAQPage': StructuredData.faqScriptId});
  });
}
