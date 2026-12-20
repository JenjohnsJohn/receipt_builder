import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

void main() {
  test('a whole receipt as text', () {
    final receipt = Receipt(width: 24)
      ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
      ..rule()
      ..row('2 x Flat white', '7.00')
      ..row('1 x Cheese toastie with pickles', '6.50')
      ..rule('=')
      ..row('TOTAL', '13.50', bold: true)
      ..feed(2)
      ..text('Thank you!', align: ReceiptAlign.right)
      ..cut();

    expect(receipt.toLines(), [
      '      CORNER CAFE',
      '------------------------',
      '2 x Flat white      7.00',
      '1 x Cheese toastie  6.50',
      'with pickles',
      '========================',
      'TOTAL              13.50',
      '',
      '',
      '              Thank you!',
    ]);
    expect(receipt.toText(), endsWith('Thank you!\n'));
    expect('\n'.allMatches(receipt.toText()), hasLength(10));
  });

  test('an empty receipt is empty text', () {
    expect(Receipt().toText(), '');
    expect(Receipt().width, 32);
  });

  group('toEscPos', () {
    test('starts with a reset and ends every line with a line feed', () {
      final receipt = Receipt(width: 8)..text('Tea');
      expect(receipt.toEscPos(), [0x1B, 0x40, 0x54, 0x65, 0x61, 0x0A]);
    });

    test('selects the code page when asked to', () {
      final receipt = Receipt(width: 8)..text('5 €');
      expect(receipt.toEscPos(codePage: 16), [
        0x1B, 0x40, 0x1B, 0x74, 16, 0x35, 0x20, 0x80, 0x0A, //
      ]);
      expect(() => receipt.toEscPos(codePage: 256), throwsRangeError);
    });

    test('switches bold on for the lines of one item only', () {
      final receipt = Receipt(width: 8)
        ..text('ab cd ef gh', bold: true)
        ..text('x');
      expect(receipt.toEscPos(), [
        0x1B, 0x40, //
        0x1B, 0x45, 1, //
        ...'ab cd ef'.codeUnits, 0x0A, //
        ...'gh'.codeUnits, 0x0A, //
        0x1B, 0x45, 0, //
        0x78, 0x0A, //
      ]);
    });

    test('feeds and cuts with printer commands', () {
      final receipt = Receipt(width: 8)
        ..feed(3)
        ..cut()
        ..cut(partial: true);
      expect(receipt.toEscPos(), [
        0x1B, 0x40, //
        0x1B, 0x64, 3, //
        0x1D, 0x56, 65, 0, //
        0x1D, 0x56, 66, 0, //
      ]);
    });

    test('text from outside cannot carry a printer command', () {
      // ESC @ would reset the printer, GS V would cut the paper.
      final receipt = Receipt(width: 16)..row('Tea\x1B@\x1DV\x00', '2.50');
      final bytes = receipt.toEscPos().sublist(2);
      expect(bytes, isNot(contains(0x1B)));
      expect(bytes, isNot(contains(0x1D)));
      expect(bytes, isNot(contains(0x00)));
      expect(receipt.toLines(), ['Tea @ V     2.50']);
    });
  });

  group('arguments', () {
    test('a receipt needs at least 8 columns', () {
      expect(() => Receipt(width: 7), throwsArgumentError);
      expect(Receipt(width: 8).width, 8);
    });

    test('a rule is made of one visible character', () {
      final receipt = Receipt(width: 8)..rule('*');
      expect(receipt.toLines(), ['********']);
      for (final character in ['', '--', ' ', '\n', '\x1B']) {
        expect(() => receipt.rule(character), throwsArgumentError);
      }
    });

    test('a feed is 1 to 255 lines', () {
      final receipt = Receipt();
      expect(() => receipt.feed(0), throwsRangeError);
      expect(() => receipt.feed(256), throwsRangeError);
      receipt.feed(255);
      expect(receipt.toLines(), hasLength(255));
    });

    test('a row that cannot fit throws when it is added', () {
      final receipt = Receipt(width: 8);
      expect(() => receipt.row('Tea', '12345678'), throwsArgumentError);
      expect(receipt.toLines(), isEmpty);
    });
  });
}
