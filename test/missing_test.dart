import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

void main() {
  group('ReceiptCharset.missing', () {
    test('is empty for text the code page has', () {
      expect(
        ReceiptCharset.windows1252.missing('Crème brûlée 6,50 €'),
        isEmpty,
      );
      expect(ReceiptCharset.pc852.missing('Pączek z różą'), isEmpty);
      expect(ReceiptCharset.pc866.missing('Борщ № 1'), isEmpty);
      expect(ReceiptCharset.pc737.missing('Καφές ελληνικός'), isEmpty);
      expect(ReceiptCharset.pc775.missing('Šaltibarščiai'), isEmpty);
      expect(ReceiptCharset.pc857.missing('Közlenmiş patlıcan'), isEmpty);
    });

    test('is empty for empty text', () {
      for (final charset in ReceiptCharset.values) {
        expect(charset.missing(''), isEmpty, reason: charset.name);
      }
    });

    test('names what the code page does not have', () {
      expect(ReceiptCharset.pc852.missing('Żurek 18,00 €'), {'€'});
      expect(ReceiptCharset.windows1252.missing('Żurek'), {'Ż'});
      expect(ReceiptCharset.pc866.missing('Львів'), {'і'});
      expect(ReceiptCharset.pc737.missing('ΐ ΰ ϊ ϋ'), {'ΐ', 'ΰ'});
      expect(ReceiptCharset.pc852.missing('ș ț ş ţ'), {'ș', 'ț'});
      expect(ReceiptCharset.pc857.missing('Çay 45 ₺'), {'₺'});
    });

    test('lists a character once, in the order of first appearance', () {
      final missing = ReceiptCharset.windows1252.missing('ż ó ł ć ż ł');
      expect(missing.toList(), ['ż', 'ł', 'ć']);
    });

    test('a question mark is not missing', () {
      for (final charset in ReceiptCharset.values) {
        expect(
          charset.missing('Anything else?'),
          isEmpty,
          reason: charset.name,
        );
      }
    });

    test('a character outside the basic plane is one character', () {
      expect(ReceiptCharset.pc858.missing('a😀b'), {'😀'});
    });

    test('a combining accent that makes no letter is listed on its own', () {
      expect(ReceiptCharset.windows1252.missing('q\u0301'), {'\u0301'});
    });

    test('a letter and its accent are the letter', () {
      expect(ReceiptCharset.windows1252.missing('e\u0301'), isEmpty);
    });

    test('control characters are listed, as they are encoded as ?', () {
      expect(ReceiptCharset.windows1252.missing('a\x1Bb\n'), {'\x1B', '\n'});
    });

    test('agrees with encode for every character up to U+3000', () {
      final all = String.fromCharCodes([
        for (var code = 0; code < 0x3000; code++) code,
      ]);
      for (final charset in ReceiptCharset.values) {
        final missing = charset.missing(all);
        for (var code = 0; code < 0x3000; code++) {
          final character = String.fromCharCode(code);
          final printsAsQuestionMark =
              code != 0x3F && charset.encode(character).single == 0x3F;
          expect(
            missing.contains(character),
            printsAsQuestionMark,
            reason: '${charset.name} U+${code.toRadixString(16)}',
          );
        }
      }
    });

    test('text without missing characters has no ? it did not have', () {
      const text = 'Zażółć gęślą jaźń';
      for (final charset in ReceiptCharset.values) {
        final clean = charset.missing(text).isEmpty;
        final hasQuestionMark = charset.encode(text).contains(0x3F);
        expect(clean, !hasQuestionMark, reason: charset.name);
      }
    });
  });

  group('Receipt.missing', () {
    Receipt polish() => Receipt(width: 32)
      ..text('BAR MLECZNY', align: ReceiptAlign.center, bold: true)
      ..row('Pączek z różą', '4,50 €')
      ..columns(const [ReceiptColumn('1'), ReceiptColumn('Żurek')])
      ..rule('─')
      ..row('RAZEM', '22,50 €', bold: true, size: ReceiptSize.large);

    test('is empty for an empty receipt', () {
      expect(Receipt().missing(ReceiptCharset.windows1252), isEmpty);
    });

    test('is empty when the code page has every character', () {
      final receipt = Receipt()
        ..text('Crème brûlée')
        ..row('TOTAL', '6,50 €');
      expect(receipt.missing(ReceiptCharset.windows1252), isEmpty);
      expect(receipt.missing(ReceiptCharset.pc858), isEmpty);
    });

    test('collects from text, rows, table rows and rules, in order', () {
      expect(polish().missing(ReceiptCharset.windows1252).toList(), [
        'ą', 'ż', 'Ż', '─', //
      ]);
      expect(polish().missing(ReceiptCharset.pc852), {'€'});
      expect(polish().missing(ReceiptCharset.pc858), {'ą', 'ż', 'Ż'});
    });

    test('a wide line is checked without the spaces text output adds', () {
      final receipt = Receipt(width: 16)..text('Żurek', size: ReceiptSize.wide);
      expect(receipt.toText(), 'Ż u r e k\n');
      expect(receipt.missing(ReceiptCharset.windows1252), {'Ż'});
    });

    test('bold lines and large lines are checked like any other', () {
      final receipt = Receipt()
        ..text('Żurek', bold: true)
        ..row('RAZEM', '18 €', bold: true, size: ReceiptSize.large);
      expect(receipt.missing(ReceiptCharset.pc737), {'Ż', '€'});
    });

    test('the content of codes is left out', () {
      final receipt = Receipt()
        ..qrCode('https://example.com/żurek')
        ..barcode('ORDER-4711');
      expect(receipt.missing(ReceiptCharset.windows1252), isEmpty);
    });

    test('feed, cut and drawer add nothing', () {
      final receipt = Receipt()
        ..openDrawer()
        ..feed(2)
        ..cut();
      for (final charset in ReceiptCharset.values) {
        expect(receipt.missing(charset), isEmpty, reason: charset.name);
      }
    });

    test('control characters in a name are spaces before they are checked', () {
      final receipt = Receipt()..row('Tea\x1B@', '2.50');
      expect(receipt.missing(ReceiptCharset.windows1252), isEmpty);
    });

    test('empty exactly when the bytes have no ? the text did not have', () {
      for (final charset in ReceiptCharset.values) {
        final bytes = polish().toEscPos(charset: charset);
        expect(
          polish().missing(charset).isEmpty,
          !bytes.contains(0x3F),
          reason: charset.name,
        );
      }
    });

    test('picks the code pages a receipt prints in', () {
      final receipt = Receipt()..row('Żurek', '18,00');
      final fits = [
        for (final charset in ReceiptCharset.values)
          if (receipt.missing(charset).isEmpty) charset,
      ];
      expect(fits, [ReceiptCharset.pc852, ReceiptCharset.pc775]);
    });
  });
}
