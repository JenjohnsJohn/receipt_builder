import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/layout.dart';
import 'package:test/test.dart';

const _reset = [0x1B, 0x40];

void main() {
  group('indentedWidth', () {
    test('is what the indent leaves of the width', () {
      expect(indentedWidth(32, 0), 32);
      expect(indentedWidth(32, 4), 28);
      expect(indentedWidth(32, 31), 1);
    });

    test('throws a RangeError below zero', () {
      expect(
        () => indentedWidth(32, -1),
        throwsA(isA<RangeError>().having((e) => e.name, 'name', 'indent')),
      );
    });

    test('throws when no column is left', () {
      for (final indent in [32, 33, 100]) {
        expect(
          () => indentedWidth(32, indent),
          throwsA(
            isA<ArgumentError>()
                .having((e) => e.name, 'name', 'indent')
                .having((e) => '${e.message}', 'message', contains('32')),
          ),
          reason: '$indent',
        );
      }
    });
  });

  group('indentLines', () {
    test('puts the spaces in front of every line', () {
      expect(indentLines(['a', 'bc'], 3), ['   a', '   bc']);
    });

    test('keeps an empty line empty', () {
      expect(indentLines(['a', '', 'b'], 2), ['  a', '', '  b']);
    });

    test('returns the lines as they are without an indent', () {
      final lines = ['a', ' b'];
      expect(indentLines(lines, 0), same(lines));
    });
  });

  group('Receipt.text with indent', () {
    test('wraps in the columns that remain and indents every line', () {
      final receipt = Receipt(width: 16)
        ..text('with oat milk and an extra shot', indent: 4);
      expect(receipt.toLines(), [
        '    with oat',
        '    milk and an',
        '    extra shot',
      ]);
    });

    test('no line is longer than the paper', () {
      for (var indent = 0; indent < 16; indent++) {
        final receipt = Receipt(width: 16)
          ..text('one two three four five six seven eight', indent: indent)
          ..text('abcdefghijklmnopqrstuvwxyz', indent: indent);
        for (final line in receipt.toLines()) {
          expect(line.length, lessThanOrEqualTo(16), reason: '$indent');
          expect(line.substring(0, indent).trim(), isEmpty, reason: '$indent');
          expect(line[indent], isNot(' '), reason: '$indent');
        }
      }
    });

    test('loses no word', () {
      const note = 'one two three four five six seven eight';
      for (var indent = 0; indent < 16; indent++) {
        final receipt = Receipt(width: 16)..text(note, indent: indent);
        final words = receipt.toLines().expand((l) => l.trim().split(' '));
        expect(words.join(), note.replaceAll(' ', ''), reason: '$indent');
      }
    });

    test('keeps the line breaks of the text and leaves empty lines empty', () {
      final receipt = Receipt(width: 16)..text('no onions\n\nto go', indent: 2);
      expect(receipt.toLines(), ['  no onions', '', '  to go']);
    });

    test('centres and right-aligns within the columns that remain', () {
      final receipt = Receipt(width: 16)
        ..text('ab', indent: 4, align: ReceiptAlign.center)
        ..text('ab', indent: 4, align: ReceiptAlign.right);
      expect(receipt.toLines(), ['         ab', '              ab']);
    });

    test('an indent of zero is the text as before', () {
      final plain = Receipt(width: 16)..text('one two three four five');
      final zero = Receipt(width: 16)
        ..text('one two three four five', indent: 0);
      expect(zero.toLines(), plain.toLines());
      expect(zero.toEscPos(), plain.toEscPos());
    });

    test('counts characters of the size: wide text moves twice as far', () {
      final receipt = Receipt(width: 16)
        ..text('ab cd ef gh', indent: 2, size: ReceiptSize.wide);
      // Eight characters fit on a line, six after the indent.
      expect(receipt.toLines(), ['    a b   c d', '    e f   g h']);
      for (final line in receipt.toLines()) {
        expect(line.length, lessThanOrEqualTo(16));
      }
    });

    test('sends the spaces to the printer as spaces', () {
      final receipt = Receipt(width: 16)..text('to go', indent: 3);
      expect(receipt.toEscPos(), [..._reset, ...'   to go'.codeUnits, 0x0A]);
    });

    test('an underline starts at the text, not at the edge', () {
      final receipt = Receipt(width: 16)
        ..text('to go', indent: 3, underline: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        ...'   '.codeUnits,
        0x1B,
        0x2D,
        1,
        ...'to go'.codeUnits,
        0x1B,
        0x2D,
        0,
        0x0A,
      ]);
    });

    test('an inverted line is black from edge to edge', () {
      final receipt = Receipt(width: 16)
        ..text('to go', indent: 3, inverted: true);
      expect(receipt.toEscPos(), [
        ..._reset,
        0x1D,
        0x42,
        1,
        ...'   to go        '.codeUnits,
        0x0A,
        0x1D,
        0x42,
        0,
      ]);
    });

    test('throws a RangeError for a negative indent', () {
      expect(
        () => Receipt(width: 16).text('x', indent: -1),
        throwsA(isA<RangeError>().having((e) => e.name, 'name', 'indent')),
      );
    });

    test('throws when the indent leaves no column', () {
      final receipt = Receipt(width: 16);
      expect(() => receipt.text('x', indent: 15), returnsNormally);
      expect(
        () => receipt.text('x', indent: 16),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'indent')),
      );
      // Wide text has half the columns.
      expect(
        () => receipt.text('x', indent: 8, size: ReceiptSize.wide),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'indent')),
      );
      expect(receipt.toLines(), ['               x']);
    });
  });

  group('Receipt.row with indent', () {
    test('indents the left text and keeps the right text at the edge', () {
      final receipt = Receipt(width: 20)
        ..row('1 x Toastie', '6.50')
        ..row('+ pickles', '0.50', indent: 4);
      expect(receipt.toLines(), [
        '1 x Toastie     6.50',
        '    + pickles   0.50',
      ]);
    });

    test('wraps the left text under itself', () {
      final receipt = Receipt(width: 20)
        ..row('+ mustard from next door', '0.80', indent: 4);
      expect(receipt.toLines(), [
        '    + mustard   0.80',
        '    from next',
        '    door',
      ]);
    });

    test('the first line ends at the right edge for every indent', () {
      for (var indent = 0; indent <= 14; indent++) {
        final receipt = Receipt(width: 20)
          ..row('one two three four', '0.80', indent: indent);
        final lines = receipt.toLines();
        expect(lines.first.length, 20, reason: '$indent');
        expect(lines.first, endsWith(' 0.80'), reason: '$indent');
        for (final line in lines) {
          expect(line.substring(0, indent).trim(), isEmpty, reason: '$indent');
          expect(line.length, lessThanOrEqualTo(20), reason: '$indent');
        }
      }
    });

    test('a leader runs from the indented text to the price', () {
      final receipt = Receipt(width: 20)
        ..row('+ egg', '0.50', indent: 2, fill: '.');
      expect(receipt.toLines(), ['  + egg ....... 0.50']);
    });

    test('an indent of zero is the row as before', () {
      final plain = Receipt(width: 20)..row('Tea', '2.50');
      final zero = Receipt(width: 20)..row('Tea', '2.50', indent: 0);
      expect(zero.toLines(), plain.toLines());
      expect(zero.toEscPos(), plain.toEscPos());
    });

    test('counts characters of the size', () {
      final receipt = Receipt(width: 20)
        ..row('ab', '1', indent: 2, size: ReceiptSize.wide);
      // Ten characters on a line: two of indent, 'ab', five spaces, '1'.
      expect(receipt.toLines(), ['    a b           1']);
    });

    test('a row without a left text keeps its price at the edge', () {
      final receipt = Receipt(width: 12)..row('', '2.50', indent: 4);
      expect(receipt.toLines(), ['        2.50']);
    });

    test(
      'throws on right when the price leaves no column after the indent',
      () {
        final receipt = Receipt(width: 12);
        expect(() => receipt.row('a', '12.50', indent: 5), returnsNormally);
        expect(
          () => receipt.row('a', '12.50', indent: 6),
          throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'right')),
        );
      },
    );

    test('throws on indent when it is negative or takes the whole line', () {
      final receipt = Receipt(width: 12);
      expect(
        () => receipt.row('a', '1', indent: -1),
        throwsA(isA<RangeError>().having((e) => e.name, 'name', 'indent')),
      );
      expect(
        () => receipt.row('a', '1', indent: 12),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'indent')),
      );
      expect(receipt.toLines(), isEmpty);
    });
  });

  group('indent with the rest of a receipt', () {
    test('missing still finds a character in an indented line', () {
      final receipt = Receipt(width: 16)..text('mit Soße ☕', indent: 2);
      expect(receipt.missing(ReceiptCharset.windows1252), {'☕'});
    });

    test('an indented part can be added to another receipt', () {
      final note = Receipt(width: 16)..text('to go', indent: 2);
      final receipt = Receipt(width: 16)
        ..row('Tea', '2.50')
        ..add(note);
      expect(receipt.toLines(), ['Tea         2.50', '  to go']);
    });
  });
}
