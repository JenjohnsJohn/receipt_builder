import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

const _dithers = [ReceiptDither.floydSteinberg, ReceiptDither.ordered];

/// Values from 0 to 255 that follow no pattern but are the same on every
/// run.
List<int> _noise(int count, [int seed = 7]) {
  var state = seed;
  return [
    for (var i = 0; i < count; i++)
      (state = (state * 1103515245 + 12345) & 0x7FFFFFFF) >> 16 & 0xFF,
  ];
}

int _blackDots(ReceiptImage image) {
  var count = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (image.isBlack(x, y)) count++;
    }
  }
  return count;
}

/// The scaled picture worked out the long way: every value of the picture
/// is repeated until the picture is `width * newWidth` by
/// `height * newHeight` cells, and a dot is the sum of its block of
/// `width` by `height` cells. The average is that sum over
/// `width * height`.
List<int> _sums(List<int> values, int width, int newWidth, int newHeight) {
  final height = values.length ~/ width;
  return [
    for (var y = 0; y < newHeight; y++)
      for (var x = 0; x < newWidth; x++)
        () {
          var sum = 0;
          for (var v = y * height; v < (y + 1) * height; v++) {
            for (var u = x * width; u < (x + 1) * width; u++) {
              sum += values[(v ~/ newHeight) * width + u ~/ newWidth];
            }
          }
          return sum;
        }(),
  ];
}

int _newHeight(int width, int height, int newWidth) {
  final rows = (2 * height * newWidth + width) ~/ (2 * width);
  return rows < 1 ? 1 : rows;
}

/// Thousandths of a grey value over white paper, times 255, for every dot
/// of an RGBA picture.
List<int> _onPaper(List<int> bytes) => [
  for (var i = 0; i < bytes.length; i += 4)
    (299 * bytes[i] + 587 * bytes[i + 1] + 114 * bytes[i + 2]) * bytes[i + 3] +
        255000 * (255 - bytes[i + 3]),
];

/// Width, height and new width of pictures that are made smaller, larger,
/// by whole factors and by others.
const _sizes = [
  (8, 8, 4),
  (8, 4, 2),
  (9, 6, 3),
  (3, 3, 2),
  (5, 7, 3),
  (10, 3, 4),
  (7, 5, 6),
  (4, 4, 8),
  (3, 2, 9),
  (2, 3, 5),
  (5, 4, 7),
  (13, 11, 1),
  (1, 1, 6),
  (6, 1, 4),
  (1, 9, 2),
];

void main() {
  group('scaleTo on fromLuminance', () {
    test('halves a picture by averaging blocks of four', () {
      final image = ReceiptImage.fromLuminance(
        [
          0, 0, 255, 255, 0, 255, //
          0, 0, 255, 255, 255, 0, //
          127, 128, 128, 128, 129, 127, //
          128, 128, 128, 127, 128, 128, //
        ],
        width: 6,
        scaleTo: 3,
      );
      expect(image.width, 3);
      expect(image.height, 2);
      // 0, 255 and 127.5 in the first row; 127.75, 127.75 and 128 below.
      expect(image.toRows(), ['#.#', '##.']);
    });

    test('compares the unrounded average with the threshold', () {
      ReceiptImage pair(int a, int b, int threshold) =>
          ReceiptImage.fromLuminance(
            [a, b],
            width: 2,
            threshold: threshold,
            scaleTo: 1,
          );
      expect(pair(100, 101, 101).toRows(), ['#']);
      expect(pair(101, 101, 101).toRows(), ['.']);
      expect(pair(100, 101, 100).toRows(), ['.']);
      expect(pair(0, 255, 128).toRows(), ['#']);
      expect(pair(1, 255, 128).toRows(), ['.']);
    });

    test('doubles a picture by repeating its dots', () {
      final image = ReceiptImage.fromLuminance(
        [0, 255, 255, 255, 0, 0],
        width: 3,
        scaleTo: 6,
      );
      expect(image.toRows(), ['##....', '##....', '..####', '..####']);
    });

    test('mixes two values where a dot lies across both', () {
      // Three columns on two dots: the first dot is the first column and
      // half of the second, 2 parts to 1.
      ReceiptImage three(int a, int b, int c) =>
          ReceiptImage.fromLuminance([a, b, c], width: 3, scaleTo: 2);
      // (2 * 0 + 255) / 3 = 85 and (255 + 2 * 255) / 3 = 255.
      expect(three(0, 255, 255).toRows(), ['#.']);
      // (2 * 190 + 0) / 3 = 126.67 and (0 + 2 * 193) / 3 = 128.67.
      expect(three(190, 0, 193).toRows(), ['#.']);
      // (2 * 191 + 2) / 3 = 128 and (2 + 2 * 190) / 3 = 127.33.
      expect(three(191, 2, 190).toRows(), ['.#']);
    });

    test('with the width of the picture changes nothing', () {
      final greys = _noise(12 * 7);
      for (final threshold in [1, 60, 128, 255]) {
        expect(
          ReceiptImage.fromLuminance(
            greys,
            width: 12,
            threshold: threshold,
            scaleTo: 12,
          ).toRows(),
          ReceiptImage.fromLuminance(
            greys,
            width: 12,
            threshold: threshold,
          ).toRows(),
        );
      }
      for (final dither in _dithers) {
        expect(
          ReceiptImage.fromLuminance(
            greys,
            width: 12,
            dither: dither,
            scaleTo: 12,
          ).toRows(),
          ReceiptImage.fromLuminance(greys, width: 12, dither: dither).toRows(),
        );
      }
    });

    test('gives rows in proportion, to the nearest row', () {
      ReceiptImage scaled(int width, int height, int scaleTo) =>
          ReceiptImage.fromLuminance(
            List.filled(width * height, 0),
            width: width,
            scaleTo: scaleTo,
          );
      expect(scaled(600, 200, 384).height, 128);
      expect(scaled(4, 6, 2).height, 3);
      expect(scaled(10, 3, 5).height, 2, reason: '1.5 rows');
      expect(scaled(10, 3, 4).height, 1, reason: '1.2 rows');
      expect(scaled(3, 2, 384).height, 256);
      expect(scaled(7, 5, 3).height, 2, reason: '2.14 rows');
    });

    test('gives one row when the proportion is less than half a row', () {
      final image = ReceiptImage.fromLuminance(
        [0, 0, 0, 0, 255, 255, 255, 255, 255, 255],
        width: 10,
        scaleTo: 2,
      );
      expect(image.height, 1);
      // 0, 0, 0, 0, 255 gives 51 and the rest 255.
      expect(image.toRows(), ['#.']);
    });

    test('keeps black black and white white at every size', () {
      for (final (width, height, scaleTo) in _sizes) {
        for (final dither in ReceiptDither.values) {
          final black = ReceiptImage.fromLuminance(
            List.filled(width * height, 0),
            width: width,
            dither: dither,
            scaleTo: scaleTo,
          );
          final white = ReceiptImage.fromLuminance(
            List.filled(width * height, 255),
            width: width,
            dither: dither,
            scaleTo: scaleTo,
          );
          final reason = '$width x $height to $scaleTo, $dither';
          expect(black.width, scaleTo, reason: reason);
          expect(_blackDots(black), scaleTo * black.height, reason: reason);
          expect(_blackDots(white), 0, reason: reason);
        }
      }
    });

    test('is the average of the cells a dot covers, at every size', () {
      for (final (width, height, scaleTo) in _sizes) {
        final greys = _noise(width * height, width * 31 + scaleTo);
        final rows = _newHeight(width, height, scaleTo);
        final sums = _sums(greys, width, scaleTo, rows);
        final area = width * height;
        for (final threshold in [40, 128, 129, 200]) {
          final image = ReceiptImage.fromLuminance(
            greys,
            width: width,
            threshold: threshold,
            scaleTo: scaleTo,
          );
          expect(image.height, rows);
          expect(image.toRows(), [
            for (var y = 0; y < rows; y++)
              [
                for (var x = 0; x < scaleTo; x++)
                  sums[y * scaleTo + x] < threshold * area ? '#' : '.',
              ].join(),
          ], reason: '$width x $height to $scaleTo, threshold $threshold');
        }
      }
    });

    test('dithers the averages, rounded to whole grey values', () {
      for (final (width, height, scaleTo) in _sizes) {
        final greys = _noise(width * height, width * 17 + scaleTo);
        final rows = _newHeight(width, height, scaleTo);
        final area = width * height;
        final averages = [
          for (final sum in _sums(greys, width, scaleTo, rows))
            (2 * sum + area) ~/ (2 * area),
        ];
        for (final dither in _dithers) {
          expect(
            ReceiptImage.fromLuminance(
              greys,
              width: width,
              dither: dither,
              scaleTo: scaleTo,
            ).toRows(),
            ReceiptImage.fromLuminance(
              averages,
              width: scaleTo,
              dither: dither,
            ).toRows(),
            reason: '$width x $height to $scaleTo, $dither',
          );
        }
      }
    });

    test('rounds half a grey value up before a dither', () {
      // 127.5 is dithered as 128. With the ordered dither the dot at the
      // top left is black below 7.97 only, and the one beside it below
      // 135.47, so one dot says little; the pattern of a tile says which
      // grey it was.
      List<String> tile(List<int> greys, int width, {int? scaleTo}) =>
          ReceiptImage.fromLuminance(
            greys,
            width: width,
            dither: ReceiptDither.ordered,
            scaleTo: scaleTo,
          ).toRows();
      final half = [
        for (var i = 0; i < 32; i++) ...[127, 128],
      ];
      expect(tile(half, 8, scaleTo: 4), tile(List.filled(16, 128), 4));
      final below = [
        for (var i = 0; i < 32; i++) ...[119, 120],
      ];
      expect(tile(below, 8, scaleTo: 4), tile(List.filled(16, 120), 4));
      expect(
        tile(List.filled(16, 120), 4),
        isNot(tile(List.filled(16, 119), 4)),
        reason: '119 and 120 are different patterns, so the test can fail',
      );
    });

    test('keeps a thin line as a lighter one', () {
      // One black row in eight: 223 after scaling to an eighth.
      final greys = [
        for (var y = 0; y < 16; y++)
          for (var x = 0; x < 64; x++) y % 8 == 3 ? 0 : 255,
      ];
      ReceiptImage line({int threshold = 128, ReceiptDither? dither}) =>
          ReceiptImage.fromLuminance(
            greys,
            width: 64,
            threshold: threshold,
            dither: dither ?? ReceiptDither.none,
            scaleTo: 8,
          );
      expect(line().height, 2);
      expect(_blackDots(line()), 0);
      expect(_blackDots(line(threshold: 224)), 16);
      expect(_blackDots(line(threshold: 223)), 0);
      // An eighth of 16 dots in the ordered pattern.
      expect(_blackDots(line(dither: ReceiptDither.ordered)), 2);
      // The same dots as a flat 223 of that size.
      expect(
        line(dither: ReceiptDither.floydSteinberg).toRows(),
        ReceiptImage.fromLuminance(
          List.filled(16, 223),
          width: 8,
          dither: ReceiptDither.floydSteinberg,
        ).toRows(),
      );
    });

    test('does not change the picture it was given', () {
      final greys = _noise(40);
      final before = [...greys];
      ReceiptImage.fromLuminance(greys, width: 8, scaleTo: 5);
      expect(greys, before);
    });

    test('throws for a width below one dot', () {
      for (final scaleTo in [0, -1, -384]) {
        expect(
          () =>
              ReceiptImage.fromLuminance([0, 255], width: 2, scaleTo: scaleTo),
          throwsA(isA<RangeError>().having((e) => e.name, 'name', 'scaleTo')),
        );
      }
    });

    test('throws for more dots than a row of the command can hold', () {
      expect(
        () => ReceiptImage.fromLuminance(
          [0, 255],
          width: 2,
          scaleTo: 0xFFFF * 8 + 1,
        ),
        throwsRangeError,
      );
    });

    test('still checks the picture', () {
      expect(
        () => ReceiptImage.fromLuminance([0, 256, 0, 0], width: 2, scaleTo: 1),
        throwsA(
          isA<ArgumentError>().having((e) => e.name, 'name', 'pixels[1]'),
        ),
      );
      expect(
        () => ReceiptImage.fromLuminance([0, 0, 0], width: 2, scaleTo: 1),
        throwsArgumentError,
      );
      expect(
        () => ReceiptImage.fromLuminance([], width: 2, scaleTo: 1),
        throwsArgumentError,
      );
      expect(
        () => ReceiptImage.fromLuminance(
          [0, 0],
          width: 2,
          threshold: 0,
          scaleTo: 1,
        ),
        throwsRangeError,
      );
    });

    test('still refuses a dither with a threshold', () {
      for (final dither in _dithers) {
        expect(
          () => ReceiptImage.fromLuminance(
            [0, 255],
            width: 2,
            threshold: 100,
            dither: dither,
            scaleTo: 1,
          ),
          throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'threshold'),
          ),
        );
      }
    });
  });

  group('scaleTo on fromRgba', () {
    List<int> grey(int value, [int alpha = 255]) => [
      value,
      value,
      value,
      alpha,
    ];

    test('averages the grey on paper', () {
      ReceiptImage pair(List<int> a, List<int> b, {int threshold = 128}) =>
          ReceiptImage.fromRgba(
            [...a, ...b],
            width: 2,
            threshold: threshold,
            scaleTo: 1,
          );
      // Black and white: 127.5.
      expect(pair(grey(0), grey(255)).toRows(), ['#']);
      expect(pair(grey(1), grey(255)).toRows(), ['.']);
      // Black and nothing: the paper shows, 127.5 again.
      expect(pair(grey(0), grey(0, 0)).toRows(), ['#']);
      expect(pair(grey(0), grey(0, 0), threshold: 127).toRows(), ['.']);
      // Black with alpha 128 is 127 over paper; with white, 191.
      expect(pair(grey(0, 128), grey(255), threshold: 192).toRows(), ['#']);
      expect(pair(grey(0, 128), grey(255), threshold: 191).toRows(), ['.']);
      // With alpha 127 it is 128, and 191.5 with white.
      expect(pair(grey(0, 127), grey(255), threshold: 192).toRows(), ['#']);
      expect(pair(grey(0, 126), grey(255), threshold: 192).toRows(), ['.']);
    });

    test('weighs the colours before it averages', () {
      // Pure green is 149.685 and pure blue 29.07: together 89.3775.
      final image = ReceiptImage.fromRgba(
        [0, 255, 0, 255, 0, 0, 255, 255],
        width: 2,
        threshold: 90,
        scaleTo: 1,
      );
      expect(image.toRows(), ['#']);
      expect(
        ReceiptImage.fromRgba(
          [0, 255, 0, 255, 0, 0, 255, 255],
          width: 2,
          threshold: 89,
          scaleTo: 1,
        ).toRows(),
        ['.'],
      );
    });

    test('with the width of the picture changes nothing', () {
      final bytes = _noise(9 * 5 * 4, 3);
      for (final threshold in [1, 90, 128, 255]) {
        expect(
          ReceiptImage.fromRgba(
            bytes,
            width: 9,
            threshold: threshold,
            scaleTo: 9,
          ).toRows(),
          ReceiptImage.fromRgba(bytes, width: 9, threshold: threshold).toRows(),
        );
      }
      for (final dither in _dithers) {
        expect(
          ReceiptImage.fromRgba(
            bytes,
            width: 9,
            dither: dither,
            scaleTo: 9,
          ).toRows(),
          ReceiptImage.fromRgba(bytes, width: 9, dither: dither).toRows(),
        );
      }
    });

    test('is the average of the cells a dot covers, at every size', () {
      for (final (width, height, scaleTo) in _sizes) {
        final bytes = _noise(width * height * 4, width * 13 + scaleTo);
        final rows = _newHeight(width, height, scaleTo);
        final sums = _sums(_onPaper(bytes), width, scaleTo, rows);
        final whole = 255000 * width * height;
        for (final threshold in [60, 128, 190]) {
          expect(
            ReceiptImage.fromRgba(
              bytes,
              width: width,
              threshold: threshold,
              scaleTo: scaleTo,
            ).toRows(),
            [
              for (var y = 0; y < rows; y++)
                [
                  for (var x = 0; x < scaleTo; x++)
                    sums[y * scaleTo + x] < threshold * whole ? '#' : '.',
                ].join(),
            ],
            reason: '$width x $height to $scaleTo, threshold $threshold',
          );
        }
        final averages = [
          for (final sum in sums) (2 * sum + whole) ~/ (2 * whole),
        ];
        for (final dither in _dithers) {
          expect(
            ReceiptImage.fromRgba(
              bytes,
              width: width,
              dither: dither,
              scaleTo: scaleTo,
            ).toRows(),
            ReceiptImage.fromLuminance(
              averages,
              width: scaleTo,
              dither: dither,
            ).toRows(),
            reason: '$width x $height to $scaleTo, $dither',
          );
        }
      }
    });

    test('gives the dots of the same picture in grey values', () {
      final greys = _noise(11 * 6, 5);
      final bytes = [for (final value in greys) ...grey(value)];
      for (final dither in ReceiptDither.values) {
        expect(
          ReceiptImage.fromRgba(
            bytes,
            width: 11,
            dither: dither,
            scaleTo: 4,
          ).toRows(),
          ReceiptImage.fromLuminance(
            greys,
            width: 11,
            dither: dither,
            scaleTo: 4,
          ).toRows(),
        );
      }
    });

    test('throws for a width below one dot and still checks the bytes', () {
      expect(
        () => ReceiptImage.fromRgba(grey(0), width: 1, scaleTo: 0),
        throwsA(isA<RangeError>().having((e) => e.name, 'name', 'scaleTo')),
      );
      expect(
        () => ReceiptImage.fromRgba([0, 0, 300, 255], width: 1, scaleTo: 2),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'bytes[2]')),
      );
      expect(
        () => ReceiptImage.fromRgba([0, 0, 0], width: 1, scaleTo: 2),
        throwsArgumentError,
      );
      expect(
        () => ReceiptImage.fromRgba(
          grey(0),
          width: 1,
          threshold: 100,
          dither: ReceiptDither.ordered,
          scaleTo: 2,
        ),
        throwsA(
          isA<ArgumentError>().having((e) => e.name, 'name', 'threshold'),
        ),
      );
    });
  });

  group('a scaled image on a receipt', () {
    test('is placed and sent with its new size', () {
      final logo = ReceiptImage.fromLuminance(
        List.filled(600 * 200, 0),
        width: 600,
        scaleTo: 384,
      );
      final receipt = Receipt(width: 32)..image(logo, paperDots: 384);
      expect(receipt.toText(), contains('[Image: 384 x 128 dots]'));
      final bytes = receipt.toEscPos();
      final at = bytes.indexOf(0x76);
      // GS v 0, mode, 48 bytes in a row, 128 rows.
      expect(bytes.sublist(at - 1, at + 7), [
        0x1D,
        0x76,
        0x30,
        0,
        48,
        0,
        128,
        0,
      ]);
    });

    test('fits paper that the picture itself is too wide for', () {
      final greys = List.filled(400 * 10, 0);
      expect(
        () => Receipt(
          width: 32,
        ).image(ReceiptImage.fromLuminance(greys, width: 400), paperDots: 384),
        throwsArgumentError,
      );
      Receipt(width: 32).image(
        ReceiptImage.fromLuminance(greys, width: 400, scaleTo: 384),
        align: ReceiptAlign.center,
        paperDots: 384,
      );
    });
  });
}
