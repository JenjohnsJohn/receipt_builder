import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

const _esc = 0x1B;
const _gs = 0x1D;
const _reset = [_esc, 0x40];
const _underlineOn = [_esc, 0x2D, 1];
const _underlineOff = [_esc, 0x2D, 0];
const _invertedOn = [_gs, 0x42, 1];
const _invertedOff = [_gs, 0x42, 0];

void main() {
  group('underline', () {
    test('is switched on and off around every line', () {
      final receipt = Receipt(width: 8)
        ..text('ab cd ef gh', underline: true)
        ..text('x');
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._underlineOn, ...'ab cd ef'.codeUnits, ..._underlineOff, 0x0A, //
        ..._underlineOn, ...'gh'.codeUnits, ..._underlineOff, 0x0A, //
        ...'x'.codeUnits, 0x0A, //
      ]);
    });

    test('starts after the spaces that centre a line', () {
      final receipt = Receipt(width: 8)
        ..text('Tea', align: ReceiptAlign.center, underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        ...'  '.codeUnits, //
        ..._underlineOn, ...'Tea'.codeUnits, ..._underlineOff, 0x0A, //
      ]);
    });

    test('starts after the spaces that move a line to the right', () {
      final receipt = Receipt(width: 8)
        ..text('Tea', align: ReceiptAlign.right, underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        ...'     '.codeUnits, //
        ..._underlineOn, ...'Tea'.codeUnits, ..._underlineOff, 0x0A, //
      ]);
    });

    test('runs through the gap of a row, and under the wrapped lines', () {
      final receipt = Receipt(width: 12)
        ..row('Flat white', '7.00', underline: true);
      expect(receipt.toLines(), ['Flat    7.00', 'white']);
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._underlineOn, ...'Flat    7.00'.codeUnits, ..._underlineOff, 0x0A, //
        ..._underlineOn, ...'white'.codeUnits, ..._underlineOff, 0x0A, //
      ]);
    });

    test('runs from the first to the last cell of a table row', () {
      final receipt = Receipt(width: 12)
        ..columns([
          ReceiptColumn('Qty', width: 4, align: ReceiptAlign.right),
          ReceiptColumn('EUR', align: ReceiptAlign.right),
        ], underline: true);
      expect(receipt.toLines(), [' Qty     EUR']);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x20, //
        ..._underlineOn, ...'Qty     EUR'.codeUnits, ..._underlineOff, 0x0A, //
      ]);
    });

    test('sends no command for a line without text', () {
      final receipt = Receipt(width: 8)..text('a\n\nb', underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._underlineOn, 0x61, ..._underlineOff, 0x0A, //
        0x0A, //
        ..._underlineOn, 0x62, ..._underlineOff, 0x0A, //
      ]);
    });

    test('sits inside bold and the size', () {
      final receipt = Receipt(width: 8)
        ..text(
          'No 7',
          align: ReceiptAlign.right,
          bold: true,
          size: ReceiptSize.large,
          underline: true,
        );
      expect(receipt.toEscPos(), [
        ..._reset,
        _esc, 0x45, 1, //
        _gs, 0x21, 0x11, //
        ..._underlineOn, ...'No 7'.codeUnits, ..._underlineOff, 0x0A, //
        _gs, 0x21, 0, //
        _esc, 0x45, 0, //
      ]);
    });

    test('encodes the text in the code page', () {
      final receipt = Receipt(width: 8)
        ..text('5 €', align: ReceiptAlign.right, underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        ...'     '.codeUnits, //
        ..._underlineOn, 0x35, 0x20, 0x80, ..._underlineOff, 0x0A, //
      ]);
    });
  });

  group('inverted', () {
    test('fills every line up to the edge of the paper', () {
      final receipt = Receipt(width: 8)
        ..text('ab cd ef gh', inverted: true)
        ..text('x');
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._invertedOn,
        ...'ab cd ef'.codeUnits, 0x0A, //
        ...'gh      '.codeUnits, 0x0A, //
        ..._invertedOff,
        ...'x'.codeUnits, 0x0A, //
      ]);
    });

    test('keeps a centred line in its place', () {
      final receipt = Receipt(width: 9)
        ..text('PAID', align: ReceiptAlign.center, inverted: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._invertedOn, ...'  PAID   '.codeUnits, 0x0A, ..._invertedOff, //
      ]);
    });

    test('a wide line is filled up to half the columns', () {
      final receipt = Receipt(width: 9)
        ..text('No', size: ReceiptSize.wide, inverted: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        _gs, 0x21, 0x10, //
        ..._invertedOn, ...'No  '.codeUnits, 0x0A, ..._invertedOff, //
        _gs, 0x21, 0, //
      ]);
    });

    test('a row and its wrapped lines are bars of the same width', () {
      final receipt = Receipt(width: 12)
        ..row('Flat white', '7.00', bold: true, inverted: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        _esc, 0x45, 1, //
        ..._invertedOn,
        ...'Flat    7.00'.codeUnits, 0x0A, //
        ...'white       '.codeUnits, 0x0A, //
        ..._invertedOff,
        _esc, 0x45, 0, //
      ]);
    });

    test('a table row is filled behind its last cell', () {
      final receipt = Receipt(width: 12)
        ..columns([
          ReceiptColumn('Qty', width: 4),
          ReceiptColumn('Article'),
        ], inverted: true)
        ..columns([ReceiptColumn('2', width: 4), ReceiptColumn('Tea')]);
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._invertedOn, ...'Qty  Article'.codeUnits, 0x0A, ..._invertedOff, //
        ...'2    Tea'.codeUnits, 0x0A, //
      ]);
    });

    test('a line without text is a bar as well', () {
      final receipt = Receipt(width: 8)..text('', inverted: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._invertedOn, ...'        '.codeUnits, 0x0A, ..._invertedOff, //
      ]);
    });
  });

  test('text output is the same with and without a style', () {
    Receipt build({bool underline = false, bool inverted = false}) =>
        Receipt(width: 16)
          ..text(
            'CORNER CAFE',
            align: ReceiptAlign.center,
            underline: underline,
            inverted: inverted,
          )
          ..row('Tea', '2.50', underline: underline, inverted: inverted)
          ..columns(
            [ReceiptColumn('a'), ReceiptColumn('b')],
            underline: underline,
            inverted: inverted,
          );
    final plain = build().toLines();
    expect(build(underline: true).toLines(), plain);
    expect(build(inverted: true).toLines(), plain);
    // No line gains spaces at its end.
    expect(plain, everyElement(isNot(endsWith(' '))));
  });

  test('underline and inverted together throw where the line is added', () {
    final receipt = Receipt(width: 16);
    expect(
      () => receipt.text('a', underline: true, inverted: true),
      throwsArgumentError,
    );
    expect(
      () => receipt.row('a', 'b', underline: true, inverted: true),
      throwsArgumentError,
    );
    expect(
      () => receipt.columns(
        [ReceiptColumn('a')],
        underline: true,
        inverted: true,
      ),
      throwsArgumentError,
    );
    expect(receipt.toLines(), isEmpty);
  });

  test('a style does not change what is missing from a code page', () {
    final receipt = Receipt(width: 16)
      ..text('Żubr', underline: true)
      ..text('Łódź', inverted: true);
    expect(receipt.missing(ReceiptCharset.windows1252), ['Ż', 'Ł', 'ź']);
  });

  test('a style is not left on for the next job', () {
    final receipt = Receipt(width: 8)
      ..text('a', underline: true)
      ..text('b', inverted: true)
      ..text('c');
    final bytes = receipt.toEscPos();
    expect(bytes.sublist(bytes.length - 2), [0x63, 0x0A]);
    int count(List<int> command) {
      var found = 0;
      for (var i = 0; i + 3 <= bytes.length; i++) {
        if (bytes[i] == command[0] &&
            bytes[i + 1] == command[1] &&
            bytes[i + 2] == command[2]) {
          found++;
        }
      }
      return found;
    }

    expect(count(_underlineOn), count(_underlineOff));
    expect(count(_invertedOn), count(_invertedOff));
  });
}
