import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/layout.dart';
import 'package:test/test.dart';

/// One letter for each of the thirteen combining marks the package puts
/// together, and two more from the Greek and the Cyrillic letters: the
/// letter, and the same letter as its base letter and its mark.
const _pairs = {
  'è': 'e\u0300',
  'é': 'e\u0301',
  'ê': 'e\u0302',
  'ñ': 'n\u0303',
  'ā': 'a\u0304',
  'ğ': 'g\u0306',
  'ż': 'z\u0307',
  'ö': 'o\u0308',
  'å': 'a\u030A',
  'ő': 'o\u030B',
  'č': 'c\u030C',
  'ş': 's\u0327',
  'ę': 'e\u0328',
  'ώ': 'ω\u0301',
  'й': 'и\u0306',
};

/// What is not one visible character, written as two code units or more.
const _notOne = [
  'q\u0301', // a pair that is no letter of a code page
  'e\u0301\u0301', // a letter and two marks
  'e\u0301e\u0301', // two letters
  'e\u0301-',
  '-\u0301',
  '\u0301e',
];

void main() {
  group('oneCharacter', () {
    test('gives a character back as it is', () {
      for (final character in ['-', '.', '*', '·', '─', 'é', 'Ż']) {
        expect(oneCharacter(character, 'fill'), character);
      }
    });

    test('gives the letter for a letter and its mark', () {
      _pairs.forEach((letter, pair) {
        expect(pair, hasLength(2));
        expect(oneCharacter(pair, 'fill'), letter, reason: letter);
      });
    });

    test('throws under the name it is given', () {
      for (final name in ['fill', 'character']) {
        for (final value in ['', ' ', '--', '\n', '\r\n', '\t', '\x1B', '😀']) {
          expect(
            () => oneCharacter(value, name),
            throwsA(
              isA<ArgumentError>()
                  .having((e) => e.name, 'name', name)
                  .having((e) => e.invalidValue, 'value', value),
            ),
            reason: '"$value"',
          );
        }
      }
    });

    test('throws for two characters that make no letter', () {
      for (final value in _notOne) {
        expect(
          () => oneCharacter(value, 'fill'),
          throwsA(
            isA<ArgumentError>().having((e) => e.invalidValue, 'value', value),
          ),
          reason: value.runes.map((r) => r.toRadixString(16)).join(' '),
        );
      }
    });

    test('a mark alone is one character, as before', () {
      expect(oneCharacter('\u0301', 'fill'), '\u0301');
    });
  });

  group('a fill typed as a letter and its mark', () {
    test('fills a line like the letter', () {
      _pairs.forEach((letter, pair) {
        for (final align in ReceiptAlign.values) {
          for (var width = 3; width <= 20; width++) {
            final filled = fillLine('VAT', width, align, pair);
            final reason = '$letter, $align, $width columns';
            expect(
              filled,
              fillLine('VAT', width, align, letter),
              reason: reason,
            );
            expect(filled.length, lessThanOrEqualTo(width), reason: reason);
          }
        }
      });
    });

    test('fills every column once', () {
      expect(fillLine('VAT', 9, ReceiptAlign.center, 'e\u0301'), 'éé VAT éé');
      expect(fillLine('VAT', 9, ReceiptAlign.left, 'e\u0301'), 'VAT ééééé');
      expect(fillLine('VAT', 9, ReceiptAlign.right, 'e\u0301'), 'ééééé VAT');
    });

    test('leads from an article to its price like the letter', () {
      expect(layoutRow('Tea', '2.50', 12, fill: 'o\u0308'), ['Tea ööö 2.50']);
      _pairs.forEach((letter, pair) {
        for (var width = 9; width <= 24; width++) {
          final row = layoutRow('Tea with milk', '2.50', width, fill: pair);
          expect(
            row,
            layoutRow('Tea with milk', '2.50', width, fill: letter),
            reason: '$letter, $width columns',
          );
          expect(row.first.length, lessThanOrEqualTo(width));
        }
      });
    });

    test('is refused by a line and a row when it makes no letter', () {
      for (final fill in _notOne) {
        final named = throwsA(
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'fill')
              .having((e) => e.invalidValue, 'value', fill),
        );
        expect(() => fillLine('VAT', 9, ReceiptAlign.center, fill), named);
        expect(() => layoutRow('Tea', '2.50', 12, fill: fill), named);
      }
    });
  });

  group('Receipt', () {
    test('a rule of a letter and its mark is a rule of the letter', () {
      _pairs.forEach((letter, pair) {
        final typed = Receipt(width: 12)..rule(pair);
        final whole = Receipt(width: 12)..rule(letter);
        expect(typed.toLines(), [letter * 12], reason: letter);
        for (final charset in ReceiptCharset.values) {
          expect(
            typed.toEscPos(charset: charset),
            whole.toEscPos(charset: charset),
            reason: '$letter, $charset',
          );
          expect(typed.missing(charset), whole.missing(charset));
        }
      });
    });

    test('such a rule is one byte for every column', () {
      final receipt = Receipt(width: 12)..rule('e\u0301');
      final bytes = receipt.toEscPos(charset: ReceiptCharset.windows1252);
      expect(bytes.where((byte) => byte == 0xE9), hasLength(12));
      expect(bytes, isNot(contains(0x3F)));
      expect(receipt.missing(ReceiptCharset.windows1252), isEmpty);
    });

    test('a rule that makes no letter is refused and adds nothing', () {
      final receipt = Receipt(width: 12);
      for (final character in _notOne) {
        expect(
          () => receipt.rule(character),
          throwsA(
            isA<ArgumentError>()
                .having((e) => e.name, 'name', 'character')
                .having((e) => e.invalidValue, 'value', character),
          ),
        );
      }
      expect(receipt.toLines(), isEmpty);
    });

    test('text and row take the fill like the letter', () {
      Receipt build(String fill) => Receipt(width: 24)
        ..text('CAFÉ', align: ReceiptAlign.center, fill: fill, bold: true)
        ..text('a note', fill: fill, indent: 2)
        ..row('2 x Flat white', '7.00', fill: fill)
        ..row('Tea', '2.50', fill: fill, size: ReceiptSize.wide);
      _pairs.forEach((letter, pair) {
        final typed = build(pair);
        final whole = build(letter);
        expect(typed.toLines(), whole.toLines(), reason: letter);
        expect(typed.toEscPos(), whole.toEscPos(), reason: letter);
      });
      expect(build('e\u0301').toLines().first, 'ééééééééé CAFÉ ééééééééé');
    });

    test('a fill that makes no letter is refused and adds nothing', () {
      final receipt = Receipt(width: 24);
      for (final fill in _notOne) {
        expect(() => receipt.text('CAFÉ', fill: fill), throwsArgumentError);
        expect(
          () => receipt.row('Tea', '2.50', fill: fill),
          throwsArgumentError,
        );
      }
      expect(receipt.toLines(), isEmpty);
    });
  });
}
