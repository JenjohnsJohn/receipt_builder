import 'high_table.dart';

/// The characters PC852 has from 0x80 to 0xFF, sixteen per row, in the order
/// of the code page: the character at position n is the byte 0x80 + n.
///
/// PC852 is the DOS code page for the Latin-script languages of Central
/// Europe. It has no euro sign.
final _table = HighTable(
  'ÇüéâäůćçłëŐőîŹÄĆ' // 0x80
  'ÉĹĺôöĽľŚśÖÜŤťŁ×č' // 0x90
  'áíóúĄąŽžĘę¬źČş«»' // 0xA0
  '░▒▓│┤ÁÂĚŞ╣║╗╝Żż┐' // 0xB0
  '└┴┬├─┼Ăă╚╔╩╦╠═╬¤' // 0xC0
  'đĐĎËďŇÍÎě┘┌█▄ŢŮ▀' // 0xD0
  'ÓßÔŃńňŠšŔÚŕŰýÝţ´' // 0xE0
  '\u00AD˝˛ˇ˘§÷¸°¨˙űŘř■\u00A0', // 0xF0
);

/// Encodes [text] as PC852, one byte per character.
///
/// A character the code page does not have becomes `?`. So does a control
/// character: a byte below 0x20 would be read by the printer as a command.
List<int> encodePc852(String text) => _table.encode(text);
