@TestOn('vm')
library;

import 'dart:io';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Runs the example the way the README says and reads what it prints.
///
/// The Turkish receipt of the example has a name typed as a letter and a
/// combining mark. These tests hold the example to what its comment says
/// about it.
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
}
