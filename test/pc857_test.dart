import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/pc857.dart';
import 'package:test/test.dart';

void main() {
  group('encodePc857', () {
    test('ASCII is one byte per character', () {
      expect(encodePc857('Tea 2.50'), 'Tea 2.50'.codeUnits);
    });

    test('Turkish letters, small and capital', () {
      expect(encodePc857('çğıöşü'), [0x87, 0xA7, 0x8D, 0x94, 0x9F, 0x81]);
      expect(encodePc857('ÇĞİÖŞÜ'), [0x80, 0xA6, 0x98, 0x99, 0x9E, 0x9A]);
      expect(encodePc857('Teşekkürler'), [
        0x54, 0x65, 0x9F, 0x65, 0x6B, 0x6B, 0x81, 0x72, 0x6C, 0x65, 0x72, //
      ]);
    });

    test('the four letters i', () {
      // I and i are ASCII; the dotless small and the dotted capital are not.
      expect(encodePc857('Iıİi'), [0x49, 0x8D, 0x98, 0x69]);
    });

    test('German and French letters are in the code page too', () {
      expect(encodePc857('äöüßÄÖÜ'), [
        0x84, 0x94, 0x81, 0xE1, 0x8E, 0x99, 0x9A, //
      ]);
      expect(encodePc857('éèêñ'), [0x82, 0x8A, 0x88, 0xA4]);
    });

    test('box-drawing characters are in the code page', () {
      expect(encodePc857('┌─┐│└┘═█'), [
        0xDA, 0xC4, 0xBF, 0xB3, 0xC0, 0xD9, 0xCD, 0xDB, //
      ]);
    });

    test('the first and the last character of the table', () {
      expect(encodePc857('Ç'), [0x80]);
      expect(encodePc857('\u00A0'), [0xFF]);
    });

    test('every byte but the three empty ones belongs to one character', () {
      final seen = <int>{};
      for (var code = 0x80; code <= 0xFFFF; code++) {
        if (code >= 0xD800 && code <= 0xDFFF) continue;
        final byte = encodePc857(String.fromCharCode(code)).single;
        if (byte != 0x3F) expect(seen.add(byte), isTrue, reason: '$byte');
      }
      expect(seen, {
        for (var byte = 0x80; byte <= 0xFF; byte++)
          if (byte != 0xD5 && byte != 0xE7 && byte != 0xF2) byte,
      });
    });

    test('the mark for an empty position is not a character of the page', () {
      expect(encodePc857('\uFFFD'), [0x3F]);
    });

    test('there is no euro sign and no lira sign', () {
      expect(encodePc857('5 €'), [0x35, 0x20, 0x3F]);
      expect(encodePc857('5 ₺'), [0x35, 0x20, 0x3F]);
    });

    test('a character outside the code page becomes a question mark', () {
      expect(encodePc857('日本'), [0x3F, 0x3F]);
      expect(encodePc857('a😀b'), [0x61, 0x3F, 0x62]);
      expect(encodePc857('ý…–'), [0x3F, 0x3F, 0x3F]);
    });

    test('control characters never reach the printer', () {
      expect(encodePc857('\x1B@\n\x7F\u0085'), [0x3F, 0x40, 0x3F, 0x3F, 0x3F]);
    });
  });

  group('toEscPos with PC857', () {
    test('encodes the text and sends the table number', () {
      final receipt = Receipt(width: 8)..text('Çay');
      expect(receipt.toEscPos(codePage: 13, charset: ReceiptCharset.pc857), [
        0x1B, 0x40, 0x1B, 0x74, 13, 0x80, 0x61, 0x79, 0x0A, //
      ]);
    });

    test('a row keeps its columns', () {
      final receipt = Receipt(width: 20)..row('Türk kahvesi', '45,00');
      expect(receipt.toText(), 'Türk kahvesi   45,00\n');
      final bytes = receipt.toEscPos(charset: ReceiptCharset.pc857);
      expect(bytes, hasLength(2 + 20 + 1));
      expect(bytes, isNot(contains(0x3F)));
    });
  });
}
