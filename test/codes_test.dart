import 'dart:convert';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// The check digit of an EAN or UPC number, worked out here a second time
/// so the tests do not lean on the code they test.
String eanCheckDigitOf(String number) {
  final body = number.substring(0, number.length - 1).split('').reversed;
  var sum = 0;
  var weight = 3;
  for (final digit in body) {
    sum += int.parse(digit) * weight;
    weight = 4 - weight;
  }
  return '${(10 - sum % 10) % 10}';
}

/// The bytes after the reset every job starts with.
List<int> body(Receipt receipt) => receipt.toEscPos().sublist(2);

void main() {
  group('qrCode', () {
    test('sets model, size and level, stores the content and prints it', () {
      final receipt = Receipt()..qrCode('Hi', align: ReceiptAlign.left);
      expect(body(receipt), [
        0x1D, 0x28, 0x6B, 4, 0, 49, 65, 50, 0, // model 2
        0x1D, 0x28, 0x6B, 3, 0, 49, 67, 6, // 6 dots per module
        0x1D, 0x28, 0x6B, 3, 0, 49, 69, 49, // level M
        0x1D, 0x28, 0x6B, 5, 0, 49, 80, 48, 0x48, 0x69, // store "Hi"
        0x1D, 0x28, 0x6B, 3, 0, 49, 81, 48, // print
      ]);
    });

    test('is centred by the printer unless asked otherwise', () {
      final centred = body(Receipt()..qrCode('Hi'));
      expect(centred.take(3), [0x1B, 0x61, 1]);
      expect(centred.skip(centred.length - 3), [0x1B, 0x61, 0]);

      final right = body(Receipt()..qrCode('Hi', align: ReceiptAlign.right));
      expect(right.take(3), [0x1B, 0x61, 2]);
      expect(right.skip(right.length - 3), [0x1B, 0x61, 0]);
    });

    test('sends the module size and the correction level', () {
      for (final (index, level) in ReceiptQrCorrection.values.indexed) {
        final bytes = body(
          Receipt()..qrCode(
            'x',
            moduleSize: 3,
            correction: level,
            align: ReceiptAlign.left,
          ),
        );
        expect(bytes.sublist(9, 17), [0x1D, 0x28, 0x6B, 3, 0, 49, 67, 3]);
        expect(bytes.sublist(17, 25), [
          0x1D, 0x28, 0x6B, 3, 0, 49, 69, 48 + index, //
        ]);
      }
    });

    test('content is UTF-8 and its length is counted in bytes', () {
      final bytes = body(
        Receipt()..qrCode('Café €5', align: ReceiptAlign.left),
      );
      final content = utf8.encode('Café €5');
      expect(content, hasLength(10));
      expect(bytes.sublist(25, 33), [0x1D, 0x28, 0x6B, 13, 0, 49, 80, 48]);
      expect(bytes.sublist(33, 43), content);
    });

    test('a long content has its length in two bytes', () {
      final data = 'a' * 300;
      final bytes = body(Receipt()..qrCode(data, align: ReceiptAlign.left));
      // 300 + 3 = 303 = 47 + 1 * 256
      expect(bytes.sublist(25, 30), [0x1D, 0x28, 0x6B, 47, 1]);
      expect(bytes, hasLength(25 + 8 + 300 + 8));
    });

    test('content that looks like a command stays inside its length', () {
      // ESC @ would reset the printer, GS V would cut the paper. In a QR
      // code they are content: the printer reads exactly the bytes counted.
      const data = 'a\x1B@\x1DVA\x00';
      final bytes = body(Receipt()..qrCode(data, align: ReceiptAlign.left));
      expect(bytes.sublist(25, 33), [0x1D, 0x28, 0x6B, 10, 0, 49, 80, 48]);
      expect(bytes.sublist(33, 40), data.codeUnits);
      expect(bytes.sublist(40), [0x1D, 0x28, 0x6B, 3, 0, 49, 81, 48]);
    });

    test('is a bracketed line in text', () {
      final receipt = Receipt(width: 32)
        ..text('Your receipt online', align: ReceiptAlign.center)
        ..qrCode('https://example.com/r/4711')
        ..qrCode('left', align: ReceiptAlign.left)
        ..qrCode('right', align: ReceiptAlign.right);
      expect(receipt.toLines(), [
        '      Your receipt online',
        '[QR: https://example.com/r/4711]',
        '[QR: left]',
        '                     [QR: right]',
      ]);

      // On narrow paper the content wraps like a long word.
      final narrow = Receipt(width: 16)
        ..qrCode('https://example.com/r/4711', align: ReceiptAlign.left);
      expect(narrow.toLines(), ['[QR:', 'https://example.', 'com/r/4711]']);
    });

    test('rejects what a QR code cannot hold', () {
      final receipt = Receipt();
      expect(() => receipt.qrCode(''), throwsArgumentError);
      expect(() => receipt.qrCode('x', moduleSize: 0), throwsRangeError);
      expect(() => receipt.qrCode('x', moduleSize: 17), throwsRangeError);

      receipt.qrCode('a' * 2331);
      expect(() => receipt.qrCode('a' * 2332), throwsArgumentError);
      receipt.qrCode('a' * 2953, correction: ReceiptQrCorrection.low);
      expect(
        () => receipt.qrCode('a' * 1274, correction: ReceiptQrCorrection.high),
        throwsArgumentError,
      );
      // Counted in bytes: é is two.
      expect(() => receipt.qrCode('é' * 1200), throwsArgumentError);
    });
  });

  group('barcode', () {
    test('Code 128 selects code set B and carries its length', () {
      final receipt = Receipt()..barcode('A-47', align: ReceiptAlign.left);
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        0x1D, 0x6B, 73, 6, 0x7B, 0x42, 0x41, 0x2D, 0x34, 0x37, // {BA-47
      ]);
    });

    test('a brace in Code 128 is sent twice', () {
      final bytes = body(Receipt()..barcode('a{b', align: ReceiptAlign.left));
      expect(bytes.sublist(9), [
        0x1D, 0x6B, 73, 6, 0x7B, 0x42, 0x61, 0x7B, 0x7B, 0x62, //
      ]);
    });

    test('height, module width and text position are sent', () {
      final bytes = body(
        Receipt()..barcode(
          '1',
          height: 40,
          moduleWidth: 3,
          text: ReceiptBarcodeText.none,
          align: ReceiptAlign.left,
        ),
      );
      expect(bytes.take(9), [0x1D, 0x68, 40, 0x1D, 0x77, 3, 0x1D, 0x48, 0]);

      final above = body(
        Receipt()..barcode(
          '1',
          text: ReceiptBarcodeText.above,
          align: ReceiptAlign.left,
        ),
      );
      expect(above.sublist(6, 9), [0x1D, 0x48, 1]);
    });

    test('is centred by the printer unless asked otherwise', () {
      final bytes = body(Receipt()..barcode('1'));
      expect(bytes.take(3), [0x1B, 0x61, 1]);
      expect(bytes.skip(bytes.length - 3), [0x1B, 0x61, 0]);
    });

    test('EAN-13 gets its check digit', () {
      final receipt = Receipt()
        ..barcode(
          '400638133393',
          type: ReceiptBarcode.ean13,
          align: ReceiptAlign.left,
        );
      expect(body(receipt).sublist(9), [
        0x1D, 0x6B, 67, 13, ...'4006381333931'.codeUnits, //
      ]);
      expect(receipt.toLines(), ['[EAN-13: 4006381333931]']);
    });

    test('EAN-13 with a check digit is checked', () {
      final receipt = Receipt()
        ..barcode('4006381333931', type: ReceiptBarcode.ean13);
      expect(receipt.toLines().single.trim(), '[EAN-13: 4006381333931]');
      expect(
        () => receipt.barcode('4006381333932', type: ReceiptBarcode.ean13),
        throwsArgumentError,
      );
    });

    test('EAN-8 gets or keeps its check digit', () {
      final receipt = Receipt()
        ..barcode(
          '7351353',
          type: ReceiptBarcode.ean8,
          align: ReceiptAlign.left,
        )
        ..barcode(
          '73513537',
          type: ReceiptBarcode.ean8,
          align: ReceiptAlign.left,
        );
      expect(receipt.toLines(), ['[EAN-8: 73513537]', '[EAN-8: 73513537]']);
      expect(body(receipt).sublist(9, 21), [
        0x1D, 0x6B, 68, 8, ...'73513537'.codeUnits, //
      ]);
      expect(
        () => receipt.barcode('73513538', type: ReceiptBarcode.ean8),
        throwsArgumentError,
      );
    });

    test('a check digit of zero', () {
      // 3 * (0+0+0+0+0+0) + (0+0+0+0+0+0) = 0.
      final receipt = Receipt()
        ..barcode('000000000000', type: ReceiptBarcode.ean13);
      expect(receipt.toLines().single.trim(), '[EAN-13: 0000000000000]');
    });

    test('rejects content the barcode cannot hold', () {
      final receipt = Receipt();
      for (final data in ['', 'Tea\x1B@', 'Café', 'a\nb']) {
        expect(() => receipt.barcode(data), throwsArgumentError, reason: data);
      }
      for (final data in ['', '12345', '40063813339A', '40063813339311']) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.ean13),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(
        () => receipt.barcode('123456', type: ReceiptBarcode.ean8),
        throwsArgumentError,
      );
      expect(receipt.toLines(), isEmpty);
    });

    test('Code 128 is as long as one command can carry', () {
      final receipt = Receipt()..barcode('a' * 253, align: ReceiptAlign.left);
      expect(body(receipt)[12], 255);
      expect(() => receipt.barcode('a' * 254), throwsArgumentError);
      // A brace takes two bytes.
      expect(() => receipt.barcode('{' * 127), throwsArgumentError);
      receipt.barcode('{' * 126);
    });

    test('height and module width have the range of their commands', () {
      final receipt = Receipt();
      expect(() => receipt.barcode('1', height: 0), throwsRangeError);
      expect(() => receipt.barcode('1', height: 256), throwsRangeError);
      expect(() => receipt.barcode('1', moduleWidth: 1), throwsRangeError);
      expect(() => receipt.barcode('1', moduleWidth: 7), throwsRangeError);
      receipt.barcode('1', height: 255, moduleWidth: 6);
    });

    test('UPC-A gets its check digit', () {
      final receipt = Receipt()
        ..barcode(
          '03600029145',
          type: ReceiptBarcode.upcA,
          align: ReceiptAlign.left,
        );
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        0x1D, 0x6B, 65, 12, ...'036000291452'.codeUnits, //
      ]);
      expect(receipt.toLines(), ['[UPC-A: 036000291452]']);
    });

    test('UPC-A with a check digit is checked', () {
      final receipt = Receipt()
        ..barcode(
          '036000291452',
          type: ReceiptBarcode.upcA,
          align: ReceiptAlign.left,
        );
      expect(receipt.toLines(), ['[UPC-A: 036000291452]']);
      expect(body(receipt).sublist(9), [
        0x1D, 0x6B, 65, 12, ...'036000291452'.codeUnits, //
      ]);
      expect(
        () => receipt.barcode('036000291453', type: ReceiptBarcode.upcA),
        throwsArgumentError,
      );
      // 3 * (0+2+4+6+8+0) + (1+3+5+7+9) = 85, so the check digit is 5.
      receipt.barcode(
        '01234567890',
        type: ReceiptBarcode.upcA,
        align: ReceiptAlign.left,
      );
      expect(receipt.toLines().last, '[UPC-A: 012345678905]');
    });

    test('UPC-E is sent as the UPC-A number it stands for', () {
      final receipt = Receipt()
        ..barcode(
          '123456',
          type: ReceiptBarcode.upcE,
          align: ReceiptAlign.left,
        );
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        // 123456 ends in 6: maker 12345, article 00006. Check digit:
        // 3 * (0+2+4+0+0+6) + (1+3+5+0+0) = 45, so 5.
        0x1D, 0x6B, 66, 12, ...'012345000065'.codeUnits, //
      ]);
      expect(receipt.toLines(), ['[UPC-E: 01234565]']);
    });

    test('UPC-E takes 6, 7 or 8 digits and the UPC-A number', () {
      for (final data in [
        '425261',
        '0425261',
        '04252614',
        '04210000526',
        '042100005264',
      ]) {
        final receipt = Receipt()
          ..barcode(data, type: ReceiptBarcode.upcE, align: ReceiptAlign.left);
        expect(receipt.toLines(), ['[UPC-E: 04252614]'], reason: data);
        expect(body(receipt).sublist(9), [
          0x1D, 0x6B, 66, 12, ...'042100005264'.codeUnits, //
        ], reason: data);
      }
    });

    test('UPC-E puts the zeros back where the last digit says', () {
      // Short number -> the UPC-A number with its check digit.
      const numbers = {
        '123450': '012000003455',
        '123451': '012100003454',
        '123452': '012200003453',
        '123453': '012300000451',
        '123454': '012340000053',
        '123455': '012345000058',
        '123459': '012345000096',
        '000000': '000000000000',
        '999999': '099999000092',
      };
      numbers.forEach((six, upcA) {
        expect(eanCheckDigitOf(upcA), upcA[11], reason: upcA);
        final receipt = Receipt()
          ..barcode(six, type: ReceiptBarcode.upcE, align: ReceiptAlign.left);
        expect(body(receipt).sublist(13), upcA.codeUnits, reason: six);
        expect(receipt.toLines(), ['[UPC-E: 0$six${upcA[11]}]'], reason: six);
        // And back: the UPC-A number gives the same short number.
        final back = Receipt()
          ..barcode(upcA, type: ReceiptBarcode.upcE, align: ReceiptAlign.left);
        expect(back.toLines(), receipt.toLines(), reason: upcA);
        expect(body(back), body(receipt), reason: upcA);
      });
    });

    test('UPC-E checks a check digit that is given', () {
      final receipt = Receipt();
      for (final data in ['01234566', '04252610', '012345000066']) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.upcE),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('check digit'),
            ),
          ),
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('UPC-E is for number system 0', () {
      final receipt = Receipt();
      for (final data in [
        '1425261',
        '14252614',
        '14210000526',
        '942100005264',
      ]) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.upcE),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('number system 0'),
            ),
          ),
          reason: data,
        );
      }
    });

    test('UPC-E refuses a UPC-A number without a short form', () {
      final receipt = Receipt();
      for (final data in [
        '036000291452', // no zeros in the middle
        '01234500000', // article 00000: the last digit would have to be 0
        '01234500004', // article 00004 needs a maker that ends in 0
        '01230000100', // maker 12300 leaves room for two digits only
        '01200010000', // maker 12000 leaves room for three digits only
      ]) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.upcE),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('no UPC-E form'),
            ),
          ),
          reason: data,
        );
      }
    });

    test('UPC-E refuses six digits that are not the short form', () {
      // Each stands for a number that a shorter rule writes differently:
      // 120003 is maker 12000, article 00000 - and that is 120000.
      const others = {
        '120003': '120000',
        '121003': '120001',
        '123004': '123003',
        '120004': '120000',
        '123405': '123454',
        '100009': '100090',
      };
      final receipt = Receipt();
      others.forEach((given, written) {
        expect(
          () => receipt.barcode(given, type: ReceiptBarcode.upcE),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'message',
              contains('is written $written'),
            ),
          ),
          reason: given,
        );
        receipt.barcode(written, type: ReceiptBarcode.upcE);
      });
    });

    test('UPC-E is digits of one of five lengths', () {
      final receipt = Receipt();
      for (final data in [
        '',
        '12345',
        '012345678',
        '0123456789',
        '0421000052640',
        '12345A',
        '1234 6',
        '１２３４５６',
      ]) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.upcE),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('a short number is taken or the error names the right one', () {
      // Every seventh of the million short numbers: it is either the short
      // form of what it stands for, or the error says how to write it.
      var valid = 0;
      for (var n = 0; n < 1000000; n += 7) {
        final six = n.toString().padLeft(6, '0');
        try {
          final lines = (Receipt()..barcode(six, type: ReceiptBarcode.upcE))
              .toLines();
          expect(
            lines.single.trim(),
            matches(RegExp('^\\[UPC-E: 0$six\\d]\$')),
          );
          valid++;
        } on ArgumentError catch (e) {
          expect(e.message, contains('is written'), reason: six);
        }
      }
      // By last digit: 0 to 2 are always the short form (30 %), 3 only
      // with a third digit above 2 (7 %), 4 only with a fourth digit that
      // is not 0 (9 %), 5 to 9 only with a fifth digit that is not 0
      // (5 * 9 %). Together 91 %.
      expect(valid / (1000000 / 7), closeTo(0.91, 0.001));
    });

    test('UPC-A is 11 or 12 digits', () {
      final receipt = Receipt();
      for (final data in [
        '',
        '0360002914',
        '0360002914520',
        '0360002914A',
        '03600 29145',
        '4006381333931',
      ]) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.upcA),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('Code 39 is sent as given, with its length', () {
      final receipt = Receipt()
        ..barcode(
          'PART-47',
          type: ReceiptBarcode.code39,
          align: ReceiptAlign.left,
        );
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        0x1D, 0x6B, 69, 7, 0x50, 0x41, 0x52, 0x54, 0x2D, 0x34, 0x37, //
      ]);
      expect(receipt.toLines(), ['[CODE39: PART-47]']);
    });

    test('Code 39 takes each of its 43 characters', () {
      const all = r'0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ -.$/+%';
      expect(all, hasLength(43));
      final receipt = Receipt(width: 60)
        ..barcode(all, type: ReceiptBarcode.code39, align: ReceiptAlign.left);
      expect(body(receipt).sublist(9), [
        0x1D, 0x6B, 69, 43, ...all.codeUnits, //
      ]);
      expect(receipt.toLines(), ['[CODE39: $all]']);
    });

    test('Code 39 rejects what it has no bars for', () {
      final receipt = Receipt();
      // The printer adds the start and stop character, so * is not content.
      for (final data in [
        '',
        'part-47',
        '*PART*',
        'A*B',
        'A_B',
        'A,B',
        'CAFÉ',
        'A\x1B@',
        'A\nB',
      ]) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.code39),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('Code 39 is as long as one command can carry', () {
      final receipt = Receipt()
        ..barcode(
          'A' * 255,
          type: ReceiptBarcode.code39,
          align: ReceiptAlign.left,
        );
      expect(body(receipt)[12], 255);
      expect(body(receipt), hasLength(9 + 4 + 255));
      expect(
        () => receipt.barcode('A' * 256, type: ReceiptBarcode.code39),
        throwsArgumentError,
      );
    });

    test('ITF is sent as given, with its length', () {
      final receipt = Receipt()
        ..barcode('001234', type: ReceiptBarcode.itf, align: ReceiptAlign.left);
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        0x1D, 0x6B, 70, 6, 0x30, 0x30, 0x31, 0x32, 0x33, 0x34, //
      ]);
      expect(receipt.toLines(), ['[ITF: 001234]']);
    });

    test('ITF is an even number of digits', () {
      final receipt = Receipt();
      for (final data in ['', '1', '123', '12A4', '12 4', '12.4', '12\n4']) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.itf),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);

      receipt.barcode('12', type: ReceiptBarcode.itf, align: ReceiptAlign.left);
      expect(body(receipt).sublist(9), [0x1D, 0x6B, 70, 2, 0x31, 0x32]);
    });

    test('ITF is as long as one command can carry', () {
      final receipt = Receipt()
        ..barcode(
          '1' * 254,
          type: ReceiptBarcode.itf,
          align: ReceiptAlign.left,
        );
      expect(body(receipt)[12], 254);
      expect(body(receipt), hasLength(9 + 4 + 254));
      expect(
        () => receipt.barcode('1' * 256, type: ReceiptBarcode.itf),
        throwsArgumentError,
      );
    });

    test('Code 128 set C sends a byte for every pair of digits', () {
      final receipt = Receipt()
        ..barcode(
          '00129934',
          type: ReceiptBarcode.code128C,
          align: ReceiptAlign.left,
        );
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        0x1D, 0x6B, 73, 6, 0x7B, 0x43, 0, 12, 99, 34, // {C 00 12 99 34
      ]);
      expect(receipt.toLines(), ['[CODE128: 00129934]']);
    });

    test('Code 128 set C is half as long as set B', () {
      const number = '2026122100004711';
      final setB = body(Receipt()..barcode(number, align: ReceiptAlign.left));
      final setC = body(
        Receipt()..barcode(
          number,
          type: ReceiptBarcode.code128C,
          align: ReceiptAlign.left,
        ),
      );
      expect(setB.sublist(9, 15), [0x1D, 0x6B, 73, 18, 0x7B, 0x42]);
      expect(setC.sublist(9), [
        0x1D, 0x6B, 73, 10, 0x7B, 0x43, 20, 26, 12, 21, 0, 0, 47, 11, //
      ]);
    });

    test('Code 128 set C is an even number of digits', () {
      final receipt = Receipt();
      for (final data in ['', '1', '123', '12A4', '12 4', '12{4', '12\x1B4']) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.code128C),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('Code 128 set C is as long as one command can carry', () {
      final receipt = Receipt()
        ..barcode(
          '98' * 253,
          type: ReceiptBarcode.code128C,
          align: ReceiptAlign.left,
        );
      final bytes = body(receipt);
      expect(bytes.sublist(9, 15), [0x1D, 0x6B, 73, 255, 0x7B, 0x43]);
      expect(bytes.sublist(15), List.filled(253, 98));
      expect(
        () => receipt.barcode('98' * 254, type: ReceiptBarcode.code128C),
        throwsArgumentError,
      );
    });

    test('Codabar is sent with its start and stop character', () {
      final receipt = Receipt()
        ..barcode(
          'A40156B',
          type: ReceiptBarcode.codabar,
          align: ReceiptAlign.left,
        );
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        0x1D, 0x6B, 71, 7, 0x41, 0x34, 0x30, 0x31, 0x35, 0x36, 0x42, //
      ]);
      expect(receipt.toLines(), ['[CODABAR: A40156B]']);
    });

    test('Codabar without the two letters gets A at both ends', () {
      final receipt = Receipt()
        ..barcode(
          '40156',
          type: ReceiptBarcode.codabar,
          align: ReceiptAlign.left,
        );
      expect(body(receipt).sublist(9), [
        0x1D, 0x6B, 71, 7, 0x41, 0x34, 0x30, 0x31, 0x35, 0x36, 0x41, //
      ]);
      expect(receipt.toLines(), ['[CODABAR: A40156A]']);
    });

    test('Codabar takes each of its 16 characters and every letter pair', () {
      const all = r'0123456789-$:/.+';
      expect(all, hasLength(16));
      for (final start in ['A', 'B', 'C', 'D']) {
        for (final stop in ['A', 'B', 'C', 'D']) {
          final receipt = Receipt(width: 60)
            ..barcode(
              '$start$all$stop',
              type: ReceiptBarcode.codabar,
              align: ReceiptAlign.left,
            );
          expect(body(receipt).sublist(9), [
            0x1D, 0x6B, 71, 18, ...'$start$all$stop'.codeUnits, //
          ]);
          expect(receipt.toLines(), ['[CODABAR: $start$all$stop]']);
        }
      }
    });

    test('Codabar rejects what it has no bars for', () {
      final receipt = Receipt();
      for (final data in [
        '',
        // A start and a stop character with nothing between them.
        'AB',
        'A',
        // One of the two letters only.
        'A40156',
        '40156B',
        // A letter in the middle, other letters, small letters.
        'A40A156B',
        'E40156E',
        'a40156b',
        'A40156b',
        '*40156*',
        '40 156',
        '40,156',
        '40%156',
        'A40156B\n',
        '40156\n',
        '\n40156',
        '40\x1B@',
      ]) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.codabar),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('Codabar is as long as one command can carry', () {
      final receipt = Receipt()
        ..barcode(
          'C${'1' * 253}D',
          type: ReceiptBarcode.codabar,
          align: ReceiptAlign.left,
        )
        ..barcode(
          '1' * 253,
          type: ReceiptBarcode.codabar,
          align: ReceiptAlign.left,
        );
      final bytes = body(receipt);
      expect(bytes[12], 255);
      expect(bytes, hasLength(2 * (9 + 4 + 255)));
      // The two added letters count as well.
      expect(
        () => receipt.barcode('1' * 254, type: ReceiptBarcode.codabar),
        throwsArgumentError,
      );
      expect(
        () => receipt.barcode('A${'1' * 254}A', type: ReceiptBarcode.codabar),
        throwsArgumentError,
      );
    });

    test('Code 93 is sent as given, with its length', () {
      final receipt = Receipt()
        ..barcode(
          'Lot 7/b',
          type: ReceiptBarcode.code93,
          align: ReceiptAlign.left,
        );
      expect(body(receipt), [
        0x1D, 0x68, 80, // height
        0x1D, 0x77, 2, // module width
        0x1D, 0x48, 2, // text below
        0x1D, 0x6B, 72, 7, 0x4C, 0x6F, 0x74, 0x20, 0x37, 0x2F, 0x62, //
      ]);
      expect(receipt.toLines(), ['[CODE93: Lot 7/b]']);
    });

    test('Code 93 takes every ASCII character from space to ~', () {
      final all = String.fromCharCodes([for (var c = 0x20; c <= 0x7E; c++) c]);
      expect(all, hasLength(95));
      final receipt = Receipt(width: 120)
        ..barcode(all, type: ReceiptBarcode.code93, align: ReceiptAlign.left);
      expect(body(receipt).sublist(9), [0x1D, 0x6B, 72, 95, ...all.codeUnits]);
      // A brace is not doubled as it is for Code 128.
      expect(body(Receipt()..barcode('{', type: ReceiptBarcode.code93)), [
        0x1B, 0x61, 1, //
        0x1D, 0x68, 80, 0x1D, 0x77, 2, 0x1D, 0x48, 2, //
        0x1D, 0x6B, 72, 1, 0x7B, //
        0x1B, 0x61, 0, //
      ]);
    });

    test('Code 93 rejects what is not printable ASCII', () {
      final receipt = Receipt();
      for (final data in [
        '',
        'CAFÉ',
        'A\x1B@',
        'A\nB',
        'A\tB',
        'A\x7F',
        '€5',
      ]) {
        expect(
          () => receipt.barcode(data, type: ReceiptBarcode.code93),
          throwsArgumentError,
          reason: data,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('Code 93 is as long as one command can carry', () {
      final receipt = Receipt()
        ..barcode(
          'a' * 255,
          type: ReceiptBarcode.code93,
          align: ReceiptAlign.left,
        );
      expect(body(receipt)[12], 255);
      expect(body(receipt), hasLength(9 + 4 + 255));
      expect(
        () => receipt.barcode('a' * 256, type: ReceiptBarcode.code93),
        throwsArgumentError,
      );
    });

    test('every kind takes the settings and the alignment', () {
      const samples = {
        ReceiptBarcode.code128: 'A-47',
        ReceiptBarcode.code128C: '4711',
        ReceiptBarcode.ean13: '4006381333931',
        ReceiptBarcode.ean8: '73513537',
        ReceiptBarcode.upcA: '036000291452',
        ReceiptBarcode.upcE: '01234565',
        ReceiptBarcode.code39: 'A-47',
        ReceiptBarcode.itf: '4711',
        ReceiptBarcode.codabar: 'B4711C',
        ReceiptBarcode.code93: 'a-47',
      };
      const systems = {
        ReceiptBarcode.code128: 73,
        ReceiptBarcode.code128C: 73,
        ReceiptBarcode.ean13: 67,
        ReceiptBarcode.ean8: 68,
        ReceiptBarcode.upcA: 65,
        ReceiptBarcode.upcE: 66,
        ReceiptBarcode.code39: 69,
        ReceiptBarcode.itf: 70,
        ReceiptBarcode.codabar: 71,
        ReceiptBarcode.code93: 72,
      };
      for (final type in ReceiptBarcode.values) {
        final bytes = body(
          Receipt()..barcode(
            samples[type]!,
            type: type,
            height: 60,
            moduleWidth: 3,
            text: ReceiptBarcodeText.above,
          ),
        );
        expect(bytes.take(15), [
          0x1B, 0x61, 1, //
          0x1D, 0x68, 60, 0x1D, 0x77, 3, 0x1D, 0x48, 1, //
          0x1D, 0x6B, systems[type]!, //
        ], reason: type.name);
        // The length byte counts exactly what lies before the alignment
        // is set back.
        expect(bytes[15], bytes.length - 16 - 3, reason: type.name);
        expect(bytes.skip(bytes.length - 3), [0x1B, 0x61, 0]);
      }
    });

    test('the new kinds are bracketed lines in text', () {
      final receipt = Receipt(width: 24)
        ..barcode('03600029145', type: ReceiptBarcode.upcA)
        ..barcode(
          'PART-4711',
          type: ReceiptBarcode.code39,
          align: ReceiptAlign.right,
        )
        ..barcode(
          '00012345678905',
          type: ReceiptBarcode.itf,
          align: ReceiptAlign.left,
        )
        ..barcode('2026122100004711', type: ReceiptBarcode.code128C);
      expect(receipt.toLines(), [
        ' [UPC-A: 036000291452]',
        '     [CODE39: PART-4711]',
        '[ITF: 00012345678905]',
        // Too long for one line: wrapped, and each line centred.
        '       [CODE128:',
        '   2026122100004711]',
      ]);
    });

    test('is a bracketed line in text, placed like text', () {
      final receipt = Receipt(width: 24)
        ..barcode('ORDER-4711')
        ..barcode('ORDER-4711', align: ReceiptAlign.right);
      expect(receipt.toLines(), [
        ' [CODE128: ORDER-4711]',
        '   [CODE128: ORDER-4711]',
      ]);
    });
  });

  test('text around a code keeps its own commands', () {
    final receipt = Receipt(width: 8)
      ..text('a', bold: true)
      ..barcode('1', align: ReceiptAlign.left)
      ..text('b');
    expect(body(receipt), [
      0x1B, 0x45, 1, 0x61, 0x0A, 0x1B, 0x45, 0, //
      0x1D, 0x68, 80, 0x1D, 0x77, 2, 0x1D, 0x48, 2, //
      0x1D, 0x6B, 73, 3, 0x7B, 0x42, 0x31, //
      0x62, 0x0A, //
    ]);
  });
}
