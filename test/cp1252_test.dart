import 'package:receipt_builder/src/cp1252.dart';
import 'package:test/test.dart';

void main() {
  test('ASCII is one byte per character', () {
    expect(encodeCp1252('Tea 2.50'), 'Tea 2.50'.codeUnits);
  });

  test('Latin-1 letters keep their code point', () {
    expect(encodeCp1252('Grüße, café'), [
      0x47, 0x72, 0xFC, 0xDF, 0x65, 0x2C, 0x20, 0x63, 0x61, 0x66, 0xE9, //
    ]);
  });

  test('the euro sign and typographic punctuation use the 0x80 block', () {
    expect(encodeCp1252('€'), [0x80]);
    expect(encodeCp1252('…’–'), [0x85, 0x92, 0x96]);
  });

  test('a character outside the code page becomes a question mark', () {
    expect(encodeCp1252('日本'), [0x3F, 0x3F]);
    expect(encodeCp1252('a😀b'), [0x61, 0x3F, 0x62]);
  });

  test('control characters never reach the printer', () {
    expect(encodeCp1252('\x1B@\n\x7F\u0085'), [0x3F, 0x40, 0x3F, 0x3F, 0x3F]);
  });
}
