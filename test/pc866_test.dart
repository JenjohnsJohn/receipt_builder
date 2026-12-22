import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/pc866.dart';
import 'package:test/test.dart';

void main() {
  group('encodePc866', () {
    test('ASCII is one byte per character', () {
      expect(encodePc866('Tea 2.50'), 'Tea 2.50'.codeUnits);
    });

    test('Cyrillic letters next to ASCII', () {
      expect(encodePc866('Чай 2.50'), [
        0x97, 0xA0, 0xA9, 0x20, 0x32, 0x2E, 0x35, 0x30, //
      ]);
      expect(encodePc866('Итого'), [0x88, 0xE2, 0xAE, 0xA3, 0xAE]);
    });

    test('the small letters are split around the box-drawing rows', () {
      // а to п end at 0xAF, р to я start again at 0xE0.
      expect(encodePc866('ноп'), [0xAD, 0xAE, 0xAF]);
      expect(encodePc866('рст'), [0xE0, 0xE1, 0xE2]);
    });

    test('the ends of the alphabet, the letter io and the numero sign', () {
      expect(encodePc866('АЯаяёЁ№'), [
        0x80, 0x9F, 0xA0, 0xEF, 0xF1, 0xF0, 0xFC, //
      ]);
    });

    test('the Ukrainian and Belarusian letters the code page has', () {
      expect(encodePc866('їЇєЄўЎ'), [0xF5, 0xF4, 0xF3, 0xF2, 0xF7, 0xF6]);
    });

    test('the Cyrillic i and ghe with upturn are not in the code page', () {
      expect(encodePc866('іІґҐ'), [0x3F, 0x3F, 0x3F, 0x3F]);
    });

    test('box-drawing characters are in the code page', () {
      expect(encodePc866('┌─┐│└┘═█'), [
        0xDA, 0xC4, 0xBF, 0xB3, 0xC0, 0xD9, 0xCD, 0xDB, //
      ]);
    });

    test('the first and the last character of the table', () {
      expect(encodePc866('А'), [0x80]);
      expect(encodePc866('\u00A0'), [0xFF]);
    });

    test('every byte from 0x80 to 0xFF belongs to exactly one character', () {
      final seen = <int>{};
      for (var code = 0x80; code < 0x3000; code++) {
        final byte = encodePc866(String.fromCharCode(code)).single;
        if (byte != 0x3F) expect(seen.add(byte), isTrue, reason: '$byte');
      }
      expect(seen, {for (var byte = 0x80; byte <= 0xFF; byte++) byte});
    });

    test('a Latin letter that looks like a Cyrillic one keeps its byte', () {
      expect(encodePc866('A'), [0x41]);
      expect(encodePc866('А'), [0x80]);
    });

    test('a character outside the code page becomes a question mark', () {
      expect(encodePc866('日本'), [0x3F, 0x3F]);
      expect(encodePc866('a😀b'), [0x61, 0x3F, 0x62]);
      expect(encodePc866('€üé'), [0x3F, 0x3F, 0x3F]);
    });

    test('control characters never reach the printer', () {
      expect(encodePc866('\x1B@\n\x7F\u0085'), [0x3F, 0x40, 0x3F, 0x3F, 0x3F]);
    });
  });

  group('toEscPos with PC866', () {
    test('encodes the text and sends the table number', () {
      final receipt = Receipt(width: 8)..text('Сумма');
      expect(receipt.toEscPos(codePage: 17, charset: ReceiptCharset.pc866), [
        0x1B, 0x40, 0x1B, 0x74, 17, 0x91, 0xE3, 0xAC, 0xAC, 0xA0, 0x0A, //
      ]);
    });

    test('a row keeps its columns', () {
      final receipt = Receipt(width: 16)..row('Чай', '2.50');
      expect(receipt.toText(), 'Чай         2.50\n');
      final bytes = receipt.toEscPos(charset: ReceiptCharset.pc866);
      expect(bytes, hasLength(2 + 16 + 1));
      expect(bytes.sublist(2, 5), [0x97, 0xA0, 0xA9]);
    });
  });

  group('ReceiptCharset', () {
    test('one receipt gives different bytes per code page', () {
      final receipt = Receipt(width: 8)..text('ö─');
      List<int> line(ReceiptCharset charset) =>
          receipt.toEscPos(charset: charset).sublist(2, 4);
      expect(line(ReceiptCharset.windows1252), [0xF6, 0x3F]);
      expect(line(ReceiptCharset.pc858), [0x94, 0xC4]);
      expect(line(ReceiptCharset.pc852), [0x94, 0xC4]);
      expect(line(ReceiptCharset.pc866), [0x3F, 0xC4]);
    });
  });
}
