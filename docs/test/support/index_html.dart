// ignore_for_file: avoid-top-level-members-in-tests, no-magic-number

import 'dart:convert';
import 'dart:io';

/// The web shell, `web/index.html`, read relative to the package root.
final String indexHtml = File('web/index.html').readAsStringSync();

/// A `<script type="application/ld+json">` block of [indexHtml].
typedef JsonLdBlock = ({String? id, Map<String, Object?> json});

/// Every JSON-LD block of [indexHtml], in document order, with the `id`
/// attribute of its script element.
List<JsonLdBlock> jsonLdBlocks() =>
    RegExp(
      r'<script type="application/ld\+json"(?: id="([^"]*)")?>(.*?)</script>',
      dotAll: true,
    ).allMatches(indexHtml).map((m) {
      return (id: m.group(1), json: jsonDecode(m.group(2) ?? '') as Map<String, Object?>);
    }).toList();

/// The single JSON-LD block of [indexHtml] whose `@type` is [type].
Map<String, Object?> jsonLdBlock(String type) =>
    jsonLdBlocks().map((b) => b.json).singleWhere((json) => json['@type'] == type);
