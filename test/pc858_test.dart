import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/pc858.dart';
import 'package:test/test.dart';

void main() {
  group('encodePc858', () {
    test('ASCII is one byte per character', () {
      expect(encodePc858('Tea 2.50'), 'Tea 2.50'.codeUnits);
    });

    test('accented letters use the bytes of the DOS code page', () {
      expect(encodePc858('Grüße, café'), [
        0x47, 0x72, 0x81, 0xE1, 0x65, 0x2C, 0x20, 0x63, 0x61, 0x66, 0x82, //
      ]);
      expect(encodePc858('ÄÖÜäöü'), [0x8E, 0x99, 0x9A, 0x84, 0x94, 0x81]);
    });

    test('the euro sign is 0xD5, where PC850 has a dotless i', () {
      expect(encodePc858('€'), [0xD5]);
      expect(encodePc858('ı'), [0x3F]);
    });

    test('box-drawing characters are in the code page', () {
      expect(encodePc858('┌─┐│└┘═█'), [
        0xDA, 0xC4, 0xBF, 0xB3, 0xC0, 0xD9, 0xCD, 0xDB, //
      ]);
    });

    test('the first and the last character of the table', () {
      expect(encodePc858('Ç'), [0x80]);
      expect(encodePc858('\u00A0'), [0xFF]);
    });

    test('every byte from 0x80 to 0xFF belongs to exactly one character', () {
      final seen = <int>{};
      for (var code = 0x80; code < 0x3000; code++) {
        final byte = encodePc858(String.fromCharCode(code)).single;
        if (byte != 0x3F) expect(seen.add(byte), isTrue, reason: '$byte');
      }
      expect(seen, {for (var byte = 0x80; byte <= 0xFF; byte++) byte});
    });

    test('a character outside the code page becomes a question mark', () {
      expect(encodePc858('日本'), [0x3F, 0x3F]);
      expect(encodePc858('a😀b'), [0x61, 0x3F, 0x62]);
      expect(encodePc858('…’–'), [0x3F, 0x3F, 0x3F]);
    });

    test('control characters never reach the printer', () {
      expect(encodePc858('\x1B@\n\x7F\u0085'), [0x3F, 0x40, 0x3F, 0x3F, 0x3F]);
    });
  });

  group('ReceiptCharset', () {
    test('each value encodes with its own table', () {
      expect(ReceiptCharset.windows1252.encode('5 €'), [0x35, 0x20, 0x80]);
      expect(ReceiptCharset.pc858.encode('5 €'), [0x35, 0x20, 0xD5]);
    });
  });

  group('toEscPos with a charset', () {
    test('encodes the text in the charset and sends the table number', () {
      final receipt = Receipt(width: 8)..text('5 €');
      expect(receipt.toEscPos(codePage: 19, charset: ReceiptCharset.pc858), [
        0x1B, 0x40, 0x1B, 0x74, 19, 0x35, 0x20, 0xD5, 0x0A, //
      ]);
    });

    test('is Windows-1252 unless another charset is passed', () {
      final receipt = Receipt(width: 8)..text('ü');
      expect(receipt.toEscPos().sublist(2), [0xFC, 0x0A]);
      expect(receipt.toEscPos(charset: ReceiptCharset.pc858).sublist(2), [
        0x81,
        0x0A,
      ]);
    });

    test('does not select a table by itself', () {
      final receipt = Receipt(width: 8)..text('a');
      expect(receipt.toEscPos(charset: ReceiptCharset.pc858), [
        0x1B, 0x40, 0x61, 0x0A, //
      ]);
    });

    test('a rule can be a box-drawing line', () {
      final receipt = Receipt(width: 8)..rule('─');
      expect(receipt.toText(), '────────\n');
      expect(receipt.toEscPos(charset: ReceiptCharset.pc858).sublist(2), [
        ...List.filled(8, 0xC4),
        0x0A,
      ]);
    });

    test('the layout does not depend on the charset', () {
      final receipt = Receipt(width: 12)..row('Grüner Tee', '3 €');
      final cp1252 = receipt.toEscPos();
      final pc858 = receipt.toEscPos(charset: ReceiptCharset.pc858);
      expect(pc858, hasLength(cp1252.length));
    });
  });
}
