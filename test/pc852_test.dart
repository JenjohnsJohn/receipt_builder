import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/pc852.dart';
import 'package:test/test.dart';

void main() {
  group('encodePc852', () {
    test('ASCII is one byte per character', () {
      expect(encodePc852('Tea 2.50'), 'Tea 2.50'.codeUnits);
    });

    test('Polish letters', () {
      expect(encodePc852('Zażółć gęślą jaźń'), [
        0x5A, 0x61, 0xBE, 0xA2, 0x88, 0x86, 0x20, 0x67, 0xA9, 0x98, 0x6C, //
        0xA5, 0x20, 0x6A, 0x61, 0xAB, 0xE4,
      ]);
    });

    test('Czech letters', () {
      expect(encodePc852('Příliš žluťoučký kůň'), [
        0x50, 0xFD, 0xA1, 0x6C, 0x69, 0xE7, 0x20, 0xA7, 0x6C, 0x75, 0x9C, //
        0x6F, 0x75, 0x9F, 0x6B, 0xEC, 0x20, 0x6B, 0x85, 0xE5,
      ]);
    });

    test('Hungarian and Croatian letters', () {
      expect(encodePc852('Árvíztűrő'), [
        0xB5, 0x72, 0x76, 0xA1, 0x7A, 0x74, 0xFB, 0x72, 0x8B, //
      ]);
      expect(encodePc852('ČĆĐŠŽ'), [0xAC, 0x8F, 0xD1, 0xE6, 0xA6]);
    });

    test('German letters are where PC858 has them', () {
      expect(encodePc852('ÄÖÜäöüß'), [
        0x8E, 0x99, 0x9A, 0x84, 0x94, 0x81, 0xE1, //
      ]);
    });

    test('box-drawing characters are in the code page', () {
      expect(encodePc852('┌─┐│└┘═█'), [
        0xDA, 0xC4, 0xBF, 0xB3, 0xC0, 0xD9, 0xCD, 0xDB, //
      ]);
    });

    test('the first and the last character of the table', () {
      expect(encodePc852('Ç'), [0x80]);
      expect(encodePc852('\u00A0'), [0xFF]);
    });

    test('every byte from 0x80 to 0xFF belongs to exactly one character', () {
      final seen = <int>{};
      for (var code = 0x80; code < 0x3000; code++) {
        final byte = encodePc852(String.fromCharCode(code)).single;
        if (byte != 0x3F) expect(seen.add(byte), isTrue, reason: '$byte');
      }
      expect(seen, {for (var byte = 0x80; byte <= 0xFF; byte++) byte});
    });

    test('there is no euro sign', () {
      expect(encodePc852('5 €'), [0x35, 0x20, 0x3F]);
    });

    test('Romanian letters with a comma below are not in the code page', () {
      expect(encodePc852('şţ'), [0xAD, 0xEE]);
      expect(encodePc852('șț'), [0x3F, 0x3F]);
    });

    test('a character outside the code page becomes a question mark', () {
      expect(encodePc852('日本'), [0x3F, 0x3F]);
      expect(encodePc852('a😀b'), [0x61, 0x3F, 0x62]);
      expect(encodePc852('ñ…–'), [0x3F, 0x3F, 0x3F]);
    });

    test('control characters never reach the printer', () {
      expect(encodePc852('\x1B@\n\x7F\u0085'), [0x3F, 0x40, 0x3F, 0x3F, 0x3F]);
    });
  });

  group('toEscPos with PC852', () {
    test('encodes the text and sends the table number', () {
      final receipt = Receipt(width: 8)..text('Żurek');
      expect(receipt.toEscPos(codePage: 18, charset: ReceiptCharset.pc852), [
        0x1B, 0x40, 0x1B, 0x74, 18, 0xBD, 0x75, 0x72, 0x65, 0x6B, 0x0A, //
      ]);
    });

    test('a row keeps its columns', () {
      final receipt = Receipt(width: 16)..row('Pączek', '4,50 zł');
      expect(receipt.toText(), 'Pączek   4,50 zł\n');
      final bytes = receipt.toEscPos(charset: ReceiptCharset.pc852);
      expect(bytes, hasLength(2 + 16 + 1));
      expect(bytes, isNot(contains(0x3F)));
    });
  });
}
