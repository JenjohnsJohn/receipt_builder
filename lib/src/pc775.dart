import 'high_table.dart';

/// The characters PC775 has from 0x80 to 0xFF, sixteen per row, in the order
/// of the code page: the character at position n is the byte 0x80 + n.
///
/// PC775 is the DOS code page for the Baltic languages: Lithuanian, Latvian
/// and Estonian. It has no euro sign.
final _table = HighTable(
  'ĆüéāäģåćłēŖŗīŹÄÅ' // 0x80
  'ÉæÆōöĢ¢ŚśÖÜø£Ø×¤' // 0x90
  'ĀĪóŻżź”¦©®¬½¼Ł«»' // 0xA0
  '░▒▓│┤ĄČĘĖ╣║╗╝ĮŠ┐' // 0xB0
  '└┴┬├─┼ŲŪ╚╔╩╦╠═╬Ž' // 0xC0
  'ąčęėįšųūž┘┌█▄▌▐▀' // 0xD0
  'ÓßŌŃõÕµńĶķĻļņĒŅ’' // 0xE0
  '\u00AD±“¾¶§÷„°∙·¹³²■\u00A0', // 0xF0
);

/// Encodes [text] as PC775, one byte per character.
///
/// A character the code page does not have becomes `?`. So does a control
/// character: a byte below 0x20 would be read by the printer as a command.
List<int> encodePc775(String text) => _table.encode(text);
