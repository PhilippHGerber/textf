// ignore_for_file: no-magic-number

import 'package:flutter_test/flutter_test.dart';
import 'package:textf/src/core/constants.dart';
import 'package:textf/src/models/textf_token.dart';
import 'package:textf/src/parsing/textf_tokenizer.dart';

void main() {
  group('Tokenizer Tests', () {
    // ignore: avoid-late-keyword
    late TextfTokenizer tokenizer;

    setUp(() {
      tokenizer = TextfTokenizer();
    });

    group('Basic Tokenization', () {
      test('Empty text returns empty list', () {
        final tokens = tokenizer.tokenize('');
        expect(tokens, isEmpty);
      });

      test('Plain text returns single text token', () {
        final tokens = tokenizer.tokenize('plain text');
        expect(tokens.length, 1);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value, 'plain text');
        expect(tokens.first.position, 0);
        expect(tokens.first.length, 10);
      });

      test('Whitespace-only text returns single text token', () {
        final tokens = tokenizer.tokenize('   \t\n');
        expect(tokens.length, 1);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value, '   \t\n');
      });
    });

    group('Bold Formatting', () {
      test('Bold text with asterisks', () {
        final tokens = tokenizer.tokenize('This is **bold** text');
        expect(tokens.length, 5);
        final t0 = tokens.first as TextToken;
        expect(t0.value, 'This is ');
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kAsterisk);
        expect(t1.length, 2);
        final t2 = tokens[2] as TextToken;
        expect(t2.value, 'bold');
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kAsterisk);
        expect(t3.length, 2);
        final t4 = tokens[4] as TextToken;
        expect(t4.value, ' text');
      });

      test('Bold text with underscores', () {
        final tokens = tokenizer.tokenize('This is __bold__ text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kUnderscore);
        expect(t1.length, 2);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kUnderscore);
        expect(t3.length, 2);
      });

      test('Bold marker at beginning of text', () {
        final tokens = tokenizer.tokenize('**Bold** at start');
        expect(tokens.length, 4);
        final t0 = tokens.first as DelimiterRunToken;
        expect(t0.charCode, kAsterisk);
        expect(t0.length, 2);
        final t1 = tokens[1] as TextToken;
        expect(t1.value, 'Bold');
      });

      test('Bold marker at end of text', () {
        final tokens = tokenizer.tokenize('End with **bold**');
        expect(tokens.length, 4);
        final t2 = tokens[2] as TextToken;
        expect(t2.value, 'bold');
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kAsterisk);
        expect(t3.length, 2);
      });
    });

    group('Italic Formatting', () {
      test('Italic text with asterisks', () {
        final tokens = tokenizer.tokenize('This is *italic* text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kAsterisk);
        expect(t1.length, 1);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kAsterisk);
        expect(t3.length, 1);
      });

      test('Italic text with underscores', () {
        final tokens = tokenizer.tokenize('This is _italic_ text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kUnderscore);
        expect(t1.length, 1);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kUnderscore);
        expect(t3.length, 1);
      });

      test('Italic marker at beginning of text', () {
        final tokens = tokenizer.tokenize('*Italic* at start');
        expect(tokens.length, 4);
        final t0 = tokens.first as DelimiterRunToken;
        expect(t0.charCode, kAsterisk);
        expect(t0.length, 1);
      });

      test('Italic marker at end of text', () {
        final tokens = tokenizer.tokenize('End with _italic_');
        expect(tokens.length, 4);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kUnderscore);
        expect(t3.length, 1);
      });
    });

    group('Bold-Italic Formatting', () {
      test('Bold-italic text with asterisks', () {
        final tokens = tokenizer.tokenize('This is ***bold-italic*** text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kAsterisk);
        expect(t1.length, 3);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kAsterisk);
        expect(t3.length, 3);
      });

      test('Bold-italic text with underscores', () {
        final tokens = tokenizer.tokenize('This is ___bold-italic___ text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kUnderscore);
        expect(t1.length, 3);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kUnderscore);
        expect(t3.length, 3);
      });
    });

    group('Strikethrough Formatting', () {
      test('Strikethrough text', () {
        final tokens = tokenizer.tokenize('This is ~~strikethrough~~ text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kTilde);
        expect(t1.length, 2);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kTilde);
        expect(t3.length, 2);
      });

      test('Single tilde is recognized as subscript delimiter run', () {
        final tokens = tokenizer.tokenize('This is ~subscript~ text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kTilde);
        expect(t1.length, 1);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kTilde);
        expect(t3.length, 1);
      });
    });

    group('Script Formatting', () {
      test('Superscript text', () {
        final tokens = tokenizer.tokenize('This is ^superscript^ text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kCaret);
        expect(t1.length, 1);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kCaret);
        expect(t3.length, 1);
      });

      test('Subscript text', () {
        final tokens = tokenizer.tokenize('This is ~subscript~ text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kTilde);
        expect(t1.length, 1);
        final t3 = tokens[3] as DelimiterRunToken;
        expect(t3.charCode, kTilde);
        expect(t3.length, 1);
      });
    });

    group('Whole Delimiter Runs', () {
      test('Emits runs of length 4+ whole for every delimiter character', () {
        for (final entry in const <int, String>{
          kAsterisk: '****',
          kUnderscore: '_____',
          kTilde: '~~~~',
          kCaret: '^^^^',
          kPlus: '++++',
          kEquals: '====',
        }.entries) {
          final tokens = tokenizer.tokenize('a${entry.value}b');
          expect(tokens, hasLength(3), reason: entry.value);
          final run = tokens[1] as DelimiterRunToken;
          expect(run.charCode, entry.key);
          expect(run.position, 1);
          expect(run.length, entry.value.length);
        }
      });

      test('Keeps single + and = inside plain TextToken', () {
        final tokens = tokenizer.tokenize('a + b = c');
        expect(tokens, hasLength(1));
        expect((tokens.single as TextToken).value, 'a + b = c');
      });
    });

    group('Code Formatting', () {
      test('Inline code', () {
        final tokens = tokenizer.tokenize('This is `code` text');
        expect(tokens.length, 5);
        final t1 = tokens[1] as FormatMarkerToken;
        expect(t1.markerType, FormatMarkerType.code);
        expect(t1.value, '`');
        final t3 = tokens[3] as FormatMarkerToken;
        expect(t3.markerType, FormatMarkerType.code);
        expect(t3.value, '`');
      });

      test('A backslash inside code is literal and does not escape the closer', () {
        final tokens = tokenizer.tokenize(r'This `code has \` character` inside');
        // CommonMark §6.1: the span closes at the first backtick after `has \`;
        // the last backtick has no closer and stays text.
        expect(tokens.length, 5);
        expect((tokens[1] as FormatMarkerToken).markerType, FormatMarkerType.code);
        expect((tokens[2] as TextToken).value, r'code has \');
        expect((tokens[3] as FormatMarkerToken).markerType, FormatMarkerType.code);
        expect((tokens[4] as TextToken).value, ' character` inside');
      });
    });

    group('Escape Sequences', () {
      test('Escaped asterisk', () {
        // Each \* produces EscapeMarkerToken + TextToken("*"), so 2 extra tokens.
        final tokens = tokenizer.tokenize(r'This is \*not italic\*');
        expect(tokens.length, 6);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value, 'This is ');
        expect(tokens[1], isA<EscapeMarkerToken>());
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, '*');
        expect(tokens[3], isA<TextToken>());
        expect((tokens[3] as TextToken).value, 'not italic');
        expect(tokens[4], isA<EscapeMarkerToken>());
        expect(tokens[5], isA<TextToken>());
        expect((tokens[5] as TextToken).value, '*');
      });

      test('Escaped underscore', () {
        // Each \_ produces EscapeMarkerToken + TextToken("_"), so 2 extra tokens.
        final tokens = tokenizer.tokenize(r'This is \_not italic\_');
        expect(tokens.length, 6);
        expect(tokens[1], isA<EscapeMarkerToken>());
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, '_');
        expect(tokens[4], isA<EscapeMarkerToken>());
        expect(tokens[5], isA<TextToken>());
        expect((tokens[5] as TextToken).value, '_');
      });

      test('Escaped tilde', () {
        // Each \~ produces EscapeMarkerToken + TextToken("~"), so 2 extra tokens.
        final tokens = tokenizer.tokenize(r'This is \~not tilde\~');
        expect(tokens.length, 6);
        expect(tokens[1], isA<EscapeMarkerToken>());
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, '~');
        expect(tokens[4], isA<EscapeMarkerToken>());
        expect(tokens[5], isA<TextToken>());
        expect((tokens[5] as TextToken).value, '~');
      });

      test('Escaped backtick', () {
        // Each \` produces EscapeMarkerToken + TextToken("`"), so 2 extra tokens.
        final tokens = tokenizer.tokenize(r'This is \`not code\`');
        expect(tokens.length, 6);
        expect(tokens[1], isA<EscapeMarkerToken>());
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, '`');
        expect(tokens[4], isA<EscapeMarkerToken>());
        expect(tokens[5], isA<TextToken>());
        expect((tokens[5] as TextToken).value, '`');
      });

      test('Escaped backslash', () {
        // \\ produces EscapeMarkerToken + TextToken("\"), adding one extra token.
        final tokens = tokenizer.tokenize(r'This is \\backslash');
        expect(tokens.length, 4);
        expect(tokens[1], isA<EscapeMarkerToken>());
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, r'\');
        expect(tokens[3], isA<TextToken>());
        expect((tokens[3] as TextToken).value, 'backslash');
      });

      test('Multiple escaped characters', () {
        // Each \* produces EscapeMarkerToken + TextToken("*"), so 3×2 = 6 extra
        // tokens alongside the leading and trailing TextTokens.
        final tokens = tokenizer.tokenize(r'This has \*\*\* many escapes');
        expect(tokens.length, 8);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value, 'This has ');
        expect(tokens[1], isA<EscapeMarkerToken>());
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, '*');
        expect(tokens[3], isA<EscapeMarkerToken>());
        expect(tokens[4], isA<TextToken>());
        expect((tokens[4] as TextToken).value, '*');
        expect(tokens[5], isA<EscapeMarkerToken>());
        expect(tokens[6], isA<TextToken>());
        expect((tokens[6] as TextToken).value, '*');
        expect(tokens[7], isA<TextToken>());
        expect((tokens[7] as TextToken).value, ' many escapes');
      });

      test('Escape followed by non-special character is treated literally', () {
        final tokens = tokenizer.tokenize(r'This has \a normal character');
        expect(tokens.length, 1);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value, r'This has \a normal character');
      });

      test('Escape at end of string is preserved', () {
        final tokens = tokenizer.tokenize(r'Text ending with backslash \');
        expect(tokens.length, 1);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value, r'Text ending with backslash \');
      });
    });

    group('Nested Formatting Markers', () {
      test('Bold with nested italic using different marker types', () {
        final tokens = tokenizer.tokenize('**Bold with _nested italic_**');
        expect(tokens.length, 6);
        final t0 = tokens.first as DelimiterRunToken;
        expect(t0.charCode, kAsterisk);
        expect(t0.length, 2);
        final t1 = tokens[1] as TextToken;
        expect(t1.value, 'Bold with ');
        final t2 = tokens[2] as DelimiterRunToken;
        expect(t2.charCode, kUnderscore);
        expect(t2.length, 1);
        final t3 = tokens[3] as TextToken;
        expect(t3.value, 'nested italic');
        final t4 = tokens[4] as DelimiterRunToken;
        expect(t4.charCode, kUnderscore);
        expect(t4.length, 1);
        final t5 = tokens[5] as DelimiterRunToken;
        expect(t5.charCode, kAsterisk);
        expect(t5.length, 2);
      });

      test('Bold with nested italic using same marker type (fails)', () {
        final tokens = tokenizer.tokenize('**Bold with *nested italic***');
        // Document the expected behavior for the non-working case
        expect(tokens.length, 5);
        // The tokenizer still identifies all markers, but the parser
        // will struggle with proper nesting when using same marker type
      });
    });

    group('Complex Scenarios', () {
      test('Multiple formats in one text', () {
        final tokens = tokenizer.tokenize('**Bold** and *italic* and `code` and ~~strike~~');
        expect(tokens.length, 15);

        // Check each formatting type appears
        expect(
          tokens.any((t) => t is DelimiterRunToken && t.charCode == kAsterisk && t.length == 2),
          true,
        );
        expect(
          tokens.any((t) => t is DelimiterRunToken && t.charCode == kAsterisk && t.length == 1),
          true,
        );
        expect(
          tokens.any((t) => t is FormatMarkerToken && t.markerType == FormatMarkerType.code),
          true,
        );
        expect(
          tokens.any((t) => t is DelimiterRunToken && t.charCode == kTilde && t.length == 2),
          true,
        );
      });

      test('Adjacent markers', () {
        final tokens = tokenizer.tokenize('**Bold**_Italic_');
        expect(tokens.length, 6);
        expect(tokens.first, isA<DelimiterRunToken>());
        expect(tokens[2], isA<DelimiterRunToken>());
        expect(tokens[3], isA<DelimiterRunToken>());
        expect(tokens[5], isA<DelimiterRunToken>());
      });

      test('Mixed markers with whitespace', () {
        final tokens = tokenizer.tokenize('** Bold** *Italic * ~~Strike ~~ `Code`');
        expect(tokens.length, 15);
      });

      test('Potential nested formatting (tokenizer handles without validation)', () {
        final tokens = tokenizer.tokenize('**Bold with _nested italic_**');
        expect(tokens.length, 6);
        expect(tokens.first, isA<DelimiterRunToken>());
        expect(tokens[2], isA<DelimiterRunToken>());
        expect(tokens[4], isA<DelimiterRunToken>());
        expect(tokens[5], isA<DelimiterRunToken>());
      });

      test('Unmatched opening markers', () {
        final tokens = tokenizer.tokenize('This **is unmatched');
        expect(tokens.length, 3);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kAsterisk);
        expect(t1.length, 2);
      });

      test('Unmatched closing markers', () {
        final tokens = tokenizer.tokenize('This is unmatched**');
        expect(tokens.length, 2);
        final t1 = tokens[1] as DelimiterRunToken;
        expect(t1.charCode, kAsterisk);
        expect(t1.length, 2);
      });
    });

    group('Edge Cases', () {
      test('Unicode characters', () {
        final tokens = tokenizer.tokenize(
          'Unicode: **\u4F60\u597D** and *\u8868\u60C5\u7B26\u53F7* ~~\u5220\u9664\u7EBF~~',
        );
        expect(tokens.length, 12);
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, '\u4F60\u597D');
      });

      test('Emoji', () {
        final tokens = tokenizer.tokenize('Emoji: **\u{1F600}** and *\u{1F30D}* ~~\u{1F6AB}~~');
        expect(tokens.length, 12);
        expect(tokens[2], isA<TextToken>());
        expect((tokens[2] as TextToken).value, '\u{1F600}');
      });

      test('Line breaks', () {
        final tokens = tokenizer.tokenize('Line\nbreak with **bold**\nformatting');
        expect(tokens.length, 5);
      });

      test('Tabs and special whitespace', () {
        final tokens = tokenizer.tokenize('Tab\t**bold**\tand space');
        expect(tokens.length, 5);
      });

      test('Single asterisk/underscore in text (not formatting)', () {
        final tokens = tokenizer.tokenize(
          'This * is not formatting and neither is this _ character',
        );
        expect(tokens.length, 5);
        expect(tokens.first, isA<TextToken>());
        expect(tokens[1], isA<DelimiterRunToken>());
        expect(tokens[3], isA<DelimiterRunToken>());
      });

      test('Very long input with no formatting', () {
        final longText = 'A' * 10000;
        final tokens = tokenizer.tokenize(longText);
        expect(tokens.length, 1);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value.length, 10000);
      });

      test('Very long input with formatting', () {
        final longPrefix = 'A' * 5000;
        final longSuffix = 'B' * 5000;
        final tokens = tokenizer.tokenize('$longPrefix**bold**$longSuffix');
        expect(tokens.length, 5);
        expect(tokens.first, isA<TextToken>());
        expect((tokens.first as TextToken).value.length, 5000);
        expect(tokens[4], isA<TextToken>());
        expect((tokens[4] as TextToken).value.length, 5000);
      });
    });

    group('Performance Concerns', () {
      test('Many formatting markers', () {
        final manyMarkers = List.generate(100, (i) => '**bold$i**').join(' ');
        final tokens = tokenizer.tokenize(manyMarkers);
        expect(
          tokens.length,
          399,
        ); // 200 (100 pairs) of markers + 100 text segments + 99 spaces
      });

      test('Alternating character formatting', () {
        // This is a pathological case: b*o*l*d* (every character has a marker)
        final text = List.generate(100, (i) => '${String.fromCharCode(i + 97)}*').join();
        final tokens = tokenizer.tokenize(text);
        expect(tokens.length > 100, true);
      });
    });
  });
}
