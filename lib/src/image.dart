import 'dart:typed_data';

import 'layout.dart';

/// The most rows one `GS v 0` command carries here. Epson's command
/// reference gives 2303 dots as the vertical limit of most models; a taller
/// image is sent as several commands one after the other; each feeds
/// exactly the paper its rows need.
const imageBandRows = 2303;

/// How [ReceiptImage.fromLuminance] and [ReceiptImage.fromRgba] turn grey
/// into dots that are black or white.
enum ReceiptDither {
  /// Every dot on its own: black below the threshold, white from it on.
  /// Right for a logo, a signature or line art, where a grey edge should
  /// become a clean edge. A grey area becomes all black or all white.
  none,

  /// Floyd–Steinberg error diffusion: what a dot is darker or lighter than
  /// the picture goes to its neighbours to the right and below, so an area
  /// has as many black dots as its grey asks for. The dots are scattered
  /// without a visible pattern; the usual choice for a photo.
  floydSteinberg,

  /// Ordered dithering with a 4 x 4 Bayer matrix: every dot is compared
  /// with a threshold that depends only on its place, so a grey becomes a
  /// regular pattern, one of 17 between white and black. A dot does not
  /// depend on its neighbours, so the same part of a picture gives the
  /// same dots wherever it is cut, and the patterns are the easier ones
  /// for a print head that loses single dots.
  ordered,
}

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
/// millimetre on common models (203 dpi). A picture of another size is
/// brought to the dots it should take on paper with `scaleTo:`, or by the
/// tool that decoded it.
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
  /// With a [dither] grey areas become a mix of black and white dots, for
  /// a photo; see [ReceiptDither]. The [threshold] has no part in that, so
  /// a dither together with a threshold other than 128 throws.
  ///
  /// With [scaleTo] the image gets that many dots in a row, and rows in
  /// proportion, whatever the size of the picture: 384 for a picture that
  /// fills 58 mm paper. Every dot is the average of the part of the
  /// picture it covers, taken from the grey values before the threshold or
  /// the dither sees them, so a thin line becomes lighter and does not
  /// vanish by chance. [width] stays the width of the picture in [pixels].
  ///
  /// With [invert] the picture is taken as its negative: every value `v`
  /// counts as `255 - v`, before the threshold, the dither or the scaling
  /// sees it. For a mark that is drawn light on a dark ground, which would
  /// otherwise print as a black block with a white mark in it.
  ///
  /// Throws an [ArgumentError] when [pixels] is empty, is not a whole
  /// number of rows or has a value outside 0 to 255, and a [RangeError]
  /// for a [width] below 1, a [threshold] outside 1 to 255 or a [scaleTo]
  /// below 1.
  factory ReceiptImage.fromLuminance(
    List<int> pixels, {
    required int width,
    int threshold = 128,
    ReceiptDither dither = ReceiptDither.none,
    int? scaleTo,
    bool invert = false,
  }) {
    final height = _rows(pixels.length, width, 1, 'pixels');
    RangeError.checkValueInInterval(threshold, 1, 255, 'threshold');
    if (dither != ReceiptDither.none) _noThreshold(threshold);
    if (scaleTo != null) {
      final values = Int32List(pixels.length);
      for (var i = 0; i < pixels.length; i++) {
        values[i] = _grey(pixels[i], i, invert);
      }
      return ReceiptImage._scaled(
        values,
        width,
        height,
        scaleTo: scaleTo,
        unit: 1,
        threshold: threshold,
        dither: dither,
      );
    }
    if (dither != ReceiptDither.none) {
      final greys = Uint8List(pixels.length);
      for (var i = 0; i < pixels.length; i++) {
        greys[i] = _grey(pixels[i], i, invert);
      }
      return ReceiptImage._dithered(greys, width, height, dither);
    }
    final image = ReceiptImage._blank(width, height);
    for (var i = 0; i < pixels.length; i++) {
      if (_grey(pixels[i], i, invert) < threshold) {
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
  /// With a [dither] the grey on paper, rounded to a whole value from 0 to
  /// 255, becomes a mix of black and white dots as in
  /// [ReceiptImage.fromLuminance]; a dither together with a threshold
  /// other than 128 throws.
  ///
  /// With [scaleTo] the image gets that many dots in a row, and rows in
  /// proportion, as in [ReceiptImage.fromLuminance]. What is averaged is
  /// the grey on paper, so a transparent part of the picture lightens the
  /// dots it shares with a dark one.
  ///
  /// With [invert] the colours are taken as their negative and the alpha
  /// as it is: white becomes black, a transparent dot stays paper. For a
  /// logo that was made for a dark ground, white on transparent or white
  /// on black, which would otherwise print as nothing or as a black block.
  ///
  /// Throws an [ArgumentError] when [bytes] is empty, is not a whole
  /// number of rows or has a value outside 0 to 255, and a [RangeError]
  /// for a [width] below 1, a [threshold] outside 1 to 255 or a [scaleTo]
  /// below 1.
  factory ReceiptImage.fromRgba(
    List<int> bytes, {
    required int width,
    int threshold = 128,
    ReceiptDither dither = ReceiptDither.none,
    int? scaleTo,
    bool invert = false,
  }) {
    final height = _rows(bytes.length, width, 4, 'bytes');
    RangeError.checkValueInInterval(threshold, 1, 255, 'threshold');
    final dithered = dither != ReceiptDither.none;
    if (dithered) _noThreshold(threshold);
    final image = ReceiptImage._blank(width, height);
    final greys = dithered && scaleTo == null
        ? Uint8List(width * height)
        : null;
    final onPapers = scaleTo == null ? null : Int32List(width * height);
    for (var i = 0; i < bytes.length; i += 4) {
      final red = _byte(bytes[i], i, 'bytes');
      final green = _byte(bytes[i + 1], i + 1, 'bytes');
      final blue = _byte(bytes[i + 2], i + 2, 'bytes');
      final alpha = _byte(bytes[i + 3], i + 3, 'bytes');
      // Thousandths of a grey value, so the weights stay whole numbers.
      // The weights add up to 1000, so 255000 less the grey is the grey
      // of the colour with every part turned around.
      final light = 299 * red + 587 * green + 114 * blue;
      final grey = invert ? 255000 - light : light;
      // Over white paper: alpha parts of the grey, the rest white.
      final onPaper = grey * alpha + 255000 * (255 - alpha);
      final dot = i ~/ 4;
      if (onPapers != null) {
        onPapers[dot] = onPaper;
      } else if (greys != null) {
        greys[dot] = (onPaper + 127500) ~/ 255000;
      } else if (onPaper < threshold * 255000) {
        image._set(dot % width, dot ~/ width);
      }
    }
    if (onPapers != null) {
      return ReceiptImage._scaled(
        onPapers,
        width,
        height,
        scaleTo: scaleTo!,
        unit: 255000,
        threshold: threshold,
        dither: dither,
      );
    }
    return greys == null
        ? image
        : ReceiptImage._dithered(greys, width, height, dither);
  }

  /// The picture in [values], [width] by [height], brought to [scaleTo]
  /// dots in a row and then made black and white by [threshold] or
  /// [dither]. A grey value is [unit] in [values], so that the RGBA
  /// constructor can pass its thousandths over white paper unrounded.
  factory ReceiptImage._scaled(
    Int32List values,
    int width,
    int height, {
    required int scaleTo,
    required int unit,
    required int threshold,
    required ReceiptDither dither,
  }) {
    RangeError.checkValueInInterval(scaleTo, 1, 0xFFFF * 8, 'scaleTo');
    // Rows in proportion, to the nearest whole row and at least one.
    final rows = (height * scaleTo + width ~/ 2) ~/ width;
    final newHeight = rows < 1 ? 1 : rows;
    // Across, a column of the picture is scaleTo units wide and a dot of
    // the image width units; down, a row is newHeight units tall and a
    // dot height units. So every dot covers width * height units of the
    // picture, and the sum below is its average times that, in whole
    // numbers.
    final area = width * height;
    final sums = List<int>.filled(scaleTo * newHeight, 0);
    for (var y = 0; y < newHeight; y++) {
      final top = y * height;
      final bottom = top + height;
      for (var row = top ~/ newHeight; row * newHeight < bottom; row++) {
        final tall = _overlap(top, bottom, row * newHeight, newHeight);
        for (var x = 0; x < scaleTo; x++) {
          final left = x * width;
          final right = left + width;
          var sum = 0;
          for (
            var column = left ~/ scaleTo;
            column * scaleTo < right;
            column++
          ) {
            sum +=
                _overlap(left, right, column * scaleTo, scaleTo) *
                values[row * width + column];
          }
          sums[y * scaleTo + x] += tall * sum;
        }
      }
    }
    final whole = unit * area;
    if (dither != ReceiptDither.none) {
      final greys = Uint8List(sums.length);
      for (var i = 0; i < sums.length; i++) {
        greys[i] = (sums[i] + whole ~/ 2) ~/ whole;
      }
      return ReceiptImage._dithered(greys, scaleTo, newHeight, dither);
    }
    final image = ReceiptImage._blank(scaleTo, newHeight);
    for (var i = 0; i < sums.length; i++) {
      if (sums[i] < threshold * whole) image._set(i % scaleTo, i ~/ scaleTo);
    }
    return image;
  }

  /// The dots of [greys], one value from 0 to 255 per dot, by [dither].
  factory ReceiptImage._dithered(
    Uint8List greys,
    int width,
    int height,
    ReceiptDither dither,
  ) {
    final image = ReceiptImage._blank(width, height);
    if (dither == ReceiptDither.ordered) {
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          // The matrix value m stands for the grey (m + 0.5) / 16 of the
          // way from black to white; both sides are doubled to stay whole.
          final level = 2 * _bayer[(y & 3) * 4 + (x & 3)] + 1;
          if (32 * greys[y * width + x] < 255 * level) image._set(x, y);
        }
      }
      return image;
    }
    // Floyd–Steinberg. The error a dot leaves is kept in sixteenths of a
    // grey value for the dots of this row and of the next one; index x + 1
    // so that the dot below left of the first column has a place.
    var here = Int32List(width + 2);
    var below = Int32List(width + 2);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final value = 16 * greys[y * width + x] + here[x + 1];
        final black = value < 16 * 128;
        if (black) image._set(x, y);
        final error = value - (black ? 0 : 16 * 255);
        // 7 parts to the right, 3 below left, 1 below right, and the rest
        // (5, and what the divisions cut off) straight below, so nothing
        // is lost inside the picture.
        final right = error * 7 ~/ 16;
        final belowLeft = error * 3 ~/ 16;
        final belowRight = error ~/ 16;
        here[x + 2] += right;
        below[x] += belowLeft;
        below[x + 1] += error - right - belowLeft - belowRight;
        below[x + 2] += belowRight;
      }
      final spent = here..fillRange(0, width + 2, 0);
      here = below;
      below = spent;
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

  /// This image turned by quarter turns, clockwise for a positive
  /// [quarterTurns] and the other way for a negative one: with 1 the left
  /// edge becomes the top edge, with 2 the image stands on its head.
  ///
  /// For a picture that is longer than the paper is wide, a wordmark or a
  /// banner: turned once it runs along the paper, which has no end. A
  /// quarter turn moves every dot to a new place and changes none, so it
  /// can be done to the finished dots; the image comes out [height] dots
  /// wide and [width] rows tall. Other angles are not there.
  ///
  /// Any whole number is taken: 4 is no turn, 5 is 1, -1 is 3. This image
  /// stays as it is, and a number of turns that changes nothing gives it
  /// back.
  ReceiptImage rotated([int quarterTurns = 1]) {
    final turns = quarterTurns % 4;
    if (turns == 0) return this;
    final image = turns == 2
        ? ReceiptImage._blank(width, height)
        : ReceiptImage._blank(height, width);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (!isBlack(x, y)) continue;
        switch (turns) {
          case 1:
            image._set(height - 1 - y, x);
          case 2:
            image._set(width - 1 - x, height - 1 - y);
          default:
            image._set(y, width - 1 - x);
        }
      }
    }
    return image;
  }

  /// Whether no dot of the image is black: it would print as white paper,
  /// [height] rows of it.
  ///
  /// For a check after a picture became dots: a logo that is lighter than
  /// the threshold, or white on a transparent ground without `invert:`,
  /// comes out like this.
  bool get isBlank {
    for (final byte in _bits) {
      if (byte != 0) return false;
    }
    return true;
  }

  /// This image without the white rows above and below its black dots and
  /// without the white columns to their left and right, and with [margin]
  /// white dots on every side of what is left.
  ///
  /// For a logo that was saved with a white edge: the rows above and below
  /// it are paper the printer feeds for nothing, and an edge that is wider
  /// on one side moves a centred logo off the middle. Only whole rows and
  /// columns at the edges go; white inside the picture stays, and no dot
  /// changes. The [margin] is the edge the result has, whatever edge the
  /// picture had, so `trimmed(margin: 8)` can also make an image larger.
  ///
  /// An image without a black dot has no edge to measure from and is given
  /// back as it is; [isBlank] says so beforehand. This image stays as it
  /// is, and when it already has exactly the edge asked for, it is given
  /// back.
  ///
  /// Throws a [RangeError] for a negative [margin].
  ReceiptImage trimmed({int margin = 0}) {
    RangeError.checkNotNegative(margin, 'margin');
    var top = -1;
    var bottom = -1;
    var left = width;
    var right = -1;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (!isBlack(x, y)) continue;
        if (top < 0) top = y;
        bottom = y;
        if (x < left) left = x;
        if (x > right) right = x;
      }
    }
    if (top < 0) return this;
    final newWidth = right - left + 1 + 2 * margin;
    final newHeight = bottom - top + 1 + 2 * margin;
    if (left == margin &&
        top == margin &&
        newWidth == width &&
        newHeight == height) {
      return this;
    }
    final image = ReceiptImage._blank(newWidth, newHeight);
    for (var y = top; y <= bottom; y++) {
      for (var x = left; x <= right; x++) {
        if (isBlack(x, y)) image._set(x - left + margin, y - top + margin);
      }
    }
    return image;
  }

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

/// How much of the stretch from [from] to [to] lies in the piece that
/// starts at [start] and is [length] long.
int _overlap(int from, int to, int start, int length) {
  final end = start + length;
  return (to < end ? to : end) - (from > start ? from : start);
}

/// The 4 x 4 Bayer matrix, row by row. As the grey gets darker the dots of
/// a tile turn black from the highest number down to 0.
const _bayer = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

void _noThreshold(int threshold) {
  if (threshold != 128) {
    throw ArgumentError.value(
      threshold,
      'threshold',
      'Has no effect together with a dither',
    );
  }
}

/// The grey value at [index] of the pixels of
/// [ReceiptImage.fromLuminance], turned around with [invert].
int _grey(int value, int index, bool invert) {
  final grey = _byte(value, index, 'pixels');
  return invert ? 255 - grey : grey;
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
