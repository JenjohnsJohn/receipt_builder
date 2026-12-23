import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/pc775.dart';
import 'package:test/test.dart';

void main() {
  group('encodePc775', () {
    test('ASCII is one byte per character', () {
      expect(encodePc775('Tea 2.50'), 'Tea 2.50'.codeUnits);
    });

    test('Lithuanian letters', () {
      expect(encodePc775('ąčęėįšųūž'), [
        0xD0, 0xD1, 0xD2, 0xD3, 0xD4, 0xD5, 0xD6, 0xD7, 0xD8, //
      ]);
      expect(encodePc775('ĄČĘĖĮŠŲŪŽ'), [
        0xB5, 0xB6, 0xB7, 0xB8, 0xBD, 0xBE, 0xC6, 0xC7, 0xCF, //
      ]);
      expect(encodePc775('Iš viso'), [
        0x49, 0xD5, 0x20, 0x76, 0x69, 0x73, 0x6F, //
      ]);
    });

    test('Latvian letters', () {
      expect(encodePc775('āčēģīķļņšūž'), [
        0x83, 0xD1, 0x89, 0x85, 0x8C, 0xE9, 0xEB, 0xEC, 0xD5, 0xD7, 0xD8, //
      ]);
      expect(encodePc775('ĀČĒĢĪĶĻŅŠŪŽ'), [
        0xA0, 0xB6, 0xED, 0x95, 0xA1, 0xE8, 0xEA, 0xEE, 0xBE, 0xC7, 0xCF, //
      ]);
      expect(encodePc775('Kopā'), [0x4B, 0x6F, 0x70, 0x83]);
    });

    test('Estonian letters', () {
      expect(encodePc775('õäöüÕÄÖÜ'), [
        0xE4, 0x84, 0x94, 0x81, 0xE5, 0x8E, 0x99, 0x9A, //
      ]);
      expect(encodePc775('šžŠŽ'), [0xD5, 0xD8, 0xBE, 0xCF]);
    });

    test('German letters are where PC858 has them', () {
      expect(encodePc775('ÄÖÜäöüß'), [
        0x8E, 0x99, 0x9A, 0x84, 0x94, 0x81, 0xE1, //
      ]);
    });

    test(
      'Polish letters are in the code page, at other bytes than in PC852',
      () {
        expect(encodePc775('Zażółć gęślą jaźń'), [
          0x5A, 0x61, 0xA4, 0xA2, 0x88, 0x87, 0x20, 0x67, 0xD2, 0x98, 0x6C, //
          0xD0, 0x20, 0x6A, 0x61, 0xA5, 0xE7,
        ]);
      },
    );

    test('quotation marks as the Baltic languages write them', () {
      expect(encodePc775('„“”’'), [0xF7, 0xF2, 0xA6, 0xEF]);
    });

    test('box-drawing characters are in the code page', () {
      expect(encodePc775('┌─┐│└┘═█'), [
        0xDA, 0xC4, 0xBF, 0xB3, 0xC0, 0xD9, 0xCD, 0xDB, //
      ]);
    });

    test('the first and the last character of the table', () {
      expect(encodePc775('Ć'), [0x80]);
      expect(encodePc775('\u00A0'), [0xFF]);
    });

    test('every byte from 0x80 to 0xFF belongs to exactly one character', () {
      final seen = <int>{};
      for (var code = 0x80; code < 0x3000; code++) {
        final byte = encodePc775(String.fromCharCode(code)).single;
        if (byte != 0x3F) expect(seen.add(byte), isTrue, reason: '$byte');
      }
      expect(seen, {for (var byte = 0x80; byte <= 0xFF; byte++) byte});
    });

    test('there is no euro sign', () {
      expect(encodePc775('5 €'), [0x35, 0x20, 0x3F]);
    });

    test('a character outside the code page becomes a question mark', () {
      expect(encodePc775('日本'), [0x3F, 0x3F]);
      expect(encodePc775('a😀b'), [0x61, 0x3F, 0x62]);
      expect(encodePc775('ñ…–'), [0x3F, 0x3F, 0x3F]);
    });

    test('control characters never reach the printer', () {
      expect(encodePc775('\x1B@\n\x7F\u0085'), [0x3F, 0x40, 0x3F, 0x3F, 0x3F]);
    });
  });

  group('toEscPos with PC775', () {
    test('encodes the text and sends the table number', () {
      final receipt = Receipt(width: 8)..text('Ačiū');
      expect(receipt.toEscPos(codePage: 33, charset: ReceiptCharset.pc775), [
        0x1B, 0x40, 0x1B, 0x74, 33, 0x41, 0xD1, 0x69, 0xD7, 0x0A, //
      ]);
    });

    test('a row keeps its columns', () {
      final receipt = Receipt(width: 20)..row('Šaltibarščiai', '4,50');
      expect(receipt.toText(), 'Šaltibarščiai   4,50\n');
      final bytes = receipt.toEscPos(charset: ReceiptCharset.pc775);
      expect(bytes, hasLength(2 + 20 + 1));
      expect(bytes, isNot(contains(0x3F)));
    });
  });

  group('ReceiptCharset', () {
    test('one letter, a byte per code page', () {
      final receipt = Receipt(width: 8)..text('šω');
      List<int> line(ReceiptCharset charset) =>
          receipt.toEscPos(charset: charset).sublist(2, 4);
      expect(line(ReceiptCharset.windows1252), [0x9A, 0x3F]);
      expect(line(ReceiptCharset.pc858), [0x3F, 0x3F]);
      expect(line(ReceiptCharset.pc852), [0xE7, 0x3F]);
      expect(line(ReceiptCharset.pc866), [0x3F, 0x3F]);
      expect(line(ReceiptCharset.pc737), [0x3F, 0xE0]);
      expect(line(ReceiptCharset.pc775), [0xD5, 0x3F]);
      expect(line(ReceiptCharset.pc857), [0x3F, 0x3F]);
    });
  });
}
