import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

void main() {
  group('ReceiptCharset.epsonTable', () {
    test('is the number of the table in Epson\'s reference for ESC t', () {
      expect(ReceiptCharset.pc857.epsonTable, 13);
      expect(ReceiptCharset.pc737.epsonTable, 14);
      expect(ReceiptCharset.windows1252.epsonTable, 16);
      expect(ReceiptCharset.pc866.epsonTable, 17);
      expect(ReceiptCharset.pc852.epsonTable, 18);
      expect(ReceiptCharset.pc858.epsonTable, 19);
      expect(ReceiptCharset.pc775.epsonTable, 33);
    });

    test('every code page has a number of its own', () {
      final tables = {
        for (final charset in ReceiptCharset.values) charset.epsonTable,
      };
      expect(tables, hasLength(ReceiptCharset.values.length));
    });

    test('every number is one toEscPos takes as codePage', () {
      final receipt = Receipt()..text('Tea');
      for (final charset in ReceiptCharset.values) {
        expect(
          () =>
              receipt.toEscPos(charset: charset, codePage: charset.epsonTable),
          returnsNormally,
          reason: charset.name,
        );
      }
    });

    test('can be used in a constant', () {
      const table = ReceiptCharset.pc852;
      expect(table.epsonTable, 18);
    });
  });

  group('toEscPos with the table of its code page', () {
    const esc = 0x1B;

    test('selects the table right after the reset', () {
      final receipt = Receipt()..text('Tea');
      for (final charset in ReceiptCharset.values) {
        final bytes = receipt.toEscPos(
          charset: charset,
          codePage: charset.epsonTable,
        );
        expect(bytes.sublist(0, 5), [
          esc,
          0x40,
          esc,
          0x74,
          charset.epsonTable,
        ], reason: charset.name);
      }
    });

    test('has the bytes the number written out gives', () {
      final receipt = Receipt(width: 32)
        ..row('Pączek z różą', '4,50')
        ..row('Żurek', '18,00')
        ..rule('─')
        ..row('RAZEM PLN', '22,50', bold: true);
      const charset = ReceiptCharset.pc852;
      expect(
        receipt.toEscPos(charset: charset, codePage: charset.epsonTable),
        receipt.toEscPos(charset: ReceiptCharset.pc852, codePage: 18),
      );
    });

    test('the charset alone still selects no table', () {
      final receipt = Receipt()..text('Tea');
      for (final charset in ReceiptCharset.values) {
        final bytes = receipt.toEscPos(charset: charset);
        expect(bytes.sublist(0, 2), [esc, 0x40], reason: charset.name);
        expect(bytes[2], isNot(esc), reason: charset.name);
      }
    });

    test('the table of one code page can still be sent with another', () {
      // Allowed on purpose: a printer of another family has its own numbers.
      final bytes = (Receipt()..text('Tea')).toEscPos(
        charset: ReceiptCharset.pc858,
        codePage: ReceiptCharset.pc852.epsonTable,
      );
      expect(bytes.sublist(2, 5), [esc, 0x74, 18]);
    });
  });
}
