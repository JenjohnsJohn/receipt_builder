import 'compose.dart';
import 'cp1252.dart';
import 'pc737.dart';
import 'pc775.dart';
import 'pc852.dart';
import 'pc857.dart';
import 'pc858.dart';
import 'pc866.dart';

/// The code page the text of a receipt is encoded in for the printer.
///
/// A thermal printer prints one byte as one character and has a table per
/// code page that says which. Pick the one your printer has, and pass its
/// number on that printer as `codePage` to `Receipt.toEscPos`; on an
/// Epson-compatible printer that number is [epsonTable].
enum ReceiptCharset {
  /// Windows-1252: Western European letters, the euro sign and typographic
  /// punctuation such as `…` and `–`. Table 16 on Epson-compatible printers.
  windows1252(16),

  /// PC858: Western European letters, the euro sign and the box-drawing
  /// characters of the DOS code pages (`─ │ ┌ ═ █`). Table 19 on
  /// Epson-compatible printers.
  ///
  /// Many low-cost printers have this table and no Windows-1252.
  pc858(19),

  /// PC852: the Latin letters of Central Europe (Polish, Czech, Slovak,
  /// Hungarian, Croatian, Slovenian, Romanian with `ş` and `ţ`) and
  /// box-drawing characters. Table 18 on Epson-compatible printers.
  ///
  /// It has `ä ö ü ß` as well, but no euro sign: `€` is printed as `?`, so
  /// write the currency as `EUR`.
  pc852(18),

  /// PC866: Cyrillic for Russian and Bulgarian, with `Ё Є Ї Ў`, `№` and
  /// box-drawing characters. Table 17 on Epson-compatible printers.
  ///
  /// The Ukrainian and Belarusian `і` and the Ukrainian `ґ` are not in the
  /// code page and are printed as `?`. It has no euro sign and no accented
  /// Latin letters.
  pc866(17),

  /// PC737: Greek, capital and small letters, with the accented vowels
  /// (`ά έ ή ί ό ύ ώ`), `ϊ ϋ Ϊ Ϋ`, the final sigma `ς` and box-drawing
  /// characters. Table 14 on Epson-compatible printers.
  ///
  /// `ΐ` and `ΰ`, the two letters with both marks, are not in the code page
  /// and are printed as `?`. It has no euro sign and no accented Latin
  /// letters.
  pc737(14),

  /// PC775: the letters of Lithuanian, Latvian and Estonian
  /// (`ą č ę ė į š ų ū ž`, `ā ē ģ ī ķ ļ ņ`, `õ ä ö ü`) and box-drawing
  /// characters. Table 33 on Epson-compatible printers, which list it as
  /// WPC775.
  ///
  /// It has the Polish letters and `ß` as well, but no euro sign: `€` is
  /// printed as `?`, so write the currency as `EUR`.
  pc775(33),

  /// PC857: Turkish (`ç ğ ı İ ö ş ü` and their capitals) with the Western
  /// European letters of PC850 and box-drawing characters. Table 13 on
  /// Epson-compatible printers.
  ///
  /// It has `ä ö ü ß` as well. `€` is printed as `?`: the first version of
  /// the code page has no euro sign and printers differ on the later one, so
  /// write the currency as `EUR` or `TL`. `₺` is not in the code page either.
  pc857(13);

  const ReceiptCharset(this.epsonTable);

  /// The number of this code page's table on Epson-compatible printers,
  /// the one the doc comment of each value names: pass it as `codePage` to
  /// `Receipt.toEscPos`, so that the bytes and the table cannot drift
  /// apart.
  ///
  /// ```dart
  /// const charset = ReceiptCharset.pc852;
  /// receipt.toEscPos(charset: charset, codePage: charset.epsonTable);
  /// ```
  ///
  /// It is the number of Epson's command reference for `ESC t`, which
  /// most printers that speak ESC/POS follow. A printer of another family
  /// can have the code page under another number or not at all: its manual
  /// or its self-test page says which. Nothing is sent from this number
  /// unless you pass it.
  final int epsonTable;

  /// The bytes of [text] in this code page, one per character.
  ///
  /// A character the code page does not have becomes `?`, and so does a
  /// control character, so text cannot carry printer commands.
  ///
  /// A letter followed by a combining mark is one character where the two
  /// are a letter of one of the code pages: `e` and U+0301 are encoded as
  /// `é`, in one byte. A mark that makes no such letter is a character of
  /// its own and becomes `?`.
  List<int> encode(String text) {
    final composed = compose(text);
    return switch (this) {
      windows1252 => encodeCp1252(composed),
      pc858 => encodePc858(composed),
      pc852 => encodePc852(composed),
      pc866 => encodePc866(composed),
      pc737 => encodePc737(composed),
      pc775 => encodePc775(composed),
      pc857 => encodePc857(composed),
    };
  }

  /// The characters of [text] that this code page does not have and that
  /// [encode] therefore turns into `?`, each once, in the order they first
  /// appear. Empty when all of [text] prints as written.
  ///
  /// Use it to check a product name when it is typed in, or to pick between
  /// the code pages a printer has:
  ///
  /// ```dart
  /// ReceiptCharset.pc852.missing('Żurek 18,00 €'); // {€}
  /// ```
  ///
  /// A character is what [encode] takes as one. A letter and the combining
  /// mark after it count as the one letter they are where a code page of
  /// this package has it, and that letter is the one listed when this code
  /// page lacks it: `o` and U+030B are `ő`, missing in Windows-1252. Any
  /// other combining mark is a character of its own and is listed alone.
  /// Control characters are listed as well, since they are encoded as `?`
  /// too.
  Set<String> missing(String text) {
    const questionMark = 0x3F;
    final checked = <int>{questionMark};
    final missing = <String>{};
    for (final rune in compose(text).runes) {
      if (!checked.add(rune)) continue;
      final character = String.fromCharCode(rune);
      if (encode(character).single == questionMark) missing.add(character);
    }
    return missing;
  }
}
