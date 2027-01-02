@TestOn('vm')
library;

import 'dart:io';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Holds the three places that name a table number to
/// `ReceiptCharset.epsonTable`: the table under "Code pages" in the README,
/// the doc comment of every value, and the doc comment of `toEscPos`.
void main() {
  group('the table numbers that are written down', () {
    test('the README table has the number of every code page', () {
      final readme = File('README.md').readAsLinesSync();
      for (final charset in ReceiptCharset.values) {
        final rows = readme.where(
          (line) => line.startsWith('| `${charset.name}` |'),
        );
        expect(rows, hasLength(1), reason: charset.name);
        final cells = rows.single.split('|').map((cell) => cell.trim());
        final last = cells.where((cell) => cell.isNotEmpty).last;
        final number = RegExp(r'^\d+').stringMatch(last);
        expect(number, '${charset.epsonTable}', reason: charset.name);
      }
    });

    test('the README table has no row without a code page', () {
      final readme = File('README.md').readAsLinesSync();
      final start = readme.indexWhere(
        (line) => line.startsWith('| `ReceiptCharset` |'),
      );
      expect(start, isNot(-1));
      final rows = readme
          .skip(start + 2)
          .takeWhile((line) => line.startsWith('|'));
      expect(rows, hasLength(ReceiptCharset.values.length));
    });

    test('the doc comment of every value names its number', () {
      final source = File('lib/src/charset.dart').readAsStringSync();
      for (final charset in ReceiptCharset.values) {
        final value = '\n  ${charset.name}(${charset.epsonTable})';
        final end = source.indexOf(value);
        expect(end, isNot(-1), reason: charset.name);
        final start = source.lastIndexOf('\n\n', end);
        final comment = source.substring(start, end).replaceAll('\n  ///', '');
        expect(
          comment,
          contains('Table ${charset.epsonTable} on Epson-compatible printers'),
          reason: charset.name,
        );
      }
    });

    test('the doc comment of toEscPos names every number', () {
      final source = File(
        'lib/src/receipt.dart',
      ).readAsStringSync().replaceAll(RegExp(r'\n\s*/// ?'), ' ');
      const names = {
        ReceiptCharset.windows1252: 'Windows-1252',
        ReceiptCharset.pc858: 'PC858',
        ReceiptCharset.pc852: 'PC852',
        ReceiptCharset.pc866: 'PC866',
        ReceiptCharset.pc737: 'PC737',
        ReceiptCharset.pc775: 'PC775',
        ReceiptCharset.pc857: 'PC857',
      };
      expect(names.keys, unorderedEquals(ReceiptCharset.values));
      for (final MapEntry(key: charset, value: name) in names.entries) {
        expect(
          source,
          contains('$name is ${charset.epsonTable}'),
          reason: charset.name,
        );
      }
    });
  });
}
