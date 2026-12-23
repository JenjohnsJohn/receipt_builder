import 'high_table.dart';

/// The characters PC737 has from 0x80 to 0xFF, sixteen per row, in the order
/// of the code page: the character at position n is the byte 0x80 + n.
///
/// PC737 is the DOS code page for Greek. The capital letters come first, the
/// small ones follow and end at 0xE0, after the box-drawing rows; the letters
/// with an accent are the rest of that row. The lower half is ASCII, so Latin
/// letters and digits print as well.
final _table = HighTable(
  'ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠ' // 0x80
  'ΡΣΤΥΦΧΨΩαβγδεζηθ' // 0x90
  'ικλμνξοπρσςτυφχψ' // 0xA0
  '░▒▓│┤╡╢╖╕╣║╗╝╜╛┐' // 0xB0
  '└┴┬├─┼╞╟╚╔╩╦╠═╬╧' // 0xC0
  '╨╤╥╙╘╒╓╫╪┘┌█▄▌▐▀' // 0xD0
  'ωάέήϊίόύϋώΆΈΉΊΌΎ' // 0xE0
  'Ώ±≥≤ΪΫ÷≈°∙·√ⁿ²■\u00A0', // 0xF0
);

/// Encodes [text] as PC737, one byte per character.
///
/// A character the code page does not have becomes `?`. So does a control
/// character: a byte below 0x20 would be read by the printer as a command.
List<int> encodePc737(String text) => _table.encode(text);
