import '../models/textf_token.dart';
import '../parsing/components/pair_validator.dart';
import '../parsing/textf_tokenizer.dart';
import 'textf_cache.dart';
import 'textf_limits.dart';

/// Shared static cache for tokenization and pair resolution results.
///
/// Used by both `TextfParser` (read-only widgets) and `TextfSpanBuilder`
/// (editing controllers) to avoid duplicate caching of identical data.
class TextfTokenCache {
  new _();

  static final TextfTokenizer _tokenizer = TextfTokenizer();

  /// Single shared LRU cache keyed by (text, allowNewlineCrossing, asLinkText).
  ///
  /// A string tokenizes differently as link text than at top level, so the
  /// link-text mode is part of the key.
  static final TextfCache<_CacheKey, TokenCacheEntry> _cache =
      TextfCache<_CacheKey, TokenCacheEntry>(
        maxEntries: TextfLimits.maxCacheEntries,
        maxTotalChars: TextfLimits.maxCacheTotalCharacters,
        getCharCount: (key) => key.text.length,
      );

  /// Retrieves tokenized text and valid pairs, utilizing the shared LRU cache.
  ///
  /// Strings longer than [TextfLimits.maxCacheKeyLength] are parsed on-demand
  /// without caching to prevent memory bloat.
  ///
  /// With [asLinkText] set, [text] is tokenized as the text of a link: inline
  /// content only, without headings, thematic breaks or links.
  static TokenCacheEntry getTokensAndPairs(
    String text, {
    bool allowNewlineCrossing = true,
    bool asLinkText = false,
  }) {
    if (text.length > TextfLimits.maxCacheKeyLength) {
      return _tokenizeAndPair(
        text,
        allowNewlineCrossing: allowNewlineCrossing,
        asLinkText: asLinkText,
      );
    }

    final key = (text: text, allowNewlineCrossing: allowNewlineCrossing, asLinkText: asLinkText);
    final cached = _cache.get(key);
    if (cached != null) {
      return cached;
    }

    final entry = _tokenizeAndPair(
      text,
      allowNewlineCrossing: allowNewlineCrossing,
      asLinkText: asLinkText,
    );
    _cache.set(key, entry);

    return entry;
  }

  static TokenCacheEntry _tokenizeAndPair(
    String text, {
    required bool allowNewlineCrossing,
    required bool asLinkText,
  }) {
    final rawTokens = _tokenizer.tokenize(
      text,
      allowNewlineCrossing: allowNewlineCrossing,
      asLinkText: asLinkText,
    );
    final (:tokens, :pairs) = PairValidator.identifyPairs(
      rawTokens,
      allowNewlineCrossing: allowNewlineCrossing,
    );
    return TokenCacheEntry(tokens, pairs);
  }

  /// Clears the shared token cache.
  static void clearCache() {
    _cache.clear();
  }

  /// Number of entries currently in the cache (useful for testing).
  static int get cacheLength => _cache.length;
}

typedef _CacheKey = ({String text, bool allowNewlineCrossing, bool asLinkText});

/// Cached result of tokenization and pair resolution.
class TokenCacheEntry {
  /// Creates a new cache entry.
  const new(this.tokens, this.validPairs);

  /// The tokenized text.
  final List<TextfToken> tokens;

  /// Map of matching format marker pairs (open index → close index and vice versa).
  final Map<int, int> validPairs;
}
