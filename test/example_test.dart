@TestOn('vm')
library;

import 'dart:io';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Runs the example the way the README says and reads what it prints.
///
/// The Turkish receipt of the example has a name typed as a letter and a
/// combining mark. These tests hold the example to what its comment says
/// about it. The last group holds the first receipt: what the example
/// prints at its start, the two byte counts, and the receipt the README
/// shows under "Example".
void main() {
  const examplePath = 'example/receipt_builder_example.dart';
  const cedilla = '\u0327';

  late ProcessResult result;
  late List<String> printed;

  setUpAll(() {
    result = Process.runSync(Platform.resolvedExecutable, ['run', examplePath]);
    printed = (result.stdout as String).split('\n');
  });

  // The receipt of the example, with the name typed as whole letters.
  Receipt composed() => Receipt(width: 32)
    ..row('Türk kahvesi', '45,00')
    ..row('Kaşarlı tost', '120,00')
    ..rule('─')
    ..row('TOPLAM TRY', '165,00', bold: true);

  test('the example runs and prints nothing as an error', () {
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(result.stderr, isEmpty);
  });

  test('the name in the example is typed as a letter and its mark', () {
    final source = File(examplePath).readAsStringSync();
    expect(source, contains(r"..row('Kas\u0327arlı tost', '120,00')"));
    expect(source, isNot(contains('Kaşarlı')));
  });

  test('the Turkish receipt prints the name as whole letters', () {
    final lines = composed().toLines();
    final start = printed.indexOf(lines.first);
    expect(start, isNot(-1), reason: 'first line of the Turkish receipt');
    expect(printed.sublist(start, start + lines.length), lines);
    expect(lines[1], 'Kaşarlı tost              120,00');
    expect(result.stdout, isNot(contains(cedilla)));
  });

  test('every line of the Turkish receipt fills the paper', () {
    for (final line in composed().toLines()) {
      expect(line.runes.length, 32, reason: line);
    }
  });

  test('the byte count is the one of the name typed as whole letters', () {
    final bytes = composed().toEscPos(
      charset: ReceiptCharset.pc857,
      codePage: 13,
    );
    expect(printed, contains('${bytes.length} bytes as PC857'));
    expect(composed().missing(ReceiptCharset.pc857), isEmpty);
  });

  test('typed with the mark the receipt has the same bytes', () {
    final typed = Receipt(width: 32)
      ..row('Türk kahvesi', '45,00')
      ..row('Kas${cedilla}arlı tost', '120,00')
      ..rule('─')
      ..row('TOPLAM TRY', '165,00', bold: true);
    expect(typed.toLines(), composed().toLines());
    expect(
      typed.toEscPos(charset: ReceiptCharset.pc857, codePage: 13),
      composed().toEscPos(charset: ReceiptCharset.pc857, codePage: 13),
    );
  });

  group('the first receipt', () {
    // The receipt the example starts with. Its total is large; the one in
    // the README is bold only and names the currency.
    Receipt first() => Receipt(width: 32)
      ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
      ..text('Open daily 8-18', align: ReceiptAlign.center)
      ..rule()
      ..row('2 x Flat white', '7.00')
      ..row('1 x Cheese toastie with pickles and mustard', '6.50')
      ..rule()
      ..row('TOTAL', '13.50', bold: true, size: ReceiptSize.large)
      ..feed()
      ..text('Thank you!', align: ReceiptAlign.center)
      ..feed(3)
      ..cut();

    test('the example starts with it, line for line', () {
      const paper = [
        '          CORNER CAFE',
        '        Open daily 8-18',
        '--------------------------------',
        '2 x Flat white              7.00',
        '1 x Cheese toastie with     6.50',
        'pickles and mustard',
        '--------------------------------',
        'T O T A L             1 3 . 5 0',
        '',
        '           Thank you!',
        '',
        '',
        '',
      ];
      expect(printed.sublist(0, paper.length), paper);
      // Three fed lines and the end of the text, then the table follows.
      expect(printed.sublist(paper.length, paper.length + 2), [
        '',
        'Qty Article         Each     EUR',
      ]);
      expect(first().toText().split('\n').sublist(0, paper.length), paper);
    });

    test('the example builds it with the calls of this file', () {
      final source = File(examplePath).readAsStringSync();
      expect(
        source,
        contains(
          "..row('TOTAL', '13.50', bold: true, size: ReceiptSize.large)",
        ),
      );
      expect(
        source,
        contains(
          "..row('1 x Cheese toastie with pickles and mustard', '6.50')",
        ),
      );
      expect(source, contains('print(receipt.toText());'));
    });

    test('the two byte counts are those of the receipt', () {
      final bytes = first().toEscPos(codePage: 16);
      final pc858 = first().toEscPos(
        charset: ReceiptCharset.pc858,
        codePage: 19,
      );
      expect(printed, contains('${bytes.length} bytes for the printer'));
      expect(printed, contains('${pc858.length} bytes as PC858'));
    });

    test('the README shows its receipt as the package lays it out', () {
      final readme = File('README.md').readAsStringSync();
      final start = readme.indexOf('\n## Example\n');
      final end = readme.indexOf('\n## ', start + 1);
      expect(start, isNot(-1));
      // The parts between the code fences: text, code, text, paper, ...
      final parts = readme.substring(start, end).split('```');
      expect(parts.length, greaterThanOrEqualTo(5));
      final code = parts[1];
      final paper = parts[3];
      expect(code, startsWith('dart\n'));

      const calls = [
        'Receipt(width: 32)',
        "..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)",
        "..text('Open daily 8-18', align: ReceiptAlign.center)",
        '..rule()',
        "..row('2 x Flat white', '7.00')",
        "..row('1 x Cheese toastie with pickles and mustard', '6.50')",
        '..rule()',
        "..row('TOTAL EUR', '13.50', bold: true)",
        '..feed()',
        "..text('Thank you!', align: ReceiptAlign.center)",
        '..feed(3)',
        '..cut();',
      ];
      // The calls are in the block, one after the other.
      final lines = code.split('\n').map((line) => line.trim()).toList();
      final from = lines.indexWhere((line) => line.endsWith(calls.first));
      expect(from, isNot(-1));
      expect(lines.sublist(from + 1, from + calls.length), calls.sublist(1));

      final shown = Receipt(width: 32)
        ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
        ..text('Open daily 8-18', align: ReceiptAlign.center)
        ..rule()
        ..row('2 x Flat white', '7.00')
        ..row('1 x Cheese toastie with pickles and mustard', '6.50')
        ..rule()
        ..row('TOTAL EUR', '13.50', bold: true)
        ..feed()
        ..text('Thank you!', align: ReceiptAlign.center)
        ..feed(3)
        ..cut();
      // The block leaves out the empty lines the paper is fed at the end.
      final text = shown.toText().replaceFirst(RegExp(r'\n+$'), '');
      expect(paper, '\n$text\n');
    });
  });
}
