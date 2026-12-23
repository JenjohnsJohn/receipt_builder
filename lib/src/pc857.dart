import 'high_table.dart';

/// The characters PC857 has from 0x80 to 0xFF, sixteen per row, in the order
/// of the code page: the character at position n is the byte 0x80 + n.
///
/// PC857 is the DOS code page for Turkish: PC850 with `ğ Ğ ı İ ş Ş` in the
/// places of letters Turkish does not use. Three positions (0xD5, 0xE7 and
/// 0xF2) have no character and are written as U+FFFD here. A later version of
/// the code page puts the euro sign at 0xD5; printers differ there, so the
/// euro sign is not sent.
final _table = HighTable(
  'ÇüéâäàåçêëèïîıÄÅ' // 0x80
  'ÉæÆôöòûùİÖÜø£ØŞş' // 0x90
  'áíóúñÑĞğ¿®¬½¼¡«»' // 0xA0
  '░▒▓│┤ÁÂÀ©╣║╗╝¢¥┐' // 0xB0
  '└┴┬├─┼ãÃ╚╔╩╦╠═╬¤' // 0xC0
  'ºªÊËÈ\uFFFDÍÎÏ┘┌█▄¦Ì▀' // 0xD0
  'ÓßÔÒõÕµ\uFFFD×ÚÛÙìÿ¯´' // 0xE0
  '\u00AD±\uFFFD¾¶§÷¸°¨·¹³²■\u00A0', // 0xF0
);

/// Encodes [text] as PC857, one byte per character.
///
/// A character the code page does not have becomes `?`. So does a control
/// character: a byte below 0x20 would be read by the printer as a command.
List<int> encodePc857(String text) => _table.encode(text);
