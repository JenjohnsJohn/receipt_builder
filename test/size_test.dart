import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

void main() {
  group('text', () {
    test('wide text wraps at half the width', () {
      final receipt = Receipt(width: 16)
        ..text('Table 12 window', size: ReceiptSize.wide);
      // 8 characters per line, each two columns wide.
      expect(receipt.toLines(), ['T a b l e   1 2', 'w i n d o w']);
    });

    test('wide text is aligned in the columns of the paper', () {
      final receipt = Receipt(width: 16)
        ..text('No 7', align: ReceiptAlign.center, size: ReceiptSize.large)
        ..text('No 7', align: ReceiptAlign.right, size: ReceiptSize.wide)
        ..text('centre', align: ReceiptAlign.center);
      expect(receipt.toLines(), [
        '    N o   7',
        '        N o   7',
        '     centre',
      ]);
    });

    test('tall text keeps the full width', () {
      final receipt = Receipt(width: 16)
        ..text('Sixteen columns!', size: ReceiptSize.tall);
      expect(receipt.toLines(), ['Sixteen columns!']);
    });

    test('an odd width leaves the last column empty', () {
      final receipt = Receipt(width: 9)
        ..text('abcdefgh', size: ReceiptSize.wide);
      expect(receipt.toLines(), ['a b c d', 'e f g h']);
    });

    test('a character outside the basic plane stays in one piece', () {
      final receipt = Receipt(width: 8)..text('a😀b', size: ReceiptSize.wide);
      expect(receipt.toLines(), ['a 😀 b']);
    });
  });

  group('row', () {
    test('a wide row puts the value at the right edge of the paper', () {
      final receipt = Receipt(width: 24)
        ..row('TOTAL', '13.50', size: ReceiptSize.large)
        ..row('incl. VAT', '0.88');
      expect(receipt.toLines(), [
        'T O T A L     1 3 . 5 0',
        'incl. VAT           0.88',
      ]);
    });

    test('a wide row wraps the left text in half the columns', () {
      final receipt = Receipt(width: 24)
        ..row('Amount due today', '9.00', size: ReceiptSize.wide);
      expect(receipt.toLines(), [
        'A m o u n t     9 . 0 0',
        'd u e',
        't o d a y',
      ]);
    });

    test('a value that fits at normal size can be too long when wide', () {
      final receipt = Receipt(width: 16)..row('Sum', '1,234.50');
      expect(
        () => receipt.row('Sum', '1,234.50', size: ReceiptSize.wide),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('8 columns'),
          ),
        ),
      );
      expect(receipt.toLines(), hasLength(1));
    });
  });

  test('no line is wider than the paper at any size', () {
    for (var width = 12; width <= 48; width++) {
      for (final size in ReceiptSize.values) {
        final receipt = Receipt(width: width)
          ..text('Thank you for your visit, see you soon', size: size)
          ..text('Receipt 000123', align: ReceiptAlign.right, size: size)
          ..row('Total to pay', '9.5', size: size);
        for (final line in receipt.toLines()) {
          expect(line.length, lessThanOrEqualTo(width), reason: '$size $width');
        }
      }
    }
  });

  group('toEscPos', () {
    List<int> body(Receipt receipt) => receipt.toEscPos().sublist(2);

    test('selects the size for the lines of one item only', () {
      final receipt = Receipt(width: 8)
        ..text('ab cd ef', size: ReceiptSize.wide)
        ..text('x');
      expect(body(receipt), [
        0x1D, 0x21, 0x10, //
        ...'ab'.codeUnits, 0x0A, //
        ...'cd'.codeUnits, 0x0A, //
        ...'ef'.codeUnits, 0x0A, //
        0x1D, 0x21, 0x00, //
        0x78, 0x0A, //
      ]);
    });

    test('has one size byte for width and height together', () {
      final tall = Receipt(width: 8)..text('a', size: ReceiptSize.tall);
      expect(body(tall), [
        0x1D, 0x21, 0x01, //
        0x61, 0x0A, //
        0x1D, 0x21, 0x00, //
      ]);
      final large = Receipt(width: 8)..text('a', size: ReceiptSize.large);
      expect(body(large), [
        0x1D, 0x21, 0x11, //
        0x61, 0x0A, //
        0x1D, 0x21, 0x00, //
      ]);
    });

    test('sends no size command at normal size', () {
      final receipt = Receipt(width: 8)..text('a', size: ReceiptSize.normal);
      expect(body(receipt), [0x61, 0x0A]);
    });

    test('sends the characters once, the printer widens them', () {
      final receipt = Receipt(width: 16)
        ..row('Sum', '2.50', size: ReceiptSize.wide);
      expect(body(receipt), [
        0x1D, 0x21, 0x10, //
        ...'Sum 2.50'.codeUnits, 0x0A, //
        0x1D, 0x21, 0x00, //
      ]);
    });

    test('bold wraps the size, and both end with the item', () {
      final receipt = Receipt(width: 8)
        ..text('a', bold: true, size: ReceiptSize.large);
      expect(body(receipt), [
        0x1B, 0x45, 1, //
        0x1D, 0x21, 0x11, //
        0x61, 0x0A, //
        0x1D, 0x21, 0x00, //
        0x1B, 0x45, 0, //
      ]);
    });
  });
}
