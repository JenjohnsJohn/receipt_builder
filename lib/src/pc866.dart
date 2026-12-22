import 'high_table.dart';

/// The characters PC866 has from 0x80 to 0xFF, sixteen per row, in the order
/// of the code page: the character at position n is the byte 0x80 + n.
///
/// PC866 is the DOS code page for Cyrillic. The Cyrillic letters are the
/// first three rows, the row at 0xE0 and the start of the last one; the
/// lower half is ASCII, so Latin letters and digits print as well.
final _table = HighTable(
  'АБВГДЕЖЗИЙКЛМНОП' // 0x80
  'РСТУФХЦЧШЩЪЫЬЭЮЯ' // 0x90
  'абвгдежзийклмноп' // 0xA0
  '░▒▓│┤╡╢╖╕╣║╗╝╜╛┐' // 0xB0
  '└┴┬├─┼╞╟╚╔╩╦╠═╬╧' // 0xC0
  '╨╤╥╙╘╒╓╫╪┘┌█▄▌▐▀' // 0xD0
  'рстуфхцчшщъыьэюя' // 0xE0
  'ЁёЄєЇїЎў°∙·√№¤■\u00A0', // 0xF0
);

/// Encodes [text] as PC866, one byte per character.
///
/// A character the code page does not have becomes `?`. So does a control
/// character: a byte below 0x20 would be read by the printer as a command.
List<int> encodePc866(String text) => _table.encode(text);
