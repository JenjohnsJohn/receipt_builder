import 'dart:typed_data';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Values from 0 to 255 that follow no pattern but are the same on every
/// run.
List<int> _noise(int count, [int seed = 11]) {
  var state = seed;
  return [
    for (var i = 0; i < count; i++)
      (state = (state * 1103515245 + 12345) & 0x7FFFFFFF) >> 16 & 0xFF,
  ];
}

ReceiptImage _random(int width, int height, [int seed = 11]) =>
    ReceiptImage.fromLuminance(_noise(width * height, seed), width: width);

int _blackDots(ReceiptImage image) =>
    image.toRows().join().codeUnits.where((unit) => unit == 0x23).length;

/// The bytes a printer gets for [image] alone, without the reset in front.
Uint8List _bytes(ReceiptImage image) =>
    (Receipt()..image(image)).toEscPos().sublist(2);

/// Sizes around the byte borders of a row: 8 dots fill a byte, 9 start
/// the next one.
const _sizes = [
  (1, 1),
  (1, 9),
  (9, 1),
  (7, 3),
  (8, 8),
  (9, 16),
  (17, 5),
  (33, 12),
];

void main() {
  final arrow = ReceiptImage.fromRows([
    '....#...',
    '.....#..',
    '########',
    '.....#..',
    '....#...',
  ]);

  group('a quarter turn', () {
    test('clockwise by default: the left edge becomes the top edge', () {
      expect(arrow.rotated().toRows(), [
        '..#..',
        '..#..',
        '..#..',
        '..#..',
        '#.#.#',
        '.###.',
        '..#..',
        '..#..',
      ]);
      expect(arrow.rotated(1).toRows(), arrow.rotated().toRows());
    });

    test('twice: the image stands on its head', () {
      expect(arrow.rotated(2).toRows(), [
        '...#....',
        '..#.....',
        '########',
        '..#.....',
        '...#....',
      ]);
    });

    test('three times: the left edge becomes the bottom edge', () {
      expect(arrow.rotated(3).toRows(), [
        '..#..',
        '..#..',
        '.###.',
        '#.#.#',
        '..#..',
        '..#..',
        '..#..',
        '..#..',
      ]);
    });

    test('every corner goes to the next one', () {
      // One black dot in the top left corner of 3 x 2.
      final corner = ReceiptImage.fromRows(['#..', '...']);
      expect(corner.rotated(1).toRows(), ['.#', '..', '..']);
      expect(corner.rotated(2).toRows(), ['...', '..#']);
      expect(corner.rotated(3).toRows(), ['..', '..', '#.']);
    });

    test('width and height change places on an odd number of turns', () {
      for (final turns in [1, 3, -1, 5]) {
        final turned = arrow.rotated(turns);
        expect((turned.width, turned.height), (5, 8), reason: '$turns');
      }
      for (final turns in [0, 2, -2, 4]) {
        final turned = arrow.rotated(turns);
        expect((turned.width, turned.height), (8, 5), reason: '$turns');
      }
    });
  });

  group('the number of turns', () {
    test('a negative number turns the other way', () {
      expect(arrow.rotated(-1).toRows(), arrow.rotated(3).toRows());
      expect(arrow.rotated(-2).toRows(), arrow.rotated(2).toRows());
      expect(arrow.rotated(-3).toRows(), arrow.rotated(1).toRows());
    });

    test('four turns are none, and so on for every whole number', () {
      for (var turns = -9; turns <= 9; turns++) {
        expect(
          arrow.rotated(turns).toRows(),
          arrow.rotated(turns % 4).toRows(),
          reason: '$turns',
        );
      }
      expect(arrow.rotated(1 << 40).toRows(), arrow.toRows());
      expect(arrow.rotated(-(1 << 40) + 1).toRows(), arrow.rotated().toRows());
    });

    test('no turn gives the image itself', () {
      expect(arrow.rotated(0), same(arrow));
      expect(arrow.rotated(4), same(arrow));
      expect(arrow.rotated(-8), same(arrow));
    });
  });

  group('a turned image', () {
    test('leaves the image it came from as it was', () {
      final before = arrow.toRows();
      final bytes = _bytes(arrow);
      for (final turns in [1, 2, 3]) {
        final turned = arrow.rotated(turns);
        expect(turned, isNot(same(arrow)));
        expect(arrow.toRows(), before);
        expect(_bytes(arrow), bytes);
      }
    });

    test('has every dot of the picture at its new place', () {
      for (final (width, height) in _sizes) {
        final image = _random(width, height, width * 31 + height);
        final once = image.rotated();
        final twice = image.rotated(2);
        final thrice = image.rotated(3);
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            final black = image.isBlack(x, y);
            final at = '$width x $height at $x, $y';
            expect(once.isBlack(height - 1 - y, x), black, reason: at);
            expect(
              twice.isBlack(width - 1 - x, height - 1 - y),
              black,
              reason: at,
            );
            expect(thrice.isBlack(y, width - 1 - x), black, reason: at);
          }
        }
      }
    });

    test('has as many black dots as before', () {
      for (final (width, height) in _sizes) {
        final image = _random(width, height, width + 7 * height);
        for (final turns in [1, 2, 3]) {
          expect(
            _blackDots(image.rotated(turns)),
            _blackDots(image),
            reason: '$width x $height, $turns',
          );
        }
      }
    });

    test('turned back is the image it was, dot for dot and byte for byte', () {
      for (final (width, height) in _sizes) {
        final image = _random(width, height, 3 * width + height);
        for (final turns in [1, 2, 3]) {
          final back = image.rotated(turns).rotated(-turns);
          final reason = '$width x $height, $turns';
          expect(back.toRows(), image.toRows(), reason: reason);
          expect(_bytes(back), _bytes(image), reason: reason);
        }
      }
    });

    test('turns add up', () {
      final image = _random(13, 6);
      expect(image.rotated().rotated().toRows(), image.rotated(2).toRows());
      expect(image.rotated(2).rotated().toRows(), image.rotated(3).toRows());
      expect(image.rotated(3).rotated(2).toRows(), image.rotated().toRows());
      expect(
        image.rotated().rotated().rotated().rotated().toRows(),
        image.toRows(),
      );
    });

    test('keeps the unused bits at the end of a row white', () {
      // 3 dots in a row use the three highest bits of a byte; the other
      // five go to the printer too and have to stay 0.
      final full = ReceiptImage.fromRows(['###', '###', '###', '###', '###']);
      for (final turns in [1, 2, 3]) {
        final turned = full.rotated(turns);
        final bytes = _bytes(turned);
        final stride = (turned.width + 7) ~/ 8;
        final rest = turned.width % 8;
        final last = rest == 0 ? 0xFF : (0xFF << (8 - rest)) & 0xFF;
        // GS v 0 m xL xH yL yH, then the rows.
        expect(bytes.sublist(0, 8), [
          0x1D,
          0x76,
          0x30,
          0,
          stride,
          0,
          turned.height,
          0,
        ]);
        for (var i = 8; i < bytes.length; i++) {
          expect(
            bytes[i],
            (i - 8) % stride == stride - 1 ? last : 0xFF,
            reason: '$turns turns, byte $i',
          );
        }
      }
    });
  });

  group('on a receipt', () {
    test('a banner wider than the paper fits once it is turned', () {
      final banner = _random(400, 24);
      final receipt = Receipt();
      expect(() => receipt.image(banner, paperDots: 384), throwsArgumentError);
      receipt.image(
        banner.rotated(),
        align: ReceiptAlign.center,
        paperDots: 384,
      );
      expect(receipt.toLines().single.trim(), '[Image: 24 x 400 dots]');
    });

    test('the bytes say the new width and height', () {
      final turned = _random(20, 3).rotated(3);
      // 3 dots in a row are one byte, and there are 20 rows.
      expect(_bytes(turned).sublist(0, 8), [0x1D, 0x76, 0x30, 0, 1, 0, 20, 0]);
      expect(_bytes(turned), hasLength(8 + 20));
    });

    test('a dithered picture turns with its pattern', () {
      final grey = List.filled(8 * 4, 96);
      final dithered = ReceiptImage.fromLuminance(
        grey,
        width: 8,
        dither: ReceiptDither.ordered,
      );
      final turned = dithered.rotated();
      expect((turned.width, turned.height), (4, 8));
      expect(_blackDots(turned), _blackDots(dithered));
      for (var y = 0; y < 4; y++) {
        for (var x = 0; x < 8; x++) {
          expect(turned.isBlack(3 - y, x), dithered.isBlack(x, y));
        }
      }
    });
  });
}
