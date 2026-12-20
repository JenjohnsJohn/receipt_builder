import 'cp1252.dart';
import 'pc858.dart';

/// The code page the text of a receipt is encoded in for the printer.
///
/// A thermal printer prints one byte as one character and has a table per
/// code page that says which. Pick the one your printer has, and pass its
/// number on that printer as `codePage` to `Receipt.toEscPos`.
enum ReceiptCharset {
  /// Windows-1252: Western European letters, the euro sign and typographic
  /// punctuation such as `…` and `–`. Table 16 on Epson-compatible printers.
  windows1252,

  /// PC858: Western European letters, the euro sign and the box-drawing
  /// characters of the DOS code pages (`─ │ ┌ ═ █`). Table 19 on
  /// Epson-compatible printers.
  ///
  /// Many low-cost printers have this table and no Windows-1252.
  pc858;

  /// The bytes of [text] in this code page, one per character.
  ///
  /// A character the code page does not have becomes `?`, and so does a
  /// control character, so text cannot carry printer commands.
  List<int> encode(String text) => switch (this) {
    windows1252 => encodeCp1252(text),
    pc858 => encodePc858(text),
  };
}
