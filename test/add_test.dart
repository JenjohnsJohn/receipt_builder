import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

Receipt _header() => Receipt(width: 16)
  ..text('CAFE', align: ReceiptAlign.center, bold: true)
  ..rule();

void main() {
  group('add', () {
    test('puts the lines of the other receipt where it is called', () {
      final receipt = Receipt(width: 16)
        ..text('Table 4')
        ..add(_header())
        ..row('Tea', '2.50');

      expect(receipt.toLines(), [
        'Table 4',
        '      CAFE',
        '----------------',
        'Tea         2.50',
      ]);
    });

    test('gives the bytes of one receipt built with the same calls', () {
      final image = ReceiptImage.fromRows(['#.#.#.#.', '.#.#.#.#']);
      void head(Receipt r) => r
        ..openDrawer()
        ..image(image)
        ..text('CAFE', align: ReceiptAlign.center, size: ReceiptSize.large)
        ..text('Receipt', underline: true)
        ..rule('=');
      void foot(Receipt r) => r
        ..columns([ReceiptColumn('a'), ReceiptColumn('b')], inverted: true)
        ..qrCode('https://example.com/r/1')
        ..barcode('12345678', type: ReceiptBarcode.code128C)
        ..feed(3)
        ..cut(partial: true);

      final header = Receipt(width: 16);
      head(header);
      final footer = Receipt(width: 16);
      foot(footer);
      final added = Receipt(width: 16)
        ..add(header)
        ..row('Tea', '2.50', fill: '.', bold: true)
        ..add(footer);

      final whole = Receipt(width: 16);
      head(whole);
      whole.row('Tea', '2.50', fill: '.', bold: true);
      foot(whole);

      expect(added.toEscPos(), whole.toEscPos());
      expect(added.toEscPos(codePage: 19, charset: ReceiptCharset.pc858), [
        ...whole.toEscPos(codePage: 19, charset: ReceiptCharset.pc858),
      ]);
      expect(added.toText(), whole.toText());
    });

    test('brings no reset of its own', () {
      final receipt = Receipt(width: 8)
        ..text('a')
        ..add(Receipt(width: 8)..text('b'));

      expect(receipt.toEscPos(), [0x1B, 0x40, 0x61, 0x0A, 0x62, 0x0A]);
    });

    test('takes the other receipt as it is at the call', () {
      final header = _header();
      final receipt = Receipt(width: 16)..add(header);
      header.text('added later');

      expect(receipt.toLines(), ['      CAFE', '----------------']);
      expect(header.toLines(), hasLength(3));
    });

    test('leaves the other receipt as it was', () {
      final header = _header();
      final before = header.toEscPos();
      final receipt = Receipt(width: 16)
        ..add(header)
        ..text('more');

      expect(header.toEscPos(), before);
      expect(receipt.toLines(), hasLength(3));
    });

    test('one header goes into any number of receipts', () {
      final header = _header();
      final first = Receipt(width: 16)
        ..add(header)
        ..row('Tea', '2.50');
      final second = Receipt(width: 16)
        ..add(header)
        ..row('Cake', '4.00')
        ..add(header);

      expect(first.toLines(), [
        '      CAFE',
        '----------------',
        'Tea         2.50',
      ]);
      expect(second.toLines(), [
        '      CAFE',
        '----------------',
        'Cake        4.00',
        '      CAFE',
        '----------------',
      ]);
    });

    test('a receipt added to itself is there twice', () {
      final receipt = Receipt(width: 8)
        ..text('a')
        ..feed();
      receipt.add(receipt);

      expect(receipt.toLines(), ['a', '', 'a', '']);
      receipt.add(receipt);
      expect(receipt.toLines(), hasLength(8));
    });

    test('an empty receipt adds nothing', () {
      final receipt = Receipt(width: 8)..text('a');
      final before = receipt.toEscPos();
      receipt.add(Receipt(width: 8));

      expect(receipt.toEscPos(), before);
      expect((Receipt(width: 8)..add(Receipt(width: 8))).toText(), '');
    });

    test('added text is checked by missing', () {
      final receipt = Receipt(width: 16)
        ..text('Tea')
        ..add(Receipt(width: 16)..text('Żurek'));

      expect(receipt.missing(ReceiptCharset.windows1252), {'Ż'});
      expect(receipt.missing(ReceiptCharset.pc852), isEmpty);
    });

    test('a receipt of another width throws and adds nothing', () {
      final receipt = Receipt(width: 32)..text('a');

      for (final width in [16, 31, 33, 48]) {
        expect(
          () => receipt.add(Receipt(width: width)..text('b')),
          throwsA(
            isA<ArgumentError>()
                .having((e) => e.name, 'name', 'other.width')
                .having((e) => e.invalidValue, 'invalidValue', width)
                .having((e) => '${e.message}', 'message', contains('32')),
          ),
          reason: '$width',
        );
      }
      expect(() => receipt.add(Receipt(width: 16)), throwsArgumentError);
      expect(receipt.toLines(), ['a']);
    });

    test('wide lines keep the width they were laid out on', () {
      final total = Receipt(width: 16)
        ..row('SUM', '2.50', size: ReceiptSize.wide);
      final receipt = Receipt(width: 16)..add(total);

      expect(receipt.toLines(), ['S U M   2 . 5 0']);
      expect(receipt.toLines(), total.toLines());
    });
  });
}
