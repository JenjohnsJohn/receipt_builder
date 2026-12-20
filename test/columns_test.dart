import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/layout.dart';
import 'package:test/test.dart';

const _right = ReceiptAlign.right;

void main() {
  group('columnWidths', () {
    test('keeps fixed widths and gives the rest to the open column', () {
      const columns = [
        ReceiptColumn('2', width: 3),
        ReceiptColumn('Flat white'),
        ReceiptColumn('7.00', width: 7),
      ];
      // 32 - 3 - 7 - two gaps = 20.
      expect(columnWidths(columns, 32), [3, 20, 7]);
    });

    test('splits the rest evenly and hands spare columns to the first', () {
      const columns = [
        ReceiptColumn('a'),
        ReceiptColumn('b'),
        ReceiptColumn('c'),
      ];
      // 32 - two gaps = 30 = 10 + 10 + 10; 34 - 2 = 32 = 11 + 11 + 10.
      expect(columnWidths(columns, 32), [10, 10, 10]);
      expect(columnWidths(columns, 34), [11, 11, 10]);
    });

    test('counts the gap between columns, not after the last', () {
      const columns = [ReceiptColumn('a', width: 4), ReceiptColumn('b')];
      expect(columnWidths(columns, 10, gap: 0), [4, 6]);
      expect(columnWidths(columns, 10, gap: 3), [4, 3]);
    });

    test('accepts fixed columns that fill the paper or leave some free', () {
      const columns = [
        ReceiptColumn('a', width: 4),
        ReceiptColumn('b', width: 5),
      ];
      expect(columnWidths(columns, 10), [4, 5]);
      expect(columnWidths(columns, 20), [4, 5]);
    });

    test('rejects an empty list, a zero width and a negative gap', () {
      expect(() => columnWidths(const [], 32), throwsArgumentError);
      expect(
        () => columnWidths(const [ReceiptColumn('a', width: 0)], 32),
        throwsArgumentError,
      );
      expect(
        () => columnWidths(const [ReceiptColumn('a')], 32, gap: -1),
        throwsArgumentError,
      );
    });

    test('rejects columns that do not fit, and says how many are needed', () {
      const tooWide = [
        ReceiptColumn('a', width: 6),
        ReceiptColumn('b', width: 5),
      ];
      expect(() => columnWidths(tooWide, 11), throwsArgumentError);

      const noRoomForOpen = [ReceiptColumn('a', width: 9), ReceiptColumn('b')];
      expect(
        () => columnWidths(noRoomForOpen, 10),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            'Need 11 columns with their gaps, the paper has 10',
          ),
        ),
      );
    });
  });

  group('layoutColumns', () {
    test('places every cell in its column', () {
      const columns = [
        ReceiptColumn('2', width: 3, align: _right),
        ReceiptColumn('Flat white'),
        ReceiptColumn('3.50', width: 6, align: _right),
        ReceiptColumn('7.00', width: 7, align: _right),
      ];
      expect(layoutColumns(columns, 32), ['  2 Flat white      3.50    7.00']);
    });

    test('wraps a cell inside its column and leaves the others empty', () {
      const columns = [
        ReceiptColumn('1', width: 3, align: _right),
        ReceiptColumn('Cheese toastie with pickles'),
        ReceiptColumn('6.50', width: 7, align: _right),
      ];
      expect(layoutColumns(columns, 24), [
        '  1 Cheese          6.50',
        '    toastie with',
        '    pickles',
      ]);
    });

    test('centres a cell inside its own column', () {
      const columns = [
        ReceiptColumn('a', width: 5, align: ReceiptAlign.center),
        ReceiptColumn('b', width: 5, align: ReceiptAlign.center),
      ];
      expect(layoutColumns(columns, 11), ['  a     b']);
    });

    test('never writes past the paper or keeps trailing spaces', () {
      const columns = [
        ReceiptColumn('quantity', width: 4),
        ReceiptColumn('An article with quite a long name', align: _right),
        ReceiptColumn('1234567.89', width: 6, align: _right),
      ];
      for (var width = 14; width <= 48; width++) {
        for (final line in layoutColumns(columns, width)) {
          expect(line.length, lessThanOrEqualTo(width));
          expect(line, isNot(endsWith(' ')));
        }
      }
    });

    test('replaces control characters in a cell', () {
      const columns = [ReceiptColumn('a\x1Bb', width: 4), ReceiptColumn('c')];
      expect(layoutColumns(columns, 10), ['a b  c']);
    });
  });

  group('Receipt.columns', () {
    test('lines up rows that use the same widths', () {
      List<ReceiptColumn> line(String quantity, String name, String amount) => [
        ReceiptColumn(quantity, width: 3, align: _right),
        ReceiptColumn(name),
        ReceiptColumn(amount, width: 7, align: _right),
      ];
      final receipt = Receipt(width: 24)
        ..columns(line('Qty', 'Article', 'EUR'), bold: true)
        ..columns(line('2', 'Flat white', '7.00'))
        ..columns(line('10', 'Espresso', '25.00'));

      expect(receipt.toLines(), [
        'Qty Article          EUR',
        '  2 Flat white      7.00',
        ' 10 Espresso       25.00',
      ]);
    });

    test('prints a bold row between the bold commands', () {
      final receipt = Receipt(width: 8)
        ..columns(const [
          ReceiptColumn('a'),
          ReceiptColumn('b', width: 1),
        ], bold: true);

      expect(receipt.toEscPos(), [
        0x1B, 0x40, // reset
        0x1B, 0x45, 1, // bold on
        0x61, 0x20, 0x20, 0x20, 0x20, 0x20, 0x20, 0x62, 0x0A,
        0x1B, 0x45, 0, // bold off
      ]);
    });

    test('throws at the call when the columns do not fit', () {
      final receipt = Receipt(width: 8);
      expect(
        () => receipt.columns(const [
          ReceiptColumn('a', width: 5),
          ReceiptColumn('b', width: 5),
        ]),
        throwsArgumentError,
      );
      expect(receipt.toLines(), isEmpty);
    });
  });
}
