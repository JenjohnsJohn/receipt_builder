import 'dart:typed_data';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Values from 0 to 255 that follow no pattern but are the same on every
/// run.
List<int> _noise(int count, int seed) {
  var state = seed;
  return [
    for (var i = 0; i < count; i++)
      (state = (state * 1103515245 + 12345) & 0x7FFFFFFF) >> 16 & 0xFF,
  ];
}

/// A picture with few black dots, so that whole rows and columns at its
/// edges are often white.
ReceiptImage _sparse(int width, int height, int seed) =>
    ReceiptImage.fromLuminance(
      _noise(width * height, seed),
      width: width,
      threshold: 12,
    );

/// The bytes a printer gets for [image] alone, without the reset in front.
Uint8List _bytes(ReceiptImage image) =>
    (Receipt()..image(image)).toEscPos().sublist(2);

/// A second, slow reading of `trimmed`, on the rows of characters: drop
/// the rows without a `#` at both ends, then the columns, then put the
/// margin around what is left.
List<String> _slowTrim(List<String> rows, int margin) {
  var kept = [...rows];
  while (kept.isNotEmpty && !kept.first.contains('#')) {
    kept.removeAt(0);
  }
  while (kept.isNotEmpty && !kept.last.contains('#')) {
    kept.removeLast();
  }
  if (kept.isEmpty) return rows;
  while (kept.every((row) => row.startsWith('.'))) {
    kept = [for (final row in kept) row.substring(1)];
  }
  while (kept.every((row) => row.endsWith('.'))) {
    kept = [for (final row in kept) row.substring(0, row.length - 1)];
  }
  final side = '.' * margin;
  final blank = '.' * (kept.first.length + 2 * margin);
  return [
    for (var i = 0; i < margin; i++) blank,
    for (final row in kept) '$side$row$side',
    for (var i = 0; i < margin; i++) blank,
  ];
}

void main() {
  final logo = ReceiptImage.fromRows([
    '............',
    '............',
    '....###.....',
    '...#...#....',
    '...#...#....',
    '....###.....',
    '............',
  ]);

  group('white edges', () {
    test('go on all four sides, and the picture stays', () {
      final trimmed = logo.trimmed();
      expect(trimmed.toRows(), ['.###.', '#...#', '#...#', '.###.']);
      expect(trimmed.width, 5);
      expect(trimmed.height, 4);
    });

    test('white rows and columns inside the picture stay', () {
      final image = ReceiptImage.fromRows([
        '.......',
        '.#...#.',
        '.......',
        '.......',
        '.#...#.',
        '.......',
      ]);
      expect(image.trimmed().toRows(), ['#...#', '.....', '.....', '#...#']);
    });

    test('one side at a time', () {
      expect(ReceiptImage.fromRows(['...', '###']).trimmed().toRows(), ['###']);
      expect(ReceiptImage.fromRows(['###', '...']).trimmed().toRows(), ['###']);
      expect(ReceiptImage.fromRows(['.#', '.#']).trimmed().toRows(), [
        '#',
        '#',
      ]);
      expect(ReceiptImage.fromRows(['#.', '#.']).trimmed().toRows(), [
        '#',
        '#',
      ]);
    });

    test('a single black dot is left alone', () {
      for (var y = 0; y < 5; y++) {
        for (var x = 0; x < 19; x++) {
          final rows = [
            for (var row = 0; row < 5; row++)
              [
                for (var column = 0; column < 19; column++)
                  row == y && column == x ? '#' : '.',
              ].join(),
          ];
          final trimmed = ReceiptImage.fromRows(rows).trimmed();
          expect(trimmed.toRows(), ['#'], reason: 'dot at $x, $y');
        }
      }
    });

    test('the dot in the corners decides, not the one before it', () {
      final image = ReceiptImage.fromRows([
        '#........',
        '.........',
        '........#',
      ]);
      expect(image.trimmed(), same(image));
      final inner = ReceiptImage.fromRows([
        '..........',
        '.#........',
        '..........',
        '........#.',
        '..........',
      ]);
      expect(inner.trimmed().toRows(), ['#.......', '........', '.......#']);
    });
  });

  group('margin', () {
    test('is the white edge the result has on every side', () {
      expect(logo.trimmed(margin: 1).toRows(), [
        '.......',
        '..###..',
        '.#...#.',
        '.#...#.',
        '..###..',
        '.......',
      ]);
    });

    test('can be wider than the edge the picture had', () {
      final dot = ReceiptImage.fromRows(['#']);
      final framed = dot.trimmed(margin: 3);
      expect(framed.width, 7);
      expect(framed.height, 7);
      expect(framed.isBlack(3, 3), isTrue);
      expect(framed.toRows().join().replaceAll('.', ''), '#');
    });

    test('evens out an edge that is wider on one side', () {
      final offCentre = ReceiptImage.fromRows([
        '..........',
        '.##.......',
        '.##.......',
      ]);
      expect(offCentre.trimmed(margin: 2).toRows(), [
        '......',
        '......',
        '..##..',
        '..##..',
        '......',
        '......',
      ]);
    });

    test('a negative one throws', () {
      expect(
        () => logo.trimmed(margin: -1),
        throwsA(isA<RangeError>().having((e) => e.name, 'name', 'margin')),
      );
    });

    test('zero is the default', () {
      expect(logo.trimmed(margin: 0).toRows(), logo.trimmed().toRows());
    });
  });

  group('what is given back', () {
    test('the image itself when nothing would change', () {
      final tight = ReceiptImage.fromRows(['#.#', '...', '#.#']);
      expect(tight.trimmed(), same(tight));
      final framed = tight.trimmed(margin: 2);
      expect(framed, isNot(same(tight)));
      expect(framed.trimmed(margin: 2), same(framed));
      expect(framed.trimmed(margin: 1), isNot(same(framed)));
      expect(framed.trimmed(margin: 3), isNot(same(framed)));
    });

    test('an edge of the right size on the wrong side is not "nothing"', () {
      // 2 white columns left and none right: as wide as a margin of 1 on
      // both sides, and not the same image.
      final shifted = ReceiptImage.fromRows(['...', '..#', '...']);
      final trimmed = shifted.trimmed(margin: 1);
      expect(trimmed, isNot(same(shifted)));
      expect(trimmed.toRows(), ['...', '.#.', '...']);
      final lifted = ReceiptImage.fromRows(['.#.', '...', '...']);
      expect(lifted.trimmed(margin: 1).toRows(), ['...', '.#.', '...']);
    });

    test('the image it is called on stays as it is', () {
      final before = logo.toRows();
      final bytes = _bytes(logo);
      logo.trimmed();
      logo.trimmed(margin: 4);
      expect(logo.toRows(), before);
      expect(_bytes(logo), bytes);
    });

    test('an image without a black dot comes back as it is', () {
      final blank = ReceiptImage.fromRows(['....', '....']);
      expect(blank.trimmed(), same(blank));
      expect(blank.trimmed(margin: 5), same(blank));
    });

    test('trimming twice is trimming once', () {
      final once = logo.trimmed();
      expect(once.trimmed(), same(once));
    });
  });

  group('isBlank', () {
    test('true without a black dot, false with one', () {
      expect(ReceiptImage.fromRows(['.']).isBlank, isTrue);
      expect(ReceiptImage.fromRows(['.........', '.........']).isBlank, isTrue);
      expect(ReceiptImage.fromRows(['#']).isBlank, isFalse);
      expect(logo.isBlank, isFalse);
    });

    test('finds a single dot wherever it is', () {
      for (var y = 0; y < 3; y++) {
        for (var x = 0; x < 17; x++) {
          final rows = [
            for (var row = 0; row < 3; row++)
              [
                for (var column = 0; column < 17; column++)
                  row == y && column == x ? '#' : '.',
              ].join(),
          ];
          expect(ReceiptImage.fromRows(rows).isBlank, isFalse);
        }
      }
    });

    test('a logo lighter than the threshold, and one that is not', () {
      final pale = List.filled(64, 200);
      expect(ReceiptImage.fromLuminance(pale, width: 8).isBlank, isTrue);
      expect(
        ReceiptImage.fromLuminance(pale, width: 8, threshold: 201).isBlank,
        isFalse,
      );
    });

    test('white on transparent is blank until it is inverted', () {
      final white = [
        for (var i = 0; i < 16; i++) ...[255, 255, 255, i == 5 ? 255 : 0],
      ];
      expect(ReceiptImage.fromRgba(white, width: 4).isBlank, isTrue);
      final inverted = ReceiptImage.fromRgba(white, width: 4, invert: true);
      expect(inverted.isBlank, isFalse);
      expect(inverted.trimmed().toRows(), ['#']);
    });

    test('stays what it was through a turn and a trim', () {
      final blank = ReceiptImage.fromRows(['.....', '.....', '.....']);
      expect(blank.rotated().isBlank, isTrue);
      expect(logo.rotated().isBlank, isFalse);
      expect(logo.trimmed().isBlank, isFalse);
    });
  });

  group('against a slow second reading', () {
    // Sizes around the byte borders of a row.
    const sizes = [(1, 1), (7, 3), (8, 8), (9, 5), (16, 4), (17, 9), (33, 12)];
    for (final (width, height) in sizes) {
      test('$width x $height, 40 pictures, margins 0 to 2', () {
        var trimmedSome = 0;
        for (var seed = 1; seed <= 40; seed++) {
          final image = _sparse(width, height, seed * 7919 + width);
          final rows = image.toRows();
          for (var margin = 0; margin <= 2; margin++) {
            final trimmed = image.trimmed(margin: margin);
            final expected = _slowTrim(rows, margin);
            expect(trimmed.toRows(), expected, reason: 'seed $seed');
            if (trimmed.width != image.width + 2 * margin ||
                trimmed.height != image.height + 2 * margin) {
              trimmedSome++;
            }
          }
        }
        // The pictures are sparse enough for the test to mean something.
        if (width * height > 8) expect(trimmedSome, greaterThan(10));
      });
    }

    test('the black dots are the same number before and after', () {
      for (var seed = 1; seed <= 30; seed++) {
        final image = _sparse(21, 13, seed);
        int black(ReceiptImage i) => i.toRows().join().split('#').length - 1;
        expect(black(image.trimmed(margin: seed % 4)), black(image));
      }
    });
  });

  group('on the way to the printer', () {
    test('the bytes are those of the same dots made from rows', () {
      for (var seed = 1; seed <= 20; seed++) {
        final image = _sparse(19, 11, seed);
        for (final margin in [0, 1, 5]) {
          final trimmed = image.trimmed(margin: margin);
          expect(
            _bytes(trimmed),
            _bytes(ReceiptImage.fromRows(trimmed.toRows())),
            reason: 'seed $seed, margin $margin',
          );
        }
      }
    });

    test('fewer rows are sent', () {
      // GS v 0 m xL xH yL yH: 5 bytes across become 1, 7 rows become 4.
      expect(_bytes(logo).sublist(0, 8), [0x1D, 0x76, 0x30, 0, 2, 0, 7, 0]);
      final bytes = _bytes(logo.trimmed());
      expect(bytes, [0x1D, 0x76, 0x30, 0, 1, 0, 4, 0, 0x70, 0x88, 0x88, 0x70]);
    });

    test('a trimmed logo is centred by its black dots', () {
      final offCentre = ReceiptImage.fromRows(['##......', '##......']);
      final receipt = Receipt()
        ..image(offCentre.trimmed(), align: ReceiptAlign.center, paperDots: 16);
      // 7 white dots, 2 black, 7 white.
      expect(receipt.toEscPos().sublist(10), [0x01, 0x80, 0x01, 0x80]);
      expect(receipt.toText(), contains('2 x 2 dots'));
    });

    test('a turned image can be trimmed, and a trimmed one turned', () {
      final a = logo.rotated().trimmed().toRows();
      final b = logo.trimmed().rotated().toRows();
      expect(a, b);
      expect(a, ['.##.', '#..#', '#..#', '#..#', '.##.']);
    });

    test('toString has the new size', () {
      expect(logo.trimmed().toString(), 'ReceiptImage(5 x 4)');
    });
  });
}
