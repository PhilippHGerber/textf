import 'package:universal_web/web.dart' as web;

import 'page_meta.dart';
import 'route_meta.dart';
import 'structured_data.dart';

/// Updates the HTML document's SEO meta tags for the current route.
///
/// Call [updateForRoute] from a router listener in `main()` so that every
/// navigation updates the page title, description, canonical URL, Open Graph
/// tags, Twitter Card tags and route-scoped JSON-LD in place. The global
/// `SoftwareApplication` JSON-LD is never touched.
abstract final class MetaTagsService {
  /// Updates all meta tags to reflect the page registered for [path].
  static void updateForRoute(String path) {
    _apply(RouteMeta.forRoute(path));
    _setJsonLd(StructuredData.faqScriptId, StructuredData.faqPageForRoute(path));
  }

  static void _apply(PageMeta meta) {
    web.document.title = meta.fullTitle;
    _setContent('meta-description', meta.description);
    _setHref('canonical-link', meta.canonicalUrl);
    _setContent('og-title', meta.fullTitle);
    _setContent('og-description', meta.description);
    _setContent('og-url', meta.canonicalUrl);
    _setContent('twitter-title', meta.fullTitle);
    _setContent('twitter-description', meta.description);
  }

  static void _setContent(String id, String value) =>
      web.document.getElementById(id)?.setAttribute('content', value);

  static void _setHref(String id, String value) =>
      web.document.getElementById(id)?.setAttribute('href', value);

  /// Puts [json] into the JSON-LD script element with [id], creating it in
  /// the head if needed, or removes that element when [json] is null.
  static void _setJsonLd(String id, String? json) {
    final existing = web.document.getElementById(id);
    if (json == null) {
      existing?.remove();

      return;
    }
    (existing ?? _appendJsonLdScript(id)).textContent = json;
  }

  static web.Element _appendJsonLdScript(String id) {
    final script = web.document.createElement('script')
      ..id = id
      ..setAttribute('type', 'application/ld+json');
    web.document.head?.append(script);

    return script;
  }
}
