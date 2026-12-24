import 'dart:typed_data';

import 'layout.dart';

/// The most rows one `GS v 0` command carries here. Epson's command
/// reference gives 2303 dots as the vertical limit of most models; a taller
/// image is sent as several commands one after the other; each feeds
/// exactly the paper its rows need.
const imageBandRows = 2303;

/// A picture in black and white for [Receipt.image], for example a logo.
///
/// A thermal printer has no grey: every dot is burnt or left alone. So an
/// image here is a grid of dots that are black or white, and the three
/// constructors differ only in where the dots come from: rows of
/// characters, grey values, or the RGBA bytes of a decoded picture.
///
/// ```dart
/// final cup = ReceiptImage.fromRows([
///   '..######..',
///   '..#....###',
///   '..#....#.#',
///   '..#....###',
///   '..######..',
///   '##########',
/// ]);
/// ```
///
/// One dot of the image is one dot of the printer, about an eighth of a
/// millimetre on common models (203 dpi). Scale a picture to the dots it
/// should take on paper before it comes here.
final class ReceiptImage {
  ReceiptImage._(this.width, this.height, this._bits);

  /// An image drawn with characters, one string per row of dots: a space
  /// or a `.` is white, every other character is black.
  ///
  /// For small marks kept in the source code, and for tests. The image is
  /// as wide as the longest row; shorter rows are white to the right.
  ///
  /// Throws an [ArgumentError] when there is no row or no row has a
  /// character.
  factory ReceiptImage.fromRows(List<String> rows) {
    var width = 0;
    for (final row in rows) {
      if (row.length > width) width = row.length;
    }
    if (width == 0) {
      throw ArgumentError.value(rows, 'rows', 'Needs at least one dot');
    }
    final image = ReceiptImage._blank(width, rows.length);
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y].codeUnits;
      for (var x = 0; x < row.length; x++) {
        if (row[x] != 0x20 && row[x] != 0x2E) image._set(x, y);
      }
    }
    return image;
  }

  /// An image from grey values, one per dot from 0 (black) to 255 (white),
  /// row by row from the top left. [width] is the number of dots in a row.
  ///
  /// A dot is black when its value is below [threshold]. A logo in black
  /// on white is right with the default; raise it when thin grey lines go
  /// missing.
  ///
  /// Throws an [ArgumentError] when [pixels] is empty, is not a whole
  /// number of rows or has a value outside 0 to 255, and a [RangeError]
  /// for a [width] below 1 or a [threshold] outside 1 to 255.
  factory ReceiptImage.fromLuminance(
    List<int> pixels, {
    required int width,
    int threshold = 128,
  }) {
    final height = _rows(pixels.length, width, 1, 'pixels');
    RangeError.checkValueInInterval(threshold, 1, 255, 'threshold');
    final image = ReceiptImage._blank(width, height);
    for (var i = 0; i < pixels.length; i++) {
      if (_byte(pixels[i], i, 'pixels') < threshold) {
        image._set(i % width, i ~/ width);
      }
    }
    return image;
  }

  /// An image from the bytes of a decoded picture: red, green, blue and
  /// alpha for every dot, each from 0 to 255, row by row from the top
  /// left. [width] is the number of dots in a row.
  ///
  /// This is the layout that picture libraries hand out for a decoded PNG
  /// or JPEG, with alpha that is not multiplied into the colours. The
  /// colour of a dot becomes a grey value by the usual weights (0.299 red,
  /// 0.587 green, 0.114 blue), and a transparent dot counts as paper: the
  /// grey is mixed with white by its alpha. The dot is black when the
  /// result is below [threshold].
  ///
  /// Throws an [ArgumentError] when [bytes] is empty, is not a whole
  /// number of rows or has a value outside 0 to 255, and a [RangeError]
  /// for a [width] below 1 or a [threshold] outside 1 to 255.
  factory ReceiptImage.fromRgba(
    List<int> bytes, {
    required int width,
    int threshold = 128,
  }) {
    final height = _rows(bytes.length, width, 4, 'bytes');
    RangeError.checkValueInInterval(threshold, 1, 255, 'threshold');
    final image = ReceiptImage._blank(width, height);
    for (var i = 0; i < bytes.length; i += 4) {
      final red = _byte(bytes[i], i, 'bytes');
      final green = _byte(bytes[i + 1], i + 1, 'bytes');
      final blue = _byte(bytes[i + 2], i + 2, 'bytes');
      final alpha = _byte(bytes[i + 3], i + 3, 'bytes');
      // Thousandths of a grey value, so the weights stay whole numbers.
      final grey = 299 * red + 587 * green + 114 * blue;
      // Over white paper: alpha parts of the grey, the rest white.
      final onPaper = grey * alpha + 255000 * (255 - alpha);
      if (onPaper < threshold * 255000) {
        final dot = i ~/ 4;
        image._set(dot % width, dot ~/ width);
      }
    }
    return image;
  }

  factory ReceiptImage._blank(int width, int height) =>
      ReceiptImage._(width, height, Uint8List(((width + 7) ~/ 8) * height));

  /// Dots in a row.
  final int width;

  /// Rows of dots.
  final int height;

  /// The dots, row by row, eight to a byte with the leftmost dot in the
  /// highest bit, and every row starting on a new byte: the order in which
  /// a printer takes them.
  final Uint8List _bits;

  int get _stride => (width + 7) ~/ 8;

  void _set(int x, int y) => _bits[y * _stride + (x >> 3)] |= 0x80 >> (x & 7);

  /// Whether the dot in column [x] of row [y] is black, both counted from
  /// 0 at the top left.
  ///
  /// Throws a [RangeError] outside the image.
  bool isBlack(int x, int y) {
    RangeError.checkValidIndex(x, this, 'x', width);
    RangeError.checkValidIndex(y, this, 'y', height);
    return _bits[y * _stride + (x >> 3)] & (0x80 >> (x & 7)) != 0;
  }

  /// The image as rows of characters, `#` for a black dot and `.` for a
  /// white one: what [ReceiptImage.fromRows] reads. For looking at what a
  /// threshold made of a picture, in a log or a test.
  List<String> toRows() => [
    for (var y = 0; y < height; y++)
      String.fromCharCodes([
        for (var x = 0; x < width; x++) isBlack(x, y) ? 0x23 : 0x2E,
      ]),
  ];

  @override
  String toString() => 'ReceiptImage($width x $height)';
}

int _rows(int length, int width, int perDot, String name) {
  RangeError.checkValueInInterval(width, 1, 0x7FFFFFFF, 'width');
  if (length == 0 || length % (width * perDot) != 0) {
    throw ArgumentError.value(
      length,
      '$name.length',
      'Must be a whole number of rows of $width dots'
          '${perDot == 1 ? '' : ', $perDot values each'}',
    );
  }
  return length ~/ (width * perDot);
}

int _byte(int value, int index, String name) {
  if (value < 0 || value > 255) {
    throw ArgumentError.value(value, '$name[$index]', 'Must be 0 to 255');
  }
  return value;
}

/// How many white dots go in front of every row of an image [width] dots
/// wide, so that it sits at [align] on paper that is [paperDots] dots wide.
/// With a wide [size] every dot of the image and of the padding takes two
/// dots of the paper.
///
/// Throws an [ArgumentError] when a position other than the left edge is
/// asked for without [paperDots], or when the image is wider than the
/// paper.
int imagePadding(
  int width,
  ReceiptAlign align,
  ReceiptSize size,
  int? paperDots,
) {
  if (paperDots == null) {
    if (align == ReceiptAlign.left) return 0;
    throw ArgumentError.value(
      align,
      'align',
      'Needs paperDots, the width of the paper in printer dots, '
          'to place an image',
    );
  }
  RangeError.checkValueInInterval(paperDots, 1, 0xFFFF * 8, 'paperDots');
  final scale = size.isWide ? 2 : 1;
  final free = paperDots - width * scale;
  if (free < 0) {
    throw ArgumentError.value(
      width,
      'image',
      'Is ${width * scale} dots wide on paper of $paperDots dots',
    );
  }
  return switch (align) {
    ReceiptAlign.left => 0,
    ReceiptAlign.center => free ~/ 2 ~/ scale,
    ReceiptAlign.right => free ~/ scale,
  };
}

/// The commands that print [image] as a raster bit image (`GS v 0`), with
/// [padding] white dots in front of every row.
///
/// Throws an [ArgumentError] when a row is longer than the command can
/// say, 65535 bytes.
List<int> imageCommands(
  ReceiptImage image, {
  ReceiptSize size = ReceiptSize.normal,
  int padding = 0,
}) {
  const gs = 0x1D;
  final stride = (padding + image.width + 7) ~/ 8;
  if (stride > 0xFFFF) {
    throw ArgumentError.value(
      image.width,
      'image',
      'A row of an image is at most ${0xFFFF * 8} dots',
    );
  }
  final Uint8List bits;
  if (padding == 0) {
    bits = image._bits;
  } else {
    bits = Uint8List(stride * image.height);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (image.isBlack(x, y)) {
          final at = x + padding;
          bits[y * stride + (at >> 3)] |= 0x80 >> (at & 7);
        }
      }
    }
  }
  // m: 0 as it is, 1 double width, 2 double height, 3 both.
  final mode = (size.isWide ? 1 : 0) | (size.isTall ? 2 : 0);
  final commands = <int>[];
  for (var top = 0; top < image.height; top += imageBandRows) {
    final rows = image.height - top < imageBandRows
        ? image.height - top
        : imageBandRows;
    commands
      ..addAll([gs, 0x76, 0x30, mode])
      ..addAll([stride & 0xFF, stride >> 8, rows & 0xFF, rows >> 8])
      ..addAll(
        Uint8List.sublistView(bits, top * stride, (top + rows) * stride),
      );
  }
  return commands;
}

/// What an image is in text output: its size on paper in dots, in brackets.
String imageLabel(ReceiptImage image, ReceiptSize size) =>
    '${image.width * (size.isWide ? 2 : 1)} x '
    '${image.height * (size.isTall ? 2 : 1)} dots';
