/// The characters PC858 has from 0x80 to 0xFF, sixteen per row, in the order
/// of the code page: the character at position n is the byte 0x80 + n.
///
/// PC858 is PC850 with the euro sign at 0xD5, where PC850 has a dotless i.
const _high =
    'ÇüéâäàåçêëèïîìÄÅ' // 0x80
    'ÉæÆôöòûùÿÖÜø£Ø×ƒ' // 0x90
    'áíóúñÑªº¿®¬½¼¡«»' // 0xA0
    '░▒▓│┤ÁÂÀ©╣║╗╝¢¥┐' // 0xB0
    '└┴┬├─┼ãÃ╚╔╩╦╠═╬¤' // 0xC0
    'ðÐÊËÈ€ÍÎÏ┘┌█▄¦Ì▀' // 0xD0
    'ÓßÔÒõÕµþÞÚÛÙýÝ¯´' // 0xE0
    '\u00AD±‗¾¶§÷¸°¨·¹³²■\u00A0'; // 0xF0

final Map<int, int> _bytes = {
  for (final (index, unit) in _high.codeUnits.indexed) unit: 0x80 + index,
};

const _questionMark = 0x3F;

/// Encodes [text] as PC858, one byte per character.
///
/// A character the code page does not have becomes `?`. So does a control
/// character: a byte below 0x20 would be read by the printer as a command.
List<int> encodePc858(String text) {
  final bytes = <int>[];
  for (final rune in text.runes) {
    final printableAscii = rune >= 0x20 && rune < 0x7F;
    bytes.add(printableAscii ? rune : _bytes[rune] ?? _questionMark);
  }
  return bytes;
}
