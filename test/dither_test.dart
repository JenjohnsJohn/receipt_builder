import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

const _dithers = [ReceiptDither.floydSteinberg, ReceiptDither.ordered];

/// A square of [side] dots that all have the grey [grey].
ReceiptImage _flat(int grey, int side, ReceiptDither dither) =>
    ReceiptImage.fromLuminance(
      List.filled(side * side, grey),
      width: side,
      dither: dither,
    );

int _blackDots(ReceiptImage image) {
  var count = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (image.isBlack(x, y)) count++;
    }
  }
  return count;
}

/// Greys that follow no pattern but are the same on every run.
List<int> _noise(int count, [int seed = 7]) {
  var state = seed;
  return [
    for (var i = 0; i < count; i++)
      (state = (state * 1103515245 + 12345) & 0x7FFFFFFF) >> 16 & 0xFF,
  ];
}

void main() {
  group('ReceiptDither.none', () {
    test('is the default and compares with the threshold', () {
      const greys = [0, 100, 127, 128, 200, 255];
      expect(
        ReceiptImage.fromLuminance(
          greys,
          width: 6,
          dither: ReceiptDither.none,
        ).toRows(),
        ReceiptImage.fromLuminance(greys, width: 6).toRows(),
      );
      expect(ReceiptImage.fromLuminance(greys, width: 6).toRows(), ['###...']);
    });

    test('keeps its threshold', () {
      final image = ReceiptImage.fromLuminance(
        [0, 100, 127, 128, 200, 255],
        width: 6,
        threshold: 201,
        dither: ReceiptDither.none,
      );
      expect(image.toRows(), ['#####.']);
    });

    test('makes a grey area all black or all white', () {
      expect(_blackDots(_flat(100, 8, ReceiptDither.none)), 64);
      expect(_blackDots(_flat(160, 8, ReceiptDither.none)), 0);
    });
  });

  group('ReceiptDither.ordered', () {
    test('a mid grey is a checkerboard', () {
      expect(_flat(128, 4, ReceiptDither.ordered).toRows(), [
        '.#.#',
        '#.#.',
        '.#.#',
        '#.#.',
      ]);
    });

    test('a light grey has single dots, a dark grey single gaps', () {
      expect(_flat(230, 8, ReceiptDither.ordered).toRows(), [
        '........',
        '..#...#.',
        '........',
        '#...#...',
        '........',
        '..#...#.',
        '........',
        '#...#...',
      ]);
      expect(_flat(10, 4, ReceiptDither.ordered).toRows(), [
        '.###',
        '####',
        '####',
        '####',
      ]);
    });

    test('has 17 patterns between black and white, 16 to 0 dots', () {
      final counts = [
        for (var grey = 0; grey <= 255; grey++)
          _blackDots(_flat(grey, 4, ReceiptDither.ordered)),
      ];
      expect(counts.first, 16);
      expect(counts.last, 0);
      expect(counts.toSet(), {for (var n = 0; n <= 16; n++) n});
      for (var grey = 1; grey <= 255; grey++) {
        expect(counts[grey], lessThanOrEqualTo(counts[grey - 1]));
      }
    });

    test('a tile is as dark as its grey, to a dot', () {
      for (var grey = 0; grey <= 255; grey++) {
        final ideal = 16 * (255 - grey) / 255;
        final dots = _blackDots(_flat(grey, 4, ReceiptDither.ordered));
        expect((dots - ideal).abs(), lessThanOrEqualTo(0.5), reason: '$grey');
      }
    });

    test('a lighter grey only takes dots away', () {
      for (var grey = 1; grey <= 255; grey++) {
        final darker = _flat(grey - 1, 4, ReceiptDither.ordered);
        final lighter = _flat(grey, 4, ReceiptDither.ordered);
        for (var y = 0; y < 4; y++) {
          for (var x = 0; x < 4; x++) {
            if (lighter.isBlack(x, y)) {
              expect(darker.isBlack(x, y), isTrue, reason: '$grey at $x, $y');
            }
          }
        }
      }
    });

    test('the pattern repeats every four dots in both directions', () {
      final image = _flat(90, 12, ReceiptDither.ordered);
      for (var y = 0; y < 12; y++) {
        for (var x = 0; x < 12; x++) {
          expect(image.isBlack(x, y), image.isBlack(x % 4, y % 4));
        }
      }
    });

    test('a dot depends on its own grey only', () {
      final greys = _noise(16 * 12);
      final before = ReceiptImage.fromLuminance(
        greys,
        width: 16,
        dither: ReceiptDither.ordered,
      );
      // One dot in the middle turns from whatever it was to white.
      final changed = [...greys]..[5 * 16 + 9] = 255;
      final after = ReceiptImage.fromLuminance(
        changed,
        width: 16,
        dither: ReceiptDither.ordered,
      );
      expect(after.isBlack(9, 5), isFalse);
      for (var y = 0; y < 12; y++) {
        for (var x = 0; x < 16; x++) {
          if (x == 9 && y == 5) continue;
          expect(after.isBlack(x, y), before.isBlack(x, y));
        }
      }
    });

    test('a part cut out on a tile border has the dots it had', () {
      final greys = _noise(16 * 12);
      final whole = ReceiptImage.fromLuminance(
        greys,
        width: 16,
        dither: ReceiptDither.ordered,
      );
      final part = ReceiptImage.fromLuminance(
        [
          for (var y = 4; y < 12; y++)
            for (var x = 8; x < 16; x++) greys[y * 16 + x],
        ],
        width: 8,
        dither: ReceiptDither.ordered,
      );
      expect(part.toRows(), [
        for (final row in whole.toRows().sublist(4)) row.substring(8),
      ]);
    });
  });

  group('ReceiptDither.floydSteinberg', () {
    test('passes what a dot is off to the dot on its right', () {
      // 100 is black and 100 too dark; 7/16 of that make the next dot
      // 143.75, white and 111.25 too light; 7/16 of that make the third
      // 51.4, black.
      final image = ReceiptImage.fromLuminance(
        [100, 100, 100],
        width: 3,
        dither: ReceiptDither.floydSteinberg,
      );
      expect(image.toRows(), ['#.#']);
    });

    test('the dot on the right gets 7 parts of 16', () {
      // One row, so only the part that goes right is seen: 170 is white
      // and 85 too dark, the next has 170 - 37.2 and is white, the third
      // 170 - 53.4 and is black, and so on, a black dot in three.
      final image = ReceiptImage.fromLuminance(
        List.filled(16, 170),
        width: 16,
        dither: ReceiptDither.floydSteinberg,
      );
      expect(image.toRows(), ['..#..#..#..#..#.']);
    });

    test('white paper stays white however long the picture is', () {
      // A white dot must leave nothing behind, or a dot turns up after
      // enough rows.
      final image = ReceiptImage.fromLuminance(
        List.filled(256 * 400, 255),
        width: 256,
        dither: ReceiptDither.floydSteinberg,
      );
      expect(_blackDots(image), 0);
    });

    test('passes it to the row below as well', () {
      // Worked by hand in sixteenths: the first row is black, white; the
      // second gets +167 and -458 from it and is black, black.
      final image = ReceiptImage.fromLuminance(
        [100, 100, 100, 100],
        width: 2,
        dither: ReceiptDither.floydSteinberg,
      );
      expect(image.toRows(), ['#.', '##']);
    });

    test('a dot above decides for the dot below it', () {
      // 120 alone is black. Under a white dot of 130 it has 120 - 125 * 5/16
      // and stays black; under a black dot of 120 it has 120 + 120 * 5/16
      // and is white.
      ReceiptImage column(int top) => ReceiptImage.fromLuminance(
        [top, 120],
        width: 1,
        dither: ReceiptDither.floydSteinberg,
      );
      expect(column(130).toRows(), ['.', '#']);
      expect(column(120).toRows(), ['#', '.']);
    });

    test('a mid grey is a checkerboard', () {
      expect(_flat(128, 4, ReceiptDither.floydSteinberg).toRows(), [
        '.#.#',
        '#.#.',
        '.#.#',
        '#.#.',
      ]);
    });

    test('an area is as dark as its grey', () {
      for (final grey in [32, 64, 96, 128, 160, 191, 224]) {
        final dots = _blackDots(_flat(grey, 64, ReceiptDither.floydSteinberg));
        final ideal = 64 * 64 * (255 - grey) / 255;
        // Within one dot in a hundred of the area.
        expect((dots - ideal).abs(), lessThan(41), reason: 'grey $grey');
      }
    });

    test('a ramp gets lighter from left to right', () {
      const width = 64;
      const height = 32;
      final image = ReceiptImage.fromLuminance(
        [
          for (var y = 0; y < height; y++)
            for (var x = 0; x < width; x++) x * 255 ~/ (width - 1),
        ],
        width: width,
        dither: ReceiptDither.floydSteinberg,
      );
      // Black dots in each eighth of the width.
      final bands = List.filled(8, 0);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          if (image.isBlack(x, y)) bands[x ~/ 8]++;
        }
      }
      for (var band = 1; band < 8; band++) {
        expect(bands[band], lessThan(bands[band - 1]), reason: 'band $band');
      }
      expect(bands.first, greaterThan(8 * height * 9 ~/ 10));
      expect(bands.last, lessThan(8 * height ~/ 10));
    });

    test('a dot changes the dots after it, not the ones before', () {
      final greys = _noise(16 * 12);
      final before = ReceiptImage.fromLuminance(
        greys,
        width: 16,
        dither: ReceiptDither.floydSteinberg,
      );
      final changed = [...greys]..[5 * 16 + 9] = 255 - greys[5 * 16 + 9];
      final after = ReceiptImage.fromLuminance(
        changed,
        width: 16,
        dither: ReceiptDither.floydSteinberg,
      );
      // The rows above and the dots to the left in its own row are as
      // they were.
      expect(after.toRows().sublist(0, 5), before.toRows().sublist(0, 5));
      expect(
        after.toRows()[5].substring(0, 9),
        before.toRows()[5].substring(0, 9),
      );
      expect(after.toRows(), isNot(before.toRows()));
    });

    test('the same picture gives the same dots', () {
      final greys = _noise(40 * 30, 3);
      ReceiptImage dither() => ReceiptImage.fromLuminance(
        greys,
        width: 40,
        dither: ReceiptDither.floydSteinberg,
      );
      expect(dither().toRows(), dither().toRows());
    });

    test('takes an image one dot wide and one dot high', () {
      ReceiptImage strip(int width) => ReceiptImage.fromLuminance(
        List.filled(8, 128),
        width: width,
        dither: ReceiptDither.floydSteinberg,
      );
      expect(strip(8).toRows(), ['.#.#.#.#']);
      // A column passes on only the part that goes straight below.
      expect(strip(1).toRows(), ['.', '#', '.', '#', '.', '#', '.', '#']);
    });
  });

  for (final dither in _dithers) {
    group('$dither', () {
      test('black stays black and white stays white', () {
        expect(_blackDots(_flat(0, 16, dither)), 256);
        expect(_blackDots(_flat(255, 16, dither)), 0);
      });

      test('a logo in black on white comes out as it is', () {
        const rows = ['..##..', '.#..#.', '######', '#....#'];
        final image = ReceiptImage.fromLuminance(
          [
            for (final row in rows)
              for (final dot in row.split('')) dot == '#' ? 0 : 255,
          ],
          width: 6,
          dither: dither,
        );
        expect(image.toRows(), rows);
      });

      test('has the size of the picture', () {
        final image = ReceiptImage.fromLuminance(
          _noise(13 * 5),
          width: 13,
          dither: dither,
        );
        expect(image.width, 13);
        expect(image.height, 5);
        expect(image.toRows(), hasLength(5));
      });

      test('a threshold other than 128 throws', () {
        expect(
          () => ReceiptImage.fromLuminance(
            [0, 255],
            width: 2,
            threshold: 200,
            dither: dither,
          ),
          throwsArgumentError,
        );
        expect(
          () => ReceiptImage.fromRgba(
            [0, 0, 0, 255],
            width: 1,
            threshold: 127,
            dither: dither,
          ),
          throwsArgumentError,
        );
        expect(
          ReceiptImage.fromLuminance(
            [0, 255],
            width: 2,
            threshold: 128,
            dither: dither,
          ).toRows(),
          ['#.'],
        );
      });

      test('checks the picture as without a dither', () {
        expect(
          () => ReceiptImage.fromLuminance([], width: 2, dither: dither),
          throwsArgumentError,
        );
        expect(
          () => ReceiptImage.fromLuminance([1, 2, 3], width: 2, dither: dither),
          throwsArgumentError,
        );
        expect(
          () => ReceiptImage.fromLuminance([0, 256], width: 2, dither: dither),
          throwsArgumentError,
        );
        expect(
          () => ReceiptImage.fromLuminance([0, -1], width: 2, dither: dither),
          throwsArgumentError,
        );
        expect(
          () => ReceiptImage.fromLuminance([0], width: 0, dither: dither),
          throwsRangeError,
        );
        expect(
          () => ReceiptImage.fromRgba([0, 0, 0], width: 1, dither: dither),
          throwsArgumentError,
        );
        expect(
          () =>
              ReceiptImage.fromRgba([0, 0, 300, 255], width: 1, dither: dither),
          throwsArgumentError,
        );
        expect(
          () => ReceiptImage.fromLuminance(
            [0],
            width: 1,
            threshold: 0,
            dither: dither,
          ),
          throwsRangeError,
        );
      });

      test('fromRgba dithers the grey of a colour', () {
        final greys = _noise(12 * 9, 11);
        final image = ReceiptImage.fromRgba(
          [
            for (final grey in greys) ...[grey, grey, grey, 255],
          ],
          width: 12,
          dither: dither,
        );
        expect(
          image.toRows(),
          ReceiptImage.fromLuminance(greys, width: 12, dither: dither).toRows(),
        );
      });

      test('fromRgba weighs red, green and blue', () {
        // 0.299, 0.587 and 0.114 of 255, rounded.
        const colours = {
          76: [255, 0, 0, 255],
          150: [0, 255, 0, 255],
          29: [0, 0, 255, 255],
        };
        for (final MapEntry(key: grey, value: colour) in colours.entries) {
          final image = ReceiptImage.fromRgba(
            [for (var i = 0; i < 64; i++) ...colour],
            width: 8,
            dither: dither,
          );
          expect(image.toRows(), _flat(grey, 8, dither).toRows());
        }
      });

      test('fromRgba counts a transparent dot as paper', () {
        final clear = ReceiptImage.fromRgba(
          [
            for (var i = 0; i < 64; i++) ...const [0, 0, 0, 0],
          ],
          width: 8,
          dither: dither,
        );
        expect(_blackDots(clear), 0);
        // Black at half alpha is the grey 127 over white paper.
        final half = ReceiptImage.fromRgba(
          [
            for (var i = 0; i < 64; i++) ...const [0, 0, 0, 128],
          ],
          width: 8,
          dither: dither,
        );
        expect(half.toRows(), _flat(127, 8, dither).toRows());
      });

      test('prints like every other image', () {
        final image = ReceiptImage.fromLuminance(
          _noise(16 * 4),
          width: 16,
          dither: dither,
        );
        final receipt = Receipt(width: 32)..image(image);
        expect(receipt.toLines(), ['[Image: 16 x 4 dots]']);
        final bytes = receipt.toEscPos();
        // ESC @, then GS v 0 with mode 0, two bytes a row, four rows.
        expect(bytes.sublist(0, 10), [
          0x1B, 0x40, 0x1D, 0x76, 0x30, 0, 2, 0, 4, 0, //
        ]);
        final dots = bytes.sublist(10, 18);
        for (var y = 0; y < 4; y++) {
          for (var x = 0; x < 16; x++) {
            final bit = dots[y * 2 + (x >> 3)] & (0x80 >> (x & 7)) != 0;
            expect(bit, image.isBlack(x, y));
          }
        }
      });
    });
  }
}
