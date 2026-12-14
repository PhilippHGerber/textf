// ignore_for_file: no-magic-number

import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/constants.dart';
import 'package:textf/src/models/textf_token.dart';
import 'package:textf/src/parsing/components/pair_validator.dart';
import 'package:textf/src/parsing/textf_tokenizer.dart';

void main() {
  group('PairValidator', () {
    // ignore: avoid-late-keyword
    late TextfTokenizer tokenizer;

    setUp(() {
      tokenizer = TextfTokenizer();
    });

    /// Tokenizes [text], runs [PairValidator.identifyPairs], and returns
    /// the surviving pairs as a set of `"opener -> closer"` strings (each
    /// pair represented once, from the lower index to the higher).
    Set<String> resolvedPairs(String text) {
      final rawTokens = tokenizer.tokenize(text);
      final (:tokens, :pairs) = PairValidator.identifyPairs(rawTokens);
      final result = <String>{};
      pairs.forEach((key, value) {
        if (key < value) {
          result.add(
            '${(tokens[key] as FormatMarkerToken).value}'
            ' -> '
            '${(tokens[value] as FormatMarkerToken).value}',
          );
        }
      });
      return result;
    }

    // -------------------------------------------------------------------------
    // Code-boundary crossing removal
    // -------------------------------------------------------------------------

    group('no code spans', () {
      test('non-code pairs survive unaffected', () {
        expect(resolvedPairs('*text* **bold**'), {'* -> *', '** -> **'});
      });

      test('single pair survives', () {
        expect(resolvedPairs('~~strike~~'), {'~~ -> ~~'});
      });
    });

    group('code span not involved in crossing', () {
      test('non-code pair wrapping a code span both survive', () {
        expect(resolvedPairs('*text `code` more*'), {'* -> *', '` -> `'});
      });

      test('non-code pair adjacent to code span both survive', () {
        expect(resolvedPairs('*italic* `code`'), {'* -> *', '` -> `'});
      });

      test('stray unpaired marker inside code span leaves code pair intact', () {
        expect(resolvedPairs('`E=m*c`'), {'` -> `'});
      });
    });

    // Code spans are atomic (CommonMark §6.1): markers inside one are text, so
    // a pair can neither cross a code span nor sit inside one.
    group('code-span boundary crossing (M-6 regression cases)', () {
      test('opening marker before code, same-type closing marker inside code', () {
        expect(resolvedPairs('*text `start* end`'), {'` -> `'});
      });

      test('opening marker inside code, same-type closing marker after code', () {
        expect(resolvedPairs('`start *end` more*'), {'` -> `'});
      });

      test('outer markers pair around a code span, not with a marker inside it', () {
        expect(resolvedPairs('*text `E=m*c` more*'), {'* -> *', '` -> `'});
      });

      test('pairs outside code are unaffected by markers inside it', () {
        expect(
          resolvedPairs('**bold** *text `E=m*c` more* ~~strike~~'),
          {'** -> **', '* -> *', '` -> `', '~~ -> ~~'},
        );
      });
    });

    group('non-code pairs interior to a code span', () {
      test('italic pair entirely inside code span is removed', () {
        expect(resolvedPairs('`text *italic* more`'), {'` -> `'});
      });

      test('multiple interior pairs inside code span are all removed', () {
        expect(resolvedPairs('`*bold* and **more**`'), {'` -> `'});
      });
    });

    // -------------------------------------------------------------------------
    // Newline-crossing rejection
    // -------------------------------------------------------------------------

    group('allowNewlineCrossing: false (editing controller path)', () {
      Set<String> noNewline(String text) {
        final rawTokens = tokenizer.tokenize(text);
        final (:tokens, :pairs) = PairValidator.identifyPairs(
          rawTokens,
          allowNewlineCrossing: false,
        );
        final result = <String>{};
        pairs.forEach((key, value) {
          if (key < value) {
            result.add(
              '${(tokens[key] as FormatMarkerToken).value}'
              ' -> '
              '${(tokens[value] as FormatMarkerToken).value}',
            );
          }
        });
        return result;
      }

      test('cross-line superscript pairing is prevented', () {
        expect(noNewline('x^2\nmath x^2^'), {'^ -> ^'});
      });

      test('same-line superscript pairing still works', () {
        expect(noNewline('x^2^ is a formula'), {'^ -> ^'});
      });

      test('bold markers across lines do not pair', () {
        expect(noNewline('Hello **world\nand bold** here'), isEmpty);
      });

      test('bold markers across lone CR do not pair', () {
        expect(noNewline('Hello **world\rand bold** here'), isEmpty);
      });

      test('bold markers across CRLF do not pair', () {
        expect(noNewline('Hello **world\r\nand bold** here'), isEmpty);
      });

      test('cross-line superscript pairing across lone CR is prevented', () {
        expect(noNewline('x^2\rmath x^2^'), {'^ -> ^'});
      });

      test('independent same-line pairs on consecutive lines both survive', () {
        expect(noNewline('x^2^ and y^3^\na^2^ and b^3^'), {'^ -> ^'});
      });

      test('independent same-line pairs on consecutive lines separated by lone CR survive', () {
        expect(noNewline('**a**\r**b**'), {'** -> **'});
        expect(noNewline('x^2^ and y^3^\ra^2^ and b^3^'), {'^ -> ^'});
      });

      test('independent same-line pairs on consecutive lines separated by CRLF survive', () {
        expect(noNewline('**a**\r\n**b**'), {'** -> **'});
      });

      test('single-line formatting unaffected — control case', () {
        expect(noNewline('E = mc^2^'), {'^ -> ^'});
      });

      test('default allowNewlineCrossing: true still allows cross-line pairs', () {
        expect(resolvedPairs('Hello **world\nand bold** here'), {'** -> **'});
      });
    });

    // -------------------------------------------------------------------------
    // Improper nesting rejection
    // -------------------------------------------------------------------------

    group('improper nesting', () {
      test('overlapping * and _ pairs follow CommonMark first-closing-wins', () {
        // *foo _bar* baz_ — * closes first, discarding the intervening _.
        expect(resolvedPairs('*foo _bar* baz_'), {'* -> *'});
      });

      test('overlapping markers of different types follow first-closing-wins', () {
        // ~~strike with **bold~~ inner** — ~~ closes first, discarding the intervening **.
        expect(resolvedPairs('~~strike with **bold~~ inner**'), {'~~ -> ~~'});
        expect(resolvedPairs('*a ~~b* c~~'), {'* -> *'});
      });

      test('correctly nested different markers both survive', () {
        expect(resolvedPairs('**bold with _italic_**'), {'** -> **', '_ -> _'});
      });

      test('adjacent markers all survive', () {
        expect(resolvedPairs('**bold**_italic_`code`'), {'** -> **', '_ -> _', '` -> `'});
      });

      test('correctly nested same-character markers both survive', () {
        // closing __ must not have a space immediately before it
        expect(resolvedPairs('__bold with _italic_ end__'), {'__ -> __', '_ -> _'});
      });
    });

    // -------------------------------------------------------------------------
    // Maximum depth enforcement
    // -------------------------------------------------------------------------

    group('nesting depth limit', () {
      test('third-level pair is rejected, outer two survive', () {
        // Level 1: **, Level 2: _, Level 3: ~~ (rejected)
        expect(
          resolvedPairs('**level1 _level2 ~~level3~~_**'),
          {'** -> **', '_ -> _'},
        );
      });

      test('two siblings at depth 2 both survive', () {
        expect(
          resolvedPairs('**bold _italic_ and `code`**'),
          {'** -> **', '_ -> _', '` -> `'},
        );
      });

      test('only the deepest pair is invalidated in a four-level chain', () {
        // Level 1: **, Level 2: _, Level 3: ~~, Level 4: ` (rejected)
        expect(resolvedPairs('**_~~`code`~~_**'), {'** -> **', '_ -> _'});
      });
    });

    // -------------------------------------------------------------------------
    // Flanking rules
    // -------------------------------------------------------------------------

    group('flanking rules', () {
      test('bullet asterisk produces no pairs', () {
        expect(resolvedPairs('* Item'), isEmpty);
      });

      test('math expression asterisks produce no pairs', () {
        expect(resolvedPairs('2 * 3 * 4'), isEmpty);
      });

      test('bullet does not pair with inner italic marker', () {
        expect(resolvedPairs('* ==*NEW*=='), {'== -> ==', '* -> *'});
      });

      test('loose markers with surrounding spaces produce no pairs', () {
        expect(resolvedPairs('* loose italic *'), isEmpty);
      });

      test('tight italic still pairs normally', () {
        expect(resolvedPairs('*tight*'), {'* -> *'});
      });

      test('tight bold still pairs normally', () {
        expect(resolvedPairs('**bold**'), {'** -> **'});
      });

      test('subscript in non-whitespace context still pairs', () {
        expect(resolvedPairs('H~2~O'), {'~ -> ~'});
      });
    });

    // -------------------------------------------------------------------------
    // Delimiter run cutting and extension shim
    // -------------------------------------------------------------------------

    group('delimiter run resolution', () {
      test('unpaired * and _ runs emit literal TextTokens without splitting', () {
        final starRaw = tokenizer.tokenize('a****b');
        expect(starRaw.whereType<DelimiterRunToken>().single.length, 4);
        final starResult = PairValidator.identifyPairs(starRaw);
        expect(starResult.pairs, isEmpty);
        expect(starResult.tokens.whereType<FormatMarkerToken>(), isEmpty);
        expect(
          starResult.tokens.whereType<TextToken>().map((t) => t.value).join(),
          'a****b',
        );

        final underRaw = tokenizer.tokenize('foo____bar');
        final run = underRaw.whereType<DelimiterRunToken>().single;
        expect(run.length, 4);
        expect(run.canOpen, isFalse);
        expect(run.canClose, isFalse);
        final underResult = PairValidator.identifyPairs(underRaw);
        expect(underResult.pairs, isEmpty);
        expect(underResult.tokens.whereType<FormatMarkerToken>(), isEmpty);
        expect(
          underResult.tokens.whereType<TextToken>().map((t) => t.value).join(),
          'foo____bar',
        );
      });

      test('wrong-length extension runs emit a single literal TextToken without splitting', () {
        for (final input in ['+++a', '===a', '~~~a', '^^a', '====', '++++', '~~~~', '^^']) {
          final result = PairValidator.identifyPairs(tokenizer.tokenize(input));
          expect(result.pairs, isEmpty, reason: 'no pairs for "$input"');
          expect(
            result.tokens.whereType<FormatMarkerToken>(),
            isEmpty,
            reason: 'no FormatMarkerToken for "$input"',
          );
          expect(
            result.tokens.whereType<TextToken>().map((t) => t.value).join(),
            input,
            reason: 'verbatim text for "$input"',
          );
        }
      });

      test('adjacent same-kind delimiter runs never form an empty pair', () {
        final raw = <TextfToken>[
          const DelimiterRunToken(kTilde, position: 0, length: 2, canOpen: true, canClose: false),
          const DelimiterRunToken(kTilde, position: 2, length: 2, canOpen: false, canClose: true),
        ];
        final result = PairValidator.identifyPairs(raw);
        expect(result.pairs, isEmpty);
        expect(result.tokens.whereType<FormatMarkerToken>(), isEmpty);
        expect(result.tokens.whereType<TextToken>().map((t) => t.value).join(), '~~~~');
      });
    });

    // -------------------------------------------------------------------------
    // Superscript & subscript no-whitespace rule
    // -------------------------------------------------------------------------

    group('script no-whitespace rule', () {
      test('rejects scripts spanning ASCII space, tab, or line breaks', () {
        expect(resolvedPairs('x^2 + y^2'), isEmpty);
        expect(resolvedPairs('10~20 und 30~40'), isEmpty);
        expect(resolvedPairs('^a\tb^'), isEmpty);
        expect(resolvedPairs('~a\nb~'), isEmpty);
        expect(resolvedPairs('^a\rb^'), isEmpty);
        expect(resolvedPairs('~a\r\nb~'), isEmpty);
      });

      test('allows later valid script after an earlier disqualified opener', () {
        final raw = tokenizer.tokenize('x^2 + y^2^');
        final (:tokens, :pairs) = PairValidator.identifyPairs(raw);
        expect(pairs.length, 2); // one pair (bidirectional)
        final openIdx = pairs.keys.reduce((a, b) => a < b ? a : b);
        final closeIdx = pairs[openIdx]!;
        expect(tokens[openIdx].position, 7);
        expect(tokens[closeIdx].position, 9);
      });

      test('allows U+00A0 no-break space and link destination/title whitespace', () {
        expect(resolvedPairs('^a\u00A0b^'), {'^ -> ^'});
        expect(resolvedPairs('~a\u00A0b~'), {'~ -> ~'});
        expect(resolvedPairs('^[1](http://a.b "Quelle eins")^'), {'^ -> ^'});
        expect(resolvedPairs('~a~ ~b~'), {'~ -> ~'});
      });

      test('rejects whitespace inside nested code span or link text', () {
        expect(resolvedPairs('^`a b`^'), {'` -> `'});
        expect(resolvedPairs('^[a b](u)^'), isEmpty);
      });

      test('does not affect non-script markers', () {
        expect(resolvedPairs('~~a b~~ ++c d++ ==e f== **g h**'), {
          '~~ -> ~~',
          '++ -> ++',
          '== -> ==',
          '** -> **',
        });
      });

      test('scales linearly on marker-heavy script input', () {
        // Repeated unpaired/disqualified carets and tildes separated by spaces.
        const smallN = 1000;
        const largeN = 8000;
        final smallInput = List.filled(smallN, 'x^2 + 10~20 ').join();
        final largeInput = List.filled(largeN, 'x^2 + 10~20 ').join();

        // Warm up.
        for (var i = 0; i < 5; i++) {
          PairValidator.identifyPairs(tokenizer.tokenize(smallInput));
        }

        final smallWatch = Stopwatch()..start();
        for (var i = 0; i < 5; i++) {
          PairValidator.identifyPairs(tokenizer.tokenize(smallInput));
        }
        smallWatch.stop();

        final largeWatch = Stopwatch()..start();
        for (var i = 0; i < 5; i++) {
          PairValidator.identifyPairs(tokenizer.tokenize(largeInput));
        }
        largeWatch.stop();

        final smallPerChar = smallWatch.elapsedMicroseconds / smallInput.length;
        final largePerChar = largeWatch.elapsedMicroseconds / largeInput.length;
        // 8x input: quadratic would be ~8x per-char; linear stays near 1x.
        expect(largePerChar, lessThan(smallPerChar * 3.5));
      });
    });
  });
}
