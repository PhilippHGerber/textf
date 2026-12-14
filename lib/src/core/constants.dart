/// Asterisk character * (ASCII code 42)
///
/// Used for bold formatting (**) and italic formatting (*).
const int kAsterisk = 0x2A;

/// Underscore character _ (ASCII code 95)
///
/// Alternative marker for bold formatting (__) and italic formatting (_).
const int kUnderscore = 0x5F;

/// Tilde character ~ (ASCII code 126)
///
/// Used for strikethrough formatting (~~).
const int kTilde = 0x7E;

/// Backtick character ` (ASCII code 96)
///
/// Used for inline code formatting.
const int kBacktick = 0x60;

/// Equals character = (ASCII code 61)
/// Used for highlight formatting (==).
const int kEquals = 0x3D;

/// Caret character ^ (ASCII code 94)
/// Used for superscript formatting (^).
const int kCaret = 0x5E;

/// Plus character + (ASCII code 43)
/// Used for underline formatting (++).
const int kPlus = 0x2B;

/// Escape character \ (ASCII code 92)
///
/// Used to escape formatting characters, preventing them from being interpreted
/// as formatting markers.
const int kEscape = 0x5C;

/// Opening square bracket [ (ASCII code 91)
///
/// Used at the start of a link to denote the link text.
const int kOpenBracket = 0x5B;

/// Closing square bracket ] (ASCII code 93)
///
/// Used at the end of link text.
const int kCloseBracket = 0x5D;

/// Opening parenthesis ( (ASCII code 40)
///
/// Used at the start of a link URL.
const int kOpenParen = 0x28;

/// Closing parenthesis ) (ASCII code 41)
///
/// Used at the end of a link URL.
const int kCloseParen = 0x29;

/// Opening curly brace { (ASCII code 123)
///
/// Used for widget placeholders (e.g., {0}).
const int kOpenBrace = 0x7B;

/// Closing curly brace } (ASCII code 125)
///
/// Used for widget placeholders (e.g., {0}).
const int kCloseBrace = 0x7D;

/// Less-than sign < (ASCII code 60)
///
/// Opens a pointy-bracketed CommonMark link destination (`<...>`).
const int kLessThan = 0x3C;

/// Greater-than sign > (ASCII code 62)
///
/// Closes a pointy-bracketed CommonMark link destination (`<...>`).
const int kGreaterThan = 0x3E;

/// Straight double quote " (ASCII code 34)
///
/// Delimits a double-quoted CommonMark link title.
const int kDoubleQuote = 0x22;

/// Straight single quote ' (ASCII code 39)
///
/// Delimits a single-quoted CommonMark link title.
const int kSingleQuote = 0x27;

/// ASCII DEL control character (0x7F).
const int kAsciiDel = 0x7F;

/// Line Feed / Newline character \n (ASCII code 10)
const int kNewline = 0x0A;

/// Number of tokens in a complete link structure: `[`, text, `](`, url, `)`.
const int kLinkTokenCount = 5;

/// Carriage Return character \r (ASCII code 13)
const int kCarriageReturn = 0x0D;

/// Hash character # (ASCII code 35)
///
/// Used for ATX-style headings (`#` H1 .. `######` H6) at the start of a line.
const int kHash = 0x23;

/// Space character ' ' (ASCII code 32)
///
/// The separator between an ATX heading's `#` run and its content.
const int kSpace = 0x20;

/// Tab character '\t' (ASCII code 9)
///
/// An alternative separator between an ATX heading's `#` run and its content.
const int kTab = 0x09;

/// Maximum ATX heading level (`######`). A run of 7+ `#` is not a heading.
const int kMaxHeadingLevel = 6;

/// Maximum number of leading spaces before a `#` run that still counts as an
/// ATX heading (CommonMark's up-to-three-space indentation rule). 4+ leading
/// spaces disqualify the line as a heading.
const int kMaxHeadingIndent = 3;

/// Hyphen-minus character `-` (ASCII code 45)
///
/// One of the three CommonMark thematic-break markers (`---`, `***`, `___`).
const int kDash = 0x2D;

/// Minimum number of repeated marker characters that form a thematic break
/// (`---`, `***`, `___`). A run of fewer than three is not a thematic break.
const int kMinThematicBreakRun = 3;

/// Maximum number of leading spaces before a thematic-break marker run that
/// still counts as a break (CommonMark's up-to-three-space indentation rule,
/// `spec.txt:1128`). 4+ leading spaces disqualify the line.
const int kMaxThematicBreakIndent = 3;

/// Bounds of the four ASCII punctuation ranges defined by CommonMark
/// (flanking and §2.4 backslash escapes): `!`..`/`, `:`..`@`, `[`..`` ` ``,
/// `{`..`~`.
const int kAsciiPunctuationStart1 = 0x21;

/// End of the first ASCII punctuation range (`/`).
const int kAsciiPunctuationEnd1 = 0x2F;

/// Start of the second ASCII punctuation range (`:`).
const int kAsciiPunctuationStart2 = 0x3A;

/// End of the second ASCII punctuation range (`@`).
const int kAsciiPunctuationEnd2 = 0x40;

/// Start of the third ASCII punctuation range (`[`).
const int kAsciiPunctuationStart3 = 0x5B;

/// End of the third ASCII punctuation range (`` ` ``).
const int kAsciiPunctuationEnd3 = 0x60;

/// Start of the fourth ASCII punctuation range (`{`).
const int kAsciiPunctuationStart4 = 0x7B;

/// End of the fourth ASCII punctuation range (`~`).
const int kAsciiPunctuationEnd4 = 0x7E;

/// Whether [codePoint] is an ASCII punctuation character as defined by
/// CommonMark §2.4 (`!`..`/`, `:`..`@`, `[`..`` ` ``, `{`..`~`).
bool isAsciiPunctuation(int codePoint) =>
    (codePoint >= kAsciiPunctuationStart1 && codePoint <= kAsciiPunctuationEnd1) ||
    (codePoint >= kAsciiPunctuationStart2 && codePoint <= kAsciiPunctuationEnd2) ||
    (codePoint >= kAsciiPunctuationStart3 && codePoint <= kAsciiPunctuationEnd3) ||
    (codePoint >= kAsciiPunctuationStart4 && codePoint <= kAsciiPunctuationEnd4);

/// First code point outside ASCII. Neighbours below it take the fast
/// punctuation path during flanking.
const int kFirstNonAsciiCodePoint = 0x80;

/// First UTF-16 high (leading) surrogate code unit.
const int kHighSurrogateStart = 0xD800;

/// First UTF-16 low (trailing) surrogate code unit.
const int kLowSurrogateStart = 0xDC00;

/// Last UTF-16 low (trailing) surrogate code unit.
const int kLowSurrogateEnd = 0xDFFF;

/// First code point outside the Basic Multilingual Plane.
const int kSupplementaryPlaneStart = 0x10000;

/// Number of payload bits each surrogate carries.
const int kSurrogateBits = 10;

/// Number of UTF-16 code units in a surrogate pair.
const int kSurrogatePairLength = 2;
