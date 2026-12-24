import 'dart:typed_data';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

const _esc = 0x1B;
const _gs = 0x1D;
const _reset = [_esc, 0x40];

/// The head of a raster command: mode, bytes per row, rows.
List<int> _raster(int mode, int stride, int rows) => [
  _gs, 0x76, 0x30, mode, //
  stride & 0xFF, stride >> 8, rows & 0xFF, rows >> 8,
];

void main() {
  group('ReceiptImage.fromRows', () {
    test('reads a space and a dot as white, anything else as black', () {
      final image = ReceiptImage.fromRows(['#. X', ' o..']);
      expect(image.width, 4);
      expect(image.height, 2);
      expect(image.toRows(), ['#..#', '.#..']);
      expect(image.isBlack(0, 0), isTrue);
      expect(image.isBlack(1, 0), isFalse);
      expect(image.isBlack(1, 1), isTrue);
    });

    test('is as wide as the longest row; shorter rows end white', () {
      final image = ReceiptImage.fromRows(['#', '###', '']);
      expect(image.toRows(), ['#..', '###', '...']);
    });

    test('needs at least one dot', () {
      expect(() => ReceiptImage.fromRows([]), throwsArgumentError);
      expect(() => ReceiptImage.fromRows(['', '']), throwsArgumentError);
    });

    test('isBlack throws outside the image', () {
      final image = ReceiptImage.fromRows(['##', '##']);
      expect(() => image.isBlack(2, 0), throwsRangeError);
      expect(() => image.isBlack(0, 2), throwsRangeError);
      expect(() => image.isBlack(-1, 0), throwsRangeError);
    });

    test('says its size in toString', () {
      expect('${ReceiptImage.fromRows(['###', '###'])}', 'ReceiptImage(3 x 2)');
    });
  });

  group('ReceiptImage.fromLuminance', () {
    test('a value below the threshold is black', () {
      final image = ReceiptImage.fromLuminance([
        0, 127, 128, 255, //
        255, 128, 127, 0,
      ], width: 4);
      expect(image.toRows(), ['##..', '..##']);
    });

    test('the threshold moves the line between black and white', () {
      const greys = [0, 60, 120, 180, 240, 255];
      List<String> at(int threshold) => ReceiptImage.fromLuminance(
        greys,
        width: 6,
        threshold: threshold,
      ).toRows();
      expect(at(1), ['#.....']);
      expect(at(61), ['##....']);
      expect(at(200), ['####..']);
      expect(at(255), ['#####.']);
    });

    test('takes the bytes of a typed list', () {
      final image = ReceiptImage.fromLuminance(
        Uint8List.fromList([0, 255, 255, 0]),
        width: 2,
      );
      expect(image.toRows(), ['#.', '.#']);
    });

    test('needs whole rows', () {
      expect(
        () => ReceiptImage.fromLuminance([], width: 2),
        throwsArgumentError,
      );
      expect(
        () => ReceiptImage.fromLuminance([0, 0, 0], width: 2),
        throwsArgumentError,
      );
    });

    test('checks width, threshold and values', () {
      expect(() => ReceiptImage.fromLuminance([0], width: 0), throwsRangeError);
      expect(
        () => ReceiptImage.fromLuminance([0], width: 1, threshold: 0),
        throwsRangeError,
      );
      expect(
        () => ReceiptImage.fromLuminance([0], width: 1, threshold: 256),
        throwsRangeError,
      );
      expect(
        () => ReceiptImage.fromLuminance([256], width: 1),
        throwsArgumentError,
      );
      expect(
        () => ReceiptImage.fromLuminance([-1], width: 1),
        throwsArgumentError,
      );
    });
  });

  group('ReceiptImage.fromRgba', () {
    ReceiptImage one(int r, int g, int b, int a, {int threshold = 128}) =>
        ReceiptImage.fromRgba([r, g, b, a], width: 1, threshold: threshold);

    test('black and white', () {
      final image = ReceiptImage.fromRgba([
        0, 0, 0, 255, 255, 255, 255, 255, //
        255, 255, 255, 255, 0, 0, 0, 255,
      ], width: 2);
      expect(image.toRows(), ['#.', '.#']);
    });

    test('weighs green more than red, and red more than blue', () {
      // As grey: blue 29.07, red 76.2, green 149.7 – compared unrounded.
      expect(one(0, 0, 255, 255).toRows(), ['#']);
      expect(one(255, 0, 0, 255).toRows(), ['#']);
      expect(one(0, 255, 0, 255).toRows(), ['.']);
      expect(one(255, 0, 0, 255, threshold: 76).toRows(), ['.']);
      expect(one(255, 0, 0, 255, threshold: 77).toRows(), ['#']);
      expect(one(0, 0, 255, 255, threshold: 29).toRows(), ['.']);
      expect(one(0, 0, 255, 255, threshold: 30).toRows(), ['#']);
      expect(one(0, 255, 0, 255, threshold: 149).toRows(), ['.']);
      expect(one(0, 255, 0, 255, threshold: 150).toRows(), ['#']);
    });

    test('a transparent dot is paper, whatever its colour', () {
      expect(one(0, 0, 0, 0).toRows(), ['.']);
      expect(one(0, 0, 0, 0, threshold: 255).toRows(), ['.']);
    });

    test('a half transparent black dot is grey', () {
      // Alpha 128 over white is 127: just black at the default.
      expect(one(0, 0, 0, 128).toRows(), ['#']);
      expect(one(0, 0, 0, 127).toRows(), ['.']);
      expect(one(0, 0, 0, 128, threshold: 127).toRows(), ['.']);
    });

    test('white stays white at every threshold', () {
      expect(one(255, 255, 255, 255, threshold: 255).toRows(), ['.']);
    });

    test('needs whole rows of four values a dot', () {
      expect(() => ReceiptImage.fromRgba([], width: 1), throwsArgumentError);
      expect(
        () => ReceiptImage.fromRgba([0, 0, 0], width: 1),
        throwsArgumentError,
      );
      expect(
        () => ReceiptImage.fromRgba(List.filled(12, 0), width: 2),
        throwsArgumentError,
      );
    });

    test('checks width, threshold and values', () {
      expect(
        () => ReceiptImage.fromRgba([0, 0, 0, 0], width: 0),
        throwsRangeError,
      );
      expect(
        () => ReceiptImage.fromRgba([0, 0, 0, 0], width: 1, threshold: 0),
        throwsRangeError,
      );
      for (var i = 0; i < 4; i++) {
        final bytes = [0, 0, 0, 0]..[i] = 256;
        expect(
          () => ReceiptImage.fromRgba(bytes, width: 1),
          throwsArgumentError,
          reason: 'value $i',
        );
      }
    });
  });

  group('Receipt.image as bytes', () {
    test('packs eight dots into a byte, the leftmost in the highest bit', () {
      final receipt = Receipt()
        ..image(ReceiptImage.fromRows(['#.......', '.......#', '#.#.#.#.']));
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._raster(0, 1, 3),
        0x80,
        0x01,
        0xAA,
      ]);
    });

    test('starts every row on a new byte and fills it with white', () {
      final receipt = Receipt()
        ..image(ReceiptImage.fromRows(['#########', '.........', '........#']));
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._raster(0, 2, 3),
        0xFF,
        0x80,
        0x00,
        0x00,
        0x00,
        0x80,
      ]);
    });

    test('sends no alignment command and no line feed', () {
      final receipt = Receipt()
        ..text('a')
        ..image(ReceiptImage.fromRows(['#']))
        ..text('b');
      expect(receipt.toEscPos(), [
        ..._reset,
        0x61, 0x0A, //
        ..._raster(0, 1, 1), 0x80, //
        0x62, 0x0A,
      ]);
    });

    test('the size is the mode of the command', () {
      List<int> mode(ReceiptSize size) =>
          (Receipt()..image(ReceiptImage.fromRows(['#']), size: size))
              .toEscPos()
              .sublist(2);
      expect(mode(ReceiptSize.normal), [..._raster(0, 1, 1), 0x80]);
      expect(mode(ReceiptSize.wide), [..._raster(1, 1, 1), 0x80]);
      expect(mode(ReceiptSize.tall), [..._raster(2, 1, 1), 0x80]);
      expect(mode(ReceiptSize.large), [..._raster(3, 1, 1), 0x80]);
    });

    test('a wide image says its bytes per row in two bytes', () {
      final receipt = Receipt()
        ..image(ReceiptImage.fromLuminance(List.filled(2056, 0), width: 2056));
      final bytes = receipt.toEscPos();
      expect(bytes.sublist(2, 10), _raster(0, 257, 1));
      expect(bytes.sublist(6, 8), [0x01, 0x01]);
      expect(bytes.sublist(10), List.filled(257, 0xFF));
    });

    test('a tall image is sent in bands of 2303 rows', () {
      // 2303 rows, 2303 again, then 3 that are black.
      final rows = [...List.filled(4606, '.'), '#', '#', '#'];
      final bytes = (Receipt()..image(ReceiptImage.fromRows(rows))).toEscPos();
      expect(bytes.length, 2 + 3 * 8 + 4609);
      expect(bytes.sublist(2, 10), _raster(0, 1, 2303));
      expect(bytes.sublist(10, 2313), everyElement(0));
      expect(bytes.sublist(2313, 2321), _raster(0, 1, 2303));
      expect(bytes.sublist(2321, 4624), everyElement(0));
      expect(bytes.sublist(4624), [..._raster(0, 1, 3), 0x80, 0x80, 0x80]);
    });

    test('an image of exactly one band is one command', () {
      final rows = List.filled(2303, '#');
      final bytes = (Receipt()..image(ReceiptImage.fromRows(rows))).toEscPos();
      expect(bytes.length, 2 + 8 + 2303);
      expect(bytes.sublist(2, 10), _raster(0, 1, 2303));
    });
  });

  group('Receipt.image placed on the paper', () {
    final mark = ReceiptImage.fromRows(['####', '#..#']);

    test('centred: white dots in front of every row', () {
      final receipt = Receipt()
        ..image(mark, align: ReceiptAlign.center, paperDots: 16);
      // 12 dots free, 6 in front: ......## ##...... / ......#. .#......
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._raster(0, 2, 2),
        0x03,
        0xC0,
        0x02,
        0x40,
      ]);
    });

    test('at the right edge: all free dots in front', () {
      final receipt = Receipt()
        ..image(mark, align: ReceiptAlign.right, paperDots: 16);
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._raster(0, 2, 2),
        0x00,
        0x0F,
        0x00,
        0x09,
      ]);
    });

    test('an odd free dot stays on the right when centred', () {
      final receipt = Receipt()
        ..image(mark, align: ReceiptAlign.center, paperDots: 9);
      // 5 free, 2 in front: ..####.. / ..#..#..
      expect(receipt.toEscPos(), [..._reset, ..._raster(0, 1, 2), 0x3C, 0x24]);
    });

    test('at the left edge paperDots changes no byte', () {
      final plain = (Receipt()..image(mark)).toEscPos();
      final checked = (Receipt()..image(mark, paperDots: 384)).toEscPos();
      expect(checked, plain);
    });

    test('a wide image is moved by half as many of its own dots', () {
      final receipt = Receipt()
        ..image(
          mark,
          align: ReceiptAlign.right,
          size: ReceiptSize.wide,
          paperDots: 16,
        );
      // 8 dots on paper, 8 free: 4 doubled dots in front.
      expect(receipt.toEscPos(), [..._reset, ..._raster(1, 1, 2), 0x0F, 0x09]);
    });

    test('a tall image is moved like a normal one', () {
      final receipt = Receipt()
        ..image(
          mark,
          align: ReceiptAlign.right,
          size: ReceiptSize.tall,
          paperDots: 16,
        );
      expect(receipt.toEscPos(), [
        ..._reset,
        ..._raster(2, 2, 2),
        0x00,
        0x0F,
        0x00,
        0x09,
      ]);
    });

    test('an image as wide as the paper fits, one dot more throws', () {
      final receipt = Receipt()
        ..image(mark, align: ReceiptAlign.center, paperDots: 4);
      expect(receipt.toEscPos().sublist(2), [..._raster(0, 1, 2), 0xF0, 0x90]);
      expect(() => Receipt().image(mark, paperDots: 3), throwsArgumentError);
      expect(
        () => Receipt().image(mark, size: ReceiptSize.wide, paperDots: 7),
        throwsArgumentError,
      );
      Receipt().image(mark, size: ReceiptSize.wide, paperDots: 8);
      Receipt().image(mark, size: ReceiptSize.tall, paperDots: 4);
    });

    test('centre and right need paperDots', () {
      expect(
        () => Receipt().image(mark, align: ReceiptAlign.center),
        throwsArgumentError,
      );
      expect(
        () => Receipt().image(mark, align: ReceiptAlign.right),
        throwsArgumentError,
      );
    });

    test('paperDots below one throws', () {
      expect(() => Receipt().image(mark, paperDots: 0), throwsRangeError);
    });

    test('nothing is added when the call throws', () {
      final receipt = Receipt();
      expect(() => receipt.image(mark, paperDots: 3), throwsArgumentError);
      expect(receipt.toLines(), isEmpty);
      expect(receipt.toEscPos(), _reset);
    });
  });

  group('Receipt.image as text', () {
    final mark = ReceiptImage.fromRows(List.filled(40, '#' * 96));

    test('is a line with the size on paper in brackets', () {
      final receipt = Receipt(width: 32)..image(mark);
      expect(receipt.toLines(), ['[Image: 96 x 40 dots]']);
      expect(receipt.toText(), '[Image: 96 x 40 dots]\n');
    });

    test('is placed like the image', () {
      final receipt = Receipt(width: 32)
        ..image(mark, align: ReceiptAlign.center, paperDots: 384)
        ..image(mark, align: ReceiptAlign.right, paperDots: 384);
      expect(receipt.toLines(), [
        '     [Image: 96 x 40 dots]',
        '           [Image: 96 x 40 dots]',
      ]);
    });

    test('counts doubled dots', () {
      final receipt = Receipt(width: 32)
        ..image(mark, size: ReceiptSize.wide)
        ..image(mark, size: ReceiptSize.tall)
        ..image(mark, size: ReceiptSize.large);
      expect(receipt.toLines(), [
        '[Image: 192 x 40 dots]',
        '[Image: 96 x 80 dots]',
        '[Image: 192 x 80 dots]',
      ]);
    });

    test('has no character that a code page could miss', () {
      final receipt = Receipt()..image(mark);
      expect(receipt.missing(ReceiptCharset.pc737), isEmpty);
    });
  });
}
