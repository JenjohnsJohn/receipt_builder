import 'high_table.dart';

/// The characters PC858 has from 0x80 to 0xFF, sixteen per row, in the order
/// of the code page: the character at position n is the byte 0x80 + n.
///
/// PC858 is PC850 with the euro sign at 0xD5, where PC850 has a dotless i.
final _table = HighTable(
  'ÇüéâäàåçêëèïîìÄÅ' // 0x80
  'ÉæÆôöòûùÿÖÜø£Ø×ƒ' // 0x90
  'áíóúñÑªº¿®¬½¼¡«»' // 0xA0
  '░▒▓│┤ÁÂÀ©╣║╗╝¢¥┐' // 0xB0
  '└┴┬├─┼ãÃ╚╔╩╦╠═╬¤' // 0xC0
  'ðÐÊËÈ€ÍÎÏ┘┌█▄¦Ì▀' // 0xD0
  'ÓßÔÒõÕµþÞÚÛÙýÝ¯´' // 0xE0
  '\u00AD±‗¾¶§÷¸°¨·¹³²■\u00A0', // 0xF0
);

/// Encodes [text] as PC858, one byte per character.
///
/// A character the code page does not have becomes `?`. So does a control
/// character: a byte below 0x20 would be read by the printer as a command.
List<int> encodePc858(String text) => _table.encode(text);
