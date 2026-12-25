import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/layout.dart';
import 'package:test/test.dart';

const _reset = [0x1B, 0x40];

void main() {
  group('fillLine', () {
    test('fills both sides of a centred line', () {
      expect(
        fillLine('ITEMS', 19, ReceiptAlign.center, '-'),
        '------ ITEMS ------',
      );
    });

    test('fills to the right edge after a line at the left', () {
      expect(fillLine('ITEMS', 16, ReceiptAlign.left, '-'), 'ITEMS ----------');
    });

    test('fills from the left edge to a line at the right', () {
      expect(
        fillLine('ITEMS', 16, ReceiptAlign.right, '-'),
        '---------- ITEMS',
      );
    });

    test('an odd spare column of a centred line is on the right', () {
      expect(
        fillLine('ITEMS', 16, ReceiptAlign.center, '*'),
        '**** ITEMS *****',
      );
    });

    test('the text stands where it stands without a fill', () {
      for (final align in ReceiptAlign.values) {
        for (var width = 1; width <= 24; width++) {
          for (final line in ['a', 'ab', 'Items', 'VAT 19 %', 'two words']) {
            final filled = fillLine(line, width, align, '#');
            final plain = alignLine(line, width, align);
            final reason = '$align, $width columns, "$line"';
            expect(
              filled.replaceAll('#', ' ').trimRight(),
              plain,
              reason: reason,
            );
            expect(
              filled.length,
              lessThanOrEqualTo(width > line.length ? width : line.length),
              reason: reason,
            );
          }
        }
      }
    });

    test(
      'ends at the right edge when the side after the text has two columns',
      () {
        for (final align in [ReceiptAlign.left, ReceiptAlign.center]) {
          for (var width = 9; width <= 24; width++) {
            final filled = fillLine('Items', width, align, '#');
            expect(filled.length, width, reason: '$align, $width columns');
            expect(filled.endsWith(' #') || filled.endsWith('##'), isTrue);
          }
        }
      },
    );

    test('a space stays between the text and the fill on each side', () {
      for (final align in ReceiptAlign.values) {
        for (var width = 6; width <= 24; width++) {
          final filled = fillLine('Items', width, align, '#');
          expect(filled, isNot(contains('#I')), reason: '$align, $width');
          expect(filled, isNot(contains('s#')), reason: '$align, $width');
        }
      }
    });

    test('a side needs two columns: a space and a character', () {
      expect(fillLine('abcd', 6, ReceiptAlign.left, '-'), 'abcd -');
      expect(fillLine('abcd', 5, ReceiptAlign.left, '-'), 'abcd');
      expect(fillLine('abcd', 6, ReceiptAlign.right, '-'), '- abcd');
      expect(fillLine('abcd', 5, ReceiptAlign.right, '-'), ' abcd');
      // Three spare columns, centred: one in front, two behind.
      expect(fillLine('abcd', 7, ReceiptAlign.center, '-'), ' abcd -');
      expect(fillLine('abcd', 8, ReceiptAlign.center, '-'), '- abcd -');
      expect(fillLine('abcd', 6, ReceiptAlign.center, '-'), ' abcd');
    });

    test('a line that takes the whole width is left alone', () {
      for (final align in ReceiptAlign.values) {
        expect(fillLine('abcdef', 6, align, '-'), 'abcdef');
        expect(fillLine('abcdefgh', 6, align, '-'), 'abcdefgh');
      }
    });

    test('an empty line stays empty', () {
      for (final align in ReceiptAlign.values) {
        expect(fillLine('', 16, align, '-'), '');
      }
    });

    test('takes any visible character', () {
      expect(fillLine('VAT', 9, ReceiptAlign.center, '='), '== VAT ==');
      expect(fillLine('VAT', 9, ReceiptAlign.center, '·'), '·· VAT ··');
      expect(fillLine('VAT', 9, ReceiptAlign.center, '─'), '── VAT ──');
    });

    test('throws unless the character is one visible character', () {
      for (final fill in ['', ' ', '--', '\n', '\t', '\x1B', '😀']) {
        expect(
          () => fillLine('VAT', 9, ReceiptAlign.center, fill),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'fill')),
          reason: '"$fill"',
        );
      }
    });

    test('throws for a wrong character also when nothing would be filled', () {
      expect(
        () => fillLine('', 9, ReceiptAlign.left, '--'),
        throwsArgumentError,
      );
      expect(
        () => fillLine('abcdefghi', 9, ReceiptAlign.left, ''),
        throwsArgumentError,
      );
    });
  });

  group('Receipt.text with fill', () {
    test('puts a heading inside a line across the paper', () {
      final receipt = Receipt(width: 32)
        ..text('ITEMS', align: ReceiptAlign.center, fill: '-');
      expect(receipt.toLines(), ['------------ ITEMS -------------']);
      expect(receipt.toLines().single.length, 32);
    });

    test('lines up with a rule of the same character', () {
      final receipt = Receipt(width: 20)
        ..rule('=')
        ..text('VAT', fill: '=')
        ..text('VAT', align: ReceiptAlign.right, fill: '=');
      expect(receipt.toLines(), [
        '====================',
        'VAT ================',
        '================ VAT',
      ]);
    });

    test('without fill the text is laid out as before', () {
      for (final align in ReceiptAlign.values) {
        final plain = Receipt(width: 20)..text('Open daily 8-18', align: align);
        final none = Receipt(width: 20)
          ..text('Open daily 8-18', align: align, fill: null);
        expect(none.toLines(), plain.toLines());
        expect(none.toEscPos(), plain.toEscPos());
      }
    });

    test('fills every line of a wrapped text', () {
      final receipt = Receipt(width: 16)
        ..text(
          'Served by the morning crew',
          align: ReceiptAlign.center,
          fill: '-',
        );
      expect(receipt.toLines(), [' Served by the -', '- morning crew -']);
    });

    test('keeps the words and their order', () {
      const words = 'Thank you for your visit and see you soon';
      for (final align in ReceiptAlign.values) {
        for (var width = 8; width <= 40; width++) {
          final receipt = Receipt(width: width)
            ..text(words, align: align, fill: '#');
          final lines = receipt.toLines();
          expect(
            lines
                .join(' ')
                .replaceAll('#', ' ')
                .split(' ')
                .where((w) => w.isNotEmpty)
                .join(' '),
            words,
            reason: '$align, $width columns',
          );
          for (final line in lines) {
            expect(line.length, lessThanOrEqualTo(width));
          }
        }
      }
    });

    test('an empty line between two paragraphs stays empty', () {
      final receipt = Receipt(width: 12)..text('ONE\n\nTWO', fill: '-');
      expect(receipt.toLines(), ['ONE --------', '', 'TWO --------']);
    });

    test('with an indent the fill starts where the text may start', () {
      final receipt = Receipt(width: 16)
        ..text('Extras', indent: 4, fill: '-')
        ..text('Extras', indent: 4, align: ReceiptAlign.right, fill: '-')
        ..text('Extras', indent: 4, align: ReceiptAlign.center, fill: '-');
      expect(receipt.toLines(), [
        '    Extras -----',
        '    ----- Extras',
        '    -- Extras --',
      ]);
    });

    test(
      'counts characters of the size: a wide heading has half the columns',
      () {
        final receipt = Receipt(width: 32)
          ..text(
            'TOTAL',
            align: ReceiptAlign.center,
            fill: '=',
            size: ReceiptSize.wide,
          );
        // 16 characters, each two columns wide; spread shows them in text.
        expect(receipt.toLines(), ['= = = =   T O T A L   = = = = =']);
        expect(receipt.toEscPos(), [
          ..._reset,
          0x1D,
          0x21,
          0x10,
          ...'==== TOTAL ====='.codeUnits,
          0x0A,
          0x1D,
          0x21,
          0x00,
        ]);
      },
    );

    test('sends the fill to the printer as text, bold with the text', () {
      final receipt = Receipt(width: 12)
        ..text('VAT', align: ReceiptAlign.center, fill: '-', bold: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x1B,
        0x45,
        1,
        ...'--- VAT ----'.codeUnits,
        0x0A,
        0x1B,
        0x45,
        0,
      ]);
    });

    test('an underline runs under the fill too', () {
      final receipt = Receipt(width: 12)
        ..text('VAT', align: ReceiptAlign.center, fill: '-', underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x1B,
        0x2D,
        1,
        ...'--- VAT ----'.codeUnits,
        0x1B,
        0x2D,
        0,
        0x0A,
      ]);
    });

    test('an underline starts at the text when one column is in front', () {
      final receipt = Receipt(width: 8)
        ..text('abcde', align: ReceiptAlign.center, fill: '-', underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x20,
        0x1B,
        0x2D,
        1,
        ...'abcde -'.codeUnits,
        0x1B,
        0x2D,
        0,
        0x0A,
      ]);
    });

    test('an inverted line is still filled to the edge of the paper', () {
      final receipt = Receipt(width: 12)
        ..text('VAT', align: ReceiptAlign.right, fill: '*', inverted: true)
        ..text('abcdefghij', fill: '*', inverted: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x1D,
        0x42,
        1,
        ...'******** VAT'.codeUnits,
        0x0A,
        0x1D,
        0x42,
        0,
        0x1D,
        0x42,
        1,
        ...'abcdefghij *'.codeUnits,
        0x0A,
        0x1D,
        0x42,
        0,
      ]);
    });

    test('missing names a fill character the code page does not have', () {
      final receipt = Receipt(width: 12)..text('VAT', fill: '─');
      expect(receipt.missing(ReceiptCharset.windows1252), {'─'});
      expect(receipt.missing(ReceiptCharset.pc858), isEmpty);
      expect(receipt.toEscPos().sublist(2), [
        ...'VAT '.codeUnits,
        ...List.filled(8, 0x3F),
        0x0A,
      ]);
    });

    test('throws when the text is added, not at the printer', () {
      final receipt = Receipt(width: 12);
      for (final fill in ['', ' ', '--', '\n', '\x1B']) {
        expect(
          () => receipt.text('VAT', fill: fill),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'fill')),
          reason: '"$fill"',
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('a filled heading can be added to another receipt', () {
      final header = Receipt(width: 16)
        ..text('COPY', align: ReceiptAlign.center, fill: '*');
      final receipt = Receipt(width: 16)
        ..add(header)
        ..row('Tea', '2.50');
      expect(receipt.toLines(), ['***** COPY *****', 'Tea         2.50']);
    });
  });
}
