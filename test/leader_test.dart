import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/layout.dart';
import 'package:test/test.dart';

const _reset = [0x1B, 0x40];

void main() {
  group('layoutRow with fill', () {
    test('fills the gap and keeps a space on each side', () {
      expect(layoutRow('Tea', '2.50', 16, fill: '.'), ['Tea ....... 2.50']);
    });

    test('ends at the right edge like a row without a leader', () {
      for (final left in ['T', 'Tea', 'Flat white', 'A very long name']) {
        final plain = layoutRow(left, '2.50', 16);
        final led = layoutRow(left, '2.50', 16, fill: '*');
        expect(led.first.length, 16, reason: left);
        expect(led.first.replaceAll('*', ' '), plain.first, reason: left);
        expect(led.skip(1), plain.skip(1));
      }
    });

    test('needs three columns: a leader and a space on each side', () {
      expect(layoutRow('abcdefghi', '2.50', 16, fill: '.'), [
        'abcdefghi . 2.50',
      ]);
      expect(layoutRow('abcdefghij', '2.50', 16, fill: '.'), [
        'abcdefghij  2.50',
      ]);
      expect(layoutRow('abcdefghijk', '2.50', 16, fill: '.'), [
        'abcdefghijk 2.50',
      ]);
    });

    test('fills the first line only when the left text wraps', () {
      expect(layoutRow('Cheese toastie with pickles', '6.50', 17, fill: '.'), [
        'Cheese ..... 6.50',
        'toastie with',
        'pickles',
      ]);
    });

    test('leaves a row without a right text alone', () {
      expect(layoutRow('Note', '', 12, fill: '.'), ['Note']);
      expect(layoutRow('Note', '  ', 12, fill: '.'), ['Note']);
    });

    test('leaves a row without a left text alone', () {
      expect(layoutRow('', '2.50', 12, fill: '.'), ['        2.50']);
      expect(layoutRow('  ', '2.50', 12, fill: '.'), ['        2.50']);
    });

    test('takes any visible character', () {
      expect(layoutRow('Tea', '2.50', 12, fill: '-'), ['Tea --- 2.50']);
      expect(layoutRow('Tea', '2.50', 12, fill: '·'), ['Tea ··· 2.50']);
      expect(layoutRow('Tea', '2.50', 12, fill: '_'), ['Tea ___ 2.50']);
    });

    test('throws unless the character is one visible character', () {
      for (final fill in ['', ' ', '..', '\n', '\t', '\x1B', '😀']) {
        expect(
          () => layoutRow('Tea', '2.50', 12, fill: fill),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'fill')),
          reason: '"$fill"',
        );
      }
    });

    test('checks the character even when the row has no room for it', () {
      expect(
        () => layoutRow('abcdefghij', '2.50', 16, fill: '..'),
        throwsArgumentError,
      );
      expect(() => layoutRow('Note', '', 12, fill: ''), throwsArgumentError);
    });

    test('still throws when the right text leaves no room', () {
      expect(
        () => layoutRow('Tea', '12345678901', 12, fill: '.'),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'right')),
      );
    });

    test('without fill a row is laid out as before', () {
      expect(layoutRow('Tea', '2.50', 12), ['Tea     2.50']);
      expect(layoutRow('Tea', '2.50', 12, fill: null), ['Tea     2.50']);
    });
  });

  group('Receipt.row with fill', () {
    test('shows the leader in text output, at the width of the paper', () {
      final receipt = Receipt(width: 24)
        ..row('2 x Flat white', '7.00', fill: '.')
        ..row('TOTAL', '13.50');
      expect(receipt.toLines(), [
        '2 x Flat white .... 7.00',
        'TOTAL              13.50',
      ]);
    });

    test('sends the leader as text, with no command of its own', () {
      final receipt = Receipt(width: 12)..row('Tea', '2.50', fill: '.');
      expect(receipt.toEscPos(), [
        ..._reset,
        ...'Tea ... 2.50'.codeUnits, 0x0A, //
      ]);
    });

    test('lays a wide row out on half the columns', () {
      final receipt = Receipt(width: 24)
        ..row('SUM', '13.50', fill: '.', size: ReceiptSize.wide);
      // Twelve characters of double width; text output spreads them.
      expect(receipt.toLines(), ['S U M   . .   1 3 . 5 0']);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x1D, 0x21, 0x10, //
        ...'SUM .. 13.50'.codeUnits, 0x0A, //
        0x1D, 0x21, 0x00, //
      ]);
    });

    test('underlines the leader with the row', () {
      final receipt = Receipt(width: 12)
        ..row('Tea', '2.50', fill: '.', underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x1B, 0x2D, 1, ...'Tea ... 2.50'.codeUnits, 0x1B, 0x2D, 0, 0x0A, //
      ]);
    });

    test('prints a leader the code page does not have as ?', () {
      final receipt = Receipt(width: 12)..row('Tea', '2.50', fill: '→');
      expect(receipt.missing(ReceiptCharset.windows1252), {'→'});
      expect(receipt.toEscPos(), [
        ..._reset,
        ...'Tea ??? 2.50'.codeUnits, 0x0A, //
      ]);
    });

    test('encodes a middle dot in the code page', () {
      final receipt = Receipt(width: 12)..row('Tea', '2.50', fill: '·');
      expect(receipt.missing(ReceiptCharset.windows1252), isEmpty);
      expect(receipt.toEscPos(), [
        ..._reset,
        ...'Tea '.codeUnits, 0xB7, 0xB7, 0xB7, ...' 2.50'.codeUnits, 0x0A, //
      ]);
    });

    test('names a middle dot on PC852, the one code page without it', () {
      final receipt = Receipt(width: 12)..row('Tea', '2.50', fill: '·');
      expect(
        [
          for (final charset in ReceiptCharset.values)
            if (receipt.missing(charset).isNotEmpty) charset,
        ],
        [ReceiptCharset.pc852],
      );
      final dots = Receipt(width: 12)..row('Tea', '2.50', fill: '.');
      for (final charset in ReceiptCharset.values) {
        expect(dots.missing(charset), isEmpty, reason: charset.name);
      }
    });

    test('throws when the row is added, not at the printer', () {
      final receipt = Receipt();
      expect(() => receipt.row('Tea', '2.50', fill: '..'), throwsArgumentError);
      expect(receipt.toLines(), isEmpty);
    });
  });
}
