import 'dart:convert';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// The bytes after the reset every job starts with.
List<int> body(Receipt receipt) => receipt.toEscPos().sublist(2);

/// The correction level in the bytes of one left-aligned symbol.
int levelOf(Receipt receipt) => body(receipt)[40] - 48;

void main() {
  group('pdf417', () {
    test('sends every setting, stores the content and prints it', () {
      final receipt = Receipt()..pdf417('Hi', align: ReceiptAlign.left);
      expect(body(receipt), [
        0x1D, 0x28, 0x6B, 3, 0, 48, 65, 0, // columns: the printer chooses
        0x1D, 0x28, 0x6B, 3, 0, 48, 66, 0, // rows: the printer chooses
        0x1D, 0x28, 0x6B, 3, 0, 48, 67, 3, // 3 dots per module
        0x1D, 0x28, 0x6B, 3, 0, 48, 68, 3, // a row is 3 modules high
        0x1D, 0x28, 0x6B, 4, 0, 48, 69, 48, 50, // a fixed level, level 2
        0x1D, 0x28, 0x6B, 3, 0, 48, 70, 0, // standard, not truncated
        0x1D, 0x28, 0x6B, 5, 0, 48, 80, 48, 0x48, 0x69, // store "Hi"
        0x1D, 0x28, 0x6B, 3, 0, 48, 81, 48, // print
      ]);
    });

    test('sends the settings it is given', () {
      final bytes = body(
        Receipt()..pdf417(
          'x',
          columns: 4,
          rows: 12,
          moduleWidth: 2,
          rowHeight: 5,
          correction: 6,
          truncated: true,
          align: ReceiptAlign.left,
        ),
      );
      expect(bytes.sublist(0, 49), [
        0x1D, 0x28, 0x6B, 3, 0, 48, 65, 4, //
        0x1D, 0x28, 0x6B, 3, 0, 48, 66, 12, //
        0x1D, 0x28, 0x6B, 3, 0, 48, 67, 2, //
        0x1D, 0x28, 0x6B, 3, 0, 48, 68, 5, //
        0x1D, 0x28, 0x6B, 4, 0, 48, 69, 48, 54, //
        0x1D, 0x28, 0x6B, 3, 0, 48, 70, 1, //
      ]);
    });

    test('a second symbol does not inherit the size of the first', () {
      // The printer keeps the settings until the next reset, so the second
      // symbol sends its own, defaults included.
      final receipt = Receipt()
        ..pdf417(
          'a',
          columns: 4,
          rows: 12,
          moduleWidth: 2,
          rowHeight: 5,
          correction: 6,
          truncated: true,
          align: ReceiptAlign.left,
        )
        ..pdf417('a', align: ReceiptAlign.left);
      final bytes = body(receipt);
      final second = bytes.sublist(bytes.length ~/ 2);
      expect(second, body(Receipt()..pdf417('a', align: ReceiptAlign.left)));
      expect(second[7], 0);
      expect(second[15], 0);
      expect(second[23], 3);
      expect(second[31], 3);
      expect(second[40], 50);
      expect(second[48], 0);
    });

    test('is centred by the printer unless asked otherwise', () {
      final centred = body(Receipt()..pdf417('Hi'));
      expect(centred.take(3), [0x1B, 0x61, 1]);
      expect(centred.skip(centred.length - 3), [0x1B, 0x61, 0]);

      final right = body(Receipt()..pdf417('Hi', align: ReceiptAlign.right));
      expect(right.take(3), [0x1B, 0x61, 2]);
      expect(right.skip(right.length - 3), [0x1B, 0x61, 0]);
    });

    test('content is UTF-8 and its length is counted in bytes', () {
      final bytes = body(
        Receipt()..pdf417('Café €5', align: ReceiptAlign.left),
      );
      final content = utf8.encode('Café €5');
      expect(content, hasLength(10));
      expect(bytes.sublist(49, 57), [0x1D, 0x28, 0x6B, 13, 0, 48, 80, 48]);
      expect(bytes.sublist(57, 67), content);
    });

    test('a long content has its length in two bytes', () {
      final data = 'a' * 300;
      final bytes = body(Receipt()..pdf417(data, align: ReceiptAlign.left));
      // 300 + 3 = 303 = 47 + 1 * 256
      expect(bytes.sublist(49, 54), [0x1D, 0x28, 0x6B, 47, 1]);
      expect(bytes, hasLength(49 + 8 + 300 + 8));
    });

    test('content that looks like a command stays inside its length', () {
      // ESC @ would reset the printer, GS V would cut the paper. In a
      // symbol they are content: the printer reads exactly the bytes
      // counted.
      const data = 'a\x1B@\x1DVA\x00';
      final bytes = body(Receipt()..pdf417(data, align: ReceiptAlign.left));
      expect(bytes.sublist(49, 57), [0x1D, 0x28, 0x6B, 10, 0, 48, 80, 48]);
      expect(bytes.sublist(57, 64), data.codeUnits);
      expect(bytes.sublist(64), [0x1D, 0x28, 0x6B, 3, 0, 48, 81, 48]);
    });

    test('is a bracketed line in text', () {
      final receipt = Receipt(width: 32)
        ..text('Return label', align: ReceiptAlign.center)
        ..pdf417('RMA-2026-004711')
        ..pdf417('left', align: ReceiptAlign.left)
        ..pdf417('right', align: ReceiptAlign.right);
      expect(receipt.toLines(), [
        '          Return label',
        '   [PDF417: RMA-2026-004711]',
        '[PDF417: left]',
        '                 [PDF417: right]',
      ]);
    });

    test('is not looked at by missing', () {
      final receipt = Receipt()..pdf417('Ż €');
      expect(receipt.missing(ReceiptCharset.pc858), isEmpty);
    });
  });

  group('pdf417 correction level', () {
    // In byte mode six bytes take five codewords, a byte left over takes
    // one, and one more switches to byte mode.
    test('without a level it follows the size of the content', () {
      Receipt of(int bytes) =>
          Receipt()..pdf417('a' * bytes, align: ReceiptAlign.left);

      // 46 bytes: 1 + 35 + 4 = 40 codewords, the last size with level 2.
      expect(levelOf(of(1)), 2);
      expect(levelOf(of(46)), 2);
      // 47 bytes: 1 + 35 + 5 = 41 codewords.
      expect(levelOf(of(47)), 3);
      // 190 bytes: 1 + 155 + 4 = 160 codewords.
      expect(levelOf(of(190)), 3);
      expect(levelOf(of(191)), 4);
      // 382 bytes: 1 + 315 + 4 = 320 codewords.
      expect(levelOf(of(382)), 4);
      expect(levelOf(of(383)), 5);
    });

    test('content too large for level 5 gets the highest level that fits', () {
      Receipt of(int bytes) =>
          Receipt()..pdf417('a' * bytes, align: ReceiptAlign.left);

      // A symbol has 928 codewords: one for the length, 64 for level 5 and
      // 863 for data. 1034 bytes: 1 + 860 + 2 = 863 codewords.
      expect(levelOf(of(1034)), 5);
      expect(levelOf(of(1035)), 4);
      // 895 codewords are left at level 4: 1072 bytes are 1 + 890 + 4.
      expect(levelOf(of(1072)), 4);
      expect(levelOf(of(1073)), 3);
      // 911 at level 3: 1092 bytes are 1 + 910.
      expect(levelOf(of(1092)), 3);
      expect(levelOf(of(1093)), 2);
      // 919 at level 2: 1101 bytes are 1 + 915 + 3.
      expect(levelOf(of(1101)), 2);
      expect(levelOf(of(1102)), 1);
      // 923 at level 1: 1106 bytes are 1 + 920 + 2.
      expect(levelOf(of(1106)), 1);
      expect(levelOf(of(1107)), 0);
      // 925 at level 0: 1108 bytes are 1 + 920 + 4.
      expect(levelOf(of(1108)), 0);
      expect(() => of(1109), throwsArgumentError);
    });

    test('a level that is given is kept, and limits the content', () {
      final receipt = Receipt();
      // Bytes that fit at each level, from the codewords left for data.
      const most = [1108, 1106, 1101, 1092, 1072, 1034, 957, 804, 496];
      for (var level = 0; level <= 8; level++) {
        final fits = Receipt()
          ..pdf417(
            'a' * most[level],
            correction: level,
            align: ReceiptAlign.left,
          );
        expect(levelOf(fits), level);
        expect(
          () => receipt.pdf417('a' * (most[level] + 1), correction: level),
          throwsArgumentError,
          reason: 'level $level',
        );
      }
      // A small content keeps a high level when asked.
      expect(
        levelOf(
          Receipt()..pdf417('a', correction: 8, align: ReceiptAlign.left),
        ),
        8,
      );
      expect(
        levelOf(
          Receipt()..pdf417('a', correction: 0, align: ReceiptAlign.left),
        ),
        0,
      );
    });

    test('the limit counts bytes, not characters', () {
      final receipt = Receipt();
      // é is two bytes: 554 of them are 1108 bytes.
      receipt.pdf417('é' * 554);
      expect(() => receipt.pdf417('é' * 555), throwsArgumentError);
    });

    test('the message names the limit and the level', () {
      expect(
        () => Receipt().pdf417('a' * 500, correction: 8),
        throwsA(
          isA<ArgumentError>().having(
            (error) => '${error.message}',
            'message',
            allOf(contains('496 bytes'), contains('level 8')),
          ),
        ),
      );
    });
  });

  group('pdf417 rejects', () {
    final receipt = Receipt();

    test('an empty content', () {
      expect(() => receipt.pdf417(''), throwsArgumentError);
    });

    test('settings outside the range of the printer command', () {
      expect(() => receipt.pdf417('x', columns: -1), throwsRangeError);
      expect(() => receipt.pdf417('x', columns: 31), throwsRangeError);
      receipt.pdf417('x', columns: 30);
      expect(() => receipt.pdf417('x', rows: 1), throwsRangeError);
      expect(() => receipt.pdf417('x', rows: 2), throwsRangeError);
      expect(() => receipt.pdf417('x', rows: 91), throwsRangeError);
      expect(() => receipt.pdf417('x', rows: -3), throwsRangeError);
      receipt.pdf417('x', rows: 3);
      receipt.pdf417('x', rows: 90);
      expect(() => receipt.pdf417('x', moduleWidth: 1), throwsRangeError);
      expect(() => receipt.pdf417('x', moduleWidth: 9), throwsRangeError);
      receipt.pdf417('x', moduleWidth: 8);
      expect(() => receipt.pdf417('x', rowHeight: 1), throwsRangeError);
      expect(() => receipt.pdf417('x', rowHeight: 9), throwsRangeError);
      receipt.pdf417('x', rowHeight: 2);
      expect(() => receipt.pdf417('x', correction: -1), throwsRangeError);
      expect(() => receipt.pdf417('x', correction: 9), throwsRangeError);
    });

    test('more codewords than a symbol has', () {
      // 29 x 32 = 928 is the largest symbol, 30 x 31 = 930 is too many.
      receipt.pdf417('x', columns: 29, rows: 32);
      expect(
        () => receipt.pdf417('x', columns: 30, rows: 31),
        throwsArgumentError,
      );
      // One side left to the printer is not judged here.
      receipt.pdf417('x', columns: 30);
      receipt.pdf417('x', rows: 90);
    });

    test('adds nothing to the receipt when it throws', () {
      final empty = Receipt();
      expect(() => empty.pdf417(''), throwsArgumentError);
      expect(() => empty.pdf417('x', rows: 2), throwsRangeError);
      expect(empty.toLines(), isEmpty);
    });
  });
}
