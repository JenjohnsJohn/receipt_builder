import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Values from 0 to 255 that follow no pattern but are the same on every
/// run.
List<int> _noise(int count, [int seed = 23]) {
  var state = seed;
  return [
    for (var i = 0; i < count; i++)
      (state = (state * 1103515245 + 12345) & 0x7FFFFFFF) >> 16 & 0xFF,
  ];
}

/// Every value turned around by hand: what `invert:` is said to see.
List<int> _negative(List<int> pixels) => [for (final v in pixels) 255 - v];

/// The colours turned around and the alpha kept.
List<int> _negativeRgba(List<int> bytes) => [
  for (var i = 0; i < bytes.length; i++) i % 4 == 3 ? bytes[i] : 255 - bytes[i],
];

/// RGBA bytes of a picture drawn with characters: `#` is [ink], every
/// other character [ground].
List<int> _rgba(List<String> rows, List<int> ink, List<int> ground) => [
  for (final row in rows)
    for (final unit in row.codeUnits) ...(unit == 0x23 ? ink : ground),
];

/// The rows with black and white changed over.
List<String> _flipped(List<String> rows) => [
  for (final row in rows)
    String.fromCharCodes([
      for (final unit in row.codeUnits) unit == 0x23 ? 0x2E : 0x23,
    ]),
];

const _mark = ['..#..', '.###.', '#####', '.###.', '..#..'];

const _white = [255, 255, 255, 255];
const _black = [0, 0, 0, 255];
const _clear = [255, 255, 255, 0];

void main() {
  group('fromLuminance with invert', () {
    test('a light mark on a dark ground prints as a dark mark', () {
      final pixels = [
        for (final row in _mark)
          for (final unit in row.codeUnits) unit == 0x23 ? 240 : 15,
      ];
      expect(
        ReceiptImage.fromLuminance(pixels, width: 5).toRows(),
        _flipped(_mark),
      );
      expect(
        ReceiptImage.fromLuminance(pixels, width: 5, invert: true).toRows(),
        _mark,
      );
    });

    test('is off by default', () {
      final pixels = _noise(12 * 7);
      expect(
        ReceiptImage.fromLuminance(pixels, width: 12).toRows(),
        ReceiptImage.fromLuminance(pixels, width: 12, invert: false).toRows(),
      );
    });

    test('every value counts as 255 less itself, at the borders too', () {
      // 0 and 255 change places; 127 and 128 are the pair in the middle.
      final image = ReceiptImage.fromLuminance(
        [0, 127, 128, 255],
        width: 4,
        invert: true,
      );
      expect(image.toRows(), ['..##']);
      expect(
        ReceiptImage.fromLuminance([0, 127, 128, 255], width: 4).toRows(),
        ['##..'],
      );
    });

    test('with the default threshold every dot changes colour', () {
      final pixels = _noise(19 * 11);
      expect(
        ReceiptImage.fromLuminance(pixels, width: 19, invert: true).toRows(),
        _flipped(ReceiptImage.fromLuminance(pixels, width: 19).toRows()),
      );
    });

    test('another threshold is applied to the turned values', () {
      // Black below 200 of the negative: every value above 55.
      final image = ReceiptImage.fromLuminance(
        [55, 56, 0, 255],
        width: 4,
        threshold: 200,
        invert: true,
      );
      expect(image.toRows(), ['.#.#']);
    });

    for (final threshold in [1, 60, 128, 200, 255]) {
      test('gives the dots of the negative, threshold $threshold', () {
        for (final (width, height, seed) in [
          (1, 1, 3),
          (9, 4, 5),
          (33, 12, 7),
        ]) {
          final pixels = _noise(width * height, seed);
          expect(
            ReceiptImage.fromLuminance(
              pixels,
              width: width,
              threshold: threshold,
              invert: true,
            ).toRows(),
            ReceiptImage.fromLuminance(
              _negative(pixels),
              width: width,
              threshold: threshold,
            ).toRows(),
            reason: '$width x $height',
          );
        }
      });
    }

    for (final dither in ReceiptDither.values) {
      test('gives the dots of the negative with ${dither.name}', () {
        final pixels = _noise(40 * 13, 29);
        expect(
          ReceiptImage.fromLuminance(
            pixels,
            width: 40,
            dither: dither,
            invert: true,
          ).toRows(),
          ReceiptImage.fromLuminance(
            _negative(pixels),
            width: 40,
            dither: dither,
          ).toRows(),
        );
      });

      for (final scaleTo in [5, 40, 64]) {
        test('gives the dots of the negative with ${dither.name} '
            'scaled to $scaleTo', () {
          final pixels = _noise(40 * 13, 31);
          expect(
            ReceiptImage.fromLuminance(
              pixels,
              width: 40,
              dither: dither,
              scaleTo: scaleTo,
              invert: true,
            ).toRows(),
            ReceiptImage.fromLuminance(
              _negative(pixels),
              width: 40,
              dither: dither,
              scaleTo: scaleTo,
            ).toRows(),
          );
        });
      }
    }

    test('a value outside 0 to 255 still throws and is named', () {
      for (final bad in [-1, 256]) {
        expect(
          () => ReceiptImage.fromLuminance([0, bad], width: 2, invert: true),
          throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'pixels[1]'),
          ),
        );
        expect(
          () => ReceiptImage.fromLuminance(
            [0, bad],
            width: 2,
            scaleTo: 4,
            invert: true,
          ),
          throwsA(
            isA<ArgumentError>().having((e) => e.name, 'name', 'pixels[1]'),
          ),
        );
      }
    });

    test('a dither with another threshold still throws', () {
      expect(
        () => ReceiptImage.fromLuminance(
          [0, 255],
          width: 2,
          threshold: 100,
          dither: ReceiptDither.ordered,
          invert: true,
        ),
        throwsArgumentError,
      );
    });
  });

  group('fromRgba with invert', () {
    test('white on transparent: nothing as it is, the mark when inverted', () {
      final bytes = _rgba(_mark, _white, _clear);
      expect(
        ReceiptImage.fromRgba(bytes, width: 5).toRows(),
        List.filled(5, '.....'),
      );
      expect(
        ReceiptImage.fromRgba(bytes, width: 5, invert: true).toRows(),
        _mark,
      );
    });

    test('white on black: a block with a hole as it is, the mark when '
        'inverted', () {
      final bytes = _rgba(_mark, _white, _black);
      expect(ReceiptImage.fromRgba(bytes, width: 5).toRows(), _flipped(_mark));
      expect(
        ReceiptImage.fromRgba(bytes, width: 5, invert: true).toRows(),
        _mark,
      );
    });

    test('a transparent dot stays paper whatever its colour', () {
      // Picture tools leave black, white or anything else under alpha 0.
      for (final hidden in [0, 90, 255]) {
        final bytes = _rgba(_mark, _white, [hidden, hidden, hidden, 0]);
        expect(
          ReceiptImage.fromRgba(bytes, width: 5, invert: true).toRows(),
          _mark,
          reason: 'colour $hidden under alpha 0',
        );
      }
    });

    test('is not the same as changing every dot over', () {
      final bytes = _rgba(_mark, _white, _clear);
      expect(
        ReceiptImage.fromRgba(bytes, width: 5, invert: true).toRows(),
        isNot(_flipped(ReceiptImage.fromRgba(bytes, width: 5).toRows())),
      );
    });

    test('is off by default', () {
      final bytes = _noise(4 * 9 * 5, 37);
      expect(
        ReceiptImage.fromRgba(bytes, width: 9).toRows(),
        ReceiptImage.fromRgba(bytes, width: 9, invert: false).toRows(),
      );
    });

    test('white that is half transparent is half as dark', () {
      // Inverted white is black; at alpha 128 it is grey 127 on paper,
      // black by one, and at alpha 127 grey 128, white by one.
      expect(
        ReceiptImage.fromRgba(
          [255, 255, 255, 128, 255, 255, 255, 127],
          width: 2,
          invert: true,
        ).toRows(),
        ['#.'],
      );
    });

    test('a colour is turned part by part', () {
      // Pure blue is dark (grey 29) and prints black; its negative is
      // yellow (grey 226) and does not.
      expect(ReceiptImage.fromRgba([0, 0, 255, 255], width: 1).toRows(), ['#']);
      expect(
        ReceiptImage.fromRgba(
          [0, 0, 255, 255],
          width: 1,
          invert: true,
        ).toRows(),
        ['.'],
      );
    });

    for (final dither in ReceiptDither.values) {
      for (final scaleTo in [null, 6, 21, 50]) {
        test('gives the dots of the colours turned around, ${dither.name}'
            '${scaleTo == null ? '' : ' scaled to $scaleTo'}', () {
          final bytes = _noise(4 * 21 * 10, 41);
          expect(
            ReceiptImage.fromRgba(
              bytes,
              width: 21,
              dither: dither,
              scaleTo: scaleTo,
              invert: true,
            ).toRows(),
            ReceiptImage.fromRgba(
              _negativeRgba(bytes),
              width: 21,
              dither: dither,
              scaleTo: scaleTo,
            ).toRows(),
          );
        });
      }
    }

    test('gives the dots of the colours turned around at other '
        'thresholds', () {
      final bytes = _noise(4 * 21 * 10, 43);
      for (final threshold in [1, 77, 200, 255]) {
        expect(
          ReceiptImage.fromRgba(
            bytes,
            width: 21,
            threshold: threshold,
            invert: true,
          ).toRows(),
          ReceiptImage.fromRgba(
            _negativeRgba(bytes),
            width: 21,
            threshold: threshold,
          ).toRows(),
          reason: 'threshold $threshold',
        );
      }
    });

    test('a value outside 0 to 255 still throws and is named', () {
      expect(
        () => ReceiptImage.fromRgba([0, 0, 256, 255], width: 1, invert: true),
        throwsA(isA<ArgumentError>().having((e) => e.name, 'name', 'bytes[2]')),
      );
    });
  });

  test('an inverted logo goes into a receipt like any other image', () {
    final logo = ReceiptImage.fromRgba(
      _rgba(_mark, _white, _clear),
      width: 5,
      invert: true,
    );
    final receipt = Receipt(width: 32)..image(logo);
    expect(receipt.toLines(), ['[Image: 5 x 5 dots]']);
    expect(
      receipt.toEscPos().sublist(2),
      (Receipt(
        width: 32,
      )..image(ReceiptImage.fromRows(_mark))).toEscPos().sublist(2),
    );
  });
}
