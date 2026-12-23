import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/pc737.dart';
import 'package:test/test.dart';

void main() {
  group('encodePc737', () {
    test('ASCII is one byte per character', () {
      expect(encodePc737('Tea 2.50'), 'Tea 2.50'.codeUnits);
    });

    test('Greek letters next to ASCII', () {
      expect(encodePc737('Καφές 2,50'), [
        0x89, 0x98, 0xAD, 0xE2, 0xAA, 0x20, 0x32, 0x2C, 0x35, 0x30, //
      ]);
      expect(encodePc737('Σύνολο'), [0x91, 0xE7, 0xA4, 0xA6, 0xA2, 0xA6]);
    });

    test('the ends of the alphabet', () {
      // Α to Ω and α to ψ are in one run; ω follows the box-drawing rows.
      expect(encodePc737('ΑΩαψω'), [0x80, 0x97, 0x98, 0xAF, 0xE0]);
    });

    test('the final sigma has a byte of its own', () {
      expect(encodePc737('σςΣ'), [0xA9, 0xAA, 0x91]);
    });

    test('vowels with an accent, small and capital', () {
      expect(encodePc737('άέήίόύώ'), [
        0xE1, 0xE2, 0xE3, 0xE5, 0xE6, 0xE7, 0xE9, //
      ]);
      expect(encodePc737('ΆΈΉΊΌΎΏ'), [
        0xEA, 0xEB, 0xEC, 0xED, 0xEE, 0xEF, 0xF0, //
      ]);
    });

    test('iota and upsilon with two dots', () {
      expect(encodePc737('ϊϋΪΫ'), [0xE4, 0xE8, 0xF4, 0xF5]);
    });

    test(
      'the letters with two dots and an accent are not in the code page',
      () {
        expect(encodePc737('ΐΰ'), [0x3F, 0x3F]);
      },
    );

    test('box-drawing characters are in the code page', () {
      expect(encodePc737('┌─┐│└┘═█'), [
        0xDA, 0xC4, 0xBF, 0xB3, 0xC0, 0xD9, 0xCD, 0xDB, //
      ]);
    });

    test('the first and the last character of the table', () {
      expect(encodePc737('Α'), [0x80]);
      expect(encodePc737('\u00A0'), [0xFF]);
    });

    test('every byte from 0x80 to 0xFF belongs to exactly one character', () {
      final seen = <int>{};
      for (var code = 0x80; code < 0x3000; code++) {
        final byte = encodePc737(String.fromCharCode(code)).single;
        if (byte != 0x3F) expect(seen.add(byte), isTrue, reason: '$byte');
      }
      expect(seen, {for (var byte = 0x80; byte <= 0xFF; byte++) byte});
    });

    test('a Latin letter that looks like a Greek one keeps its byte', () {
      expect(encodePc737('A'), [0x41]);
      expect(encodePc737('Α'), [0x80]);
    });

    test('a character outside the code page becomes a question mark', () {
      expect(encodePc737('日本'), [0x3F, 0x3F]);
      expect(encodePc737('a😀b'), [0x61, 0x3F, 0x62]);
      expect(encodePc737('€üé'), [0x3F, 0x3F, 0x3F]);
    });

    test('control characters never reach the printer', () {
      expect(encodePc737('\x1B@\n\x7F\u0085'), [0x3F, 0x40, 0x3F, 0x3F, 0x3F]);
    });
  });

  group('toEscPos with PC737', () {
    test('encodes the text and sends the table number', () {
      final receipt = Receipt(width: 8)..text('Σύνολο');
      expect(receipt.toEscPos(codePage: 14, charset: ReceiptCharset.pc737), [
        0x1B, 0x40, 0x1B, 0x74, 14, //
        0x91, 0xE7, 0xA4, 0xA6, 0xA2, 0xA6, 0x0A,
      ]);
    });

    test('a row keeps its columns', () {
      final receipt = Receipt(width: 16)..row('Καφές', '2,50');
      expect(receipt.toText(), 'Καφές       2,50\n');
      final bytes = receipt.toEscPos(charset: ReceiptCharset.pc737);
      expect(bytes, hasLength(2 + 16 + 1));
      expect(bytes.sublist(2, 7), [0x89, 0x98, 0xAD, 0xE2, 0xAA]);
    });
  });
}
