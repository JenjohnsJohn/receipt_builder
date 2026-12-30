// The dots of a few pictures, pinned as numbers that were worked out once
// on the Dart VM. The other image tests compare the package with the same
// calculation done the long way, on the platform the test runs on, so they
// would not notice a platform whose whole numbers behave differently. This
// file would: CI runs it on the VM, compiled to JavaScript and compiled to
// WebAssembly, and the numbers have to be the same on all three.
import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Values from 0 to 255 that follow no pattern. Every step stays below
/// five million, so the values are the same where a whole number is a
/// JavaScript number (the generator of the other test files multiplies
/// past 2^53 and gives other pictures there).
List<int> _noise(int count, [int seed = 7]) {
  var state = seed;
  return [
    for (var i = 0; i < count; i++) (state = (state * 75 + 74) % 65537) & 0xFF,
  ];
}

/// Two sums in the manner of Adler-32, as one number. No step leaves the
/// range a JavaScript number keeps exactly.
int _sum(Iterable<int> values) {
  var a = 1;
  var b = 0;
  for (final value in values) {
    a = (a + value) % 65521;
    b = (b + a) % 65521;
  }
  return b * 65536 + a;
}

/// The size of [image] and a sum over its dots, row by row.
String _dots(ReceiptImage image) {
  final sum = _sum([
    for (var y = 0; y < image.height; y++)
      for (var x = 0; x < image.width; x++) image.isBlack(x, y) ? 2 : 1,
  ]);
  return '${image.width} x ${image.height}: $sum';
}

const _fs = ReceiptDither.floydSteinberg;
const _ordered = ReceiptDither.ordered;

final _grey = _noise(97 * 61);
final _rgba = _noise(83 * 47 * 4, 11);
final _photo = _noise(1280 * 800 * 4, 3);
final _mark = ReceiptImage.fromLuminance(
  _noise(53 * 29, 5),
  width: 53,
  threshold: 20,
);

ReceiptImage _l({
  int threshold = 128,
  ReceiptDither dither = ReceiptDither.none,
  int? scaleTo,
  bool invert = false,
}) => ReceiptImage.fromLuminance(
  _grey,
  width: 97,
  threshold: threshold,
  dither: dither,
  scaleTo: scaleTo,
  invert: invert,
);

ReceiptImage _c({
  int threshold = 128,
  ReceiptDither dither = ReceiptDither.none,
  int? scaleTo,
  bool invert = false,
}) => ReceiptImage.fromRgba(
  _rgba,
  width: 83,
  threshold: threshold,
  dither: dither,
  scaleTo: scaleTo,
  invert: invert,
);

/// What is made, and what it was on the VM when this file was written.
final _cases = <String, (ReceiptImage Function(), String)>{
  'grey values, by the threshold': (() => _l(), '97 x 61: 2227577546'),
  'grey values, by a threshold of 60': (
    () => _l(threshold: 60),
    '97 x 61: 1900747888',
  ),
  'grey values, as their negative': (
    () => _l(invert: true),
    '97 x 61: 1358701199',
  ),
  'grey values, Floyd–Steinberg': (
    () => _l(dither: _fs),
    '97 x 61: 3892781747',
  ),
  'grey values, ordered': (() => _l(dither: _ordered), '97 x 61: 728507074'),
  'grey values, 97 dots made 40': (
    () => _l(scaleTo: 40),
    '40 x 25: 2170357222',
  ),
  'grey values, 97 dots made 211': (
    () => _l(scaleTo: 211),
    '211 x 133: 3481642297',
  ),
  'grey values, 97 dots made 64 and Floyd–Steinberg': (
    () => _l(scaleTo: 64, dither: _fs),
    '64 x 40: 229379842',
  ),
  'colours with alpha, by the threshold': (() => _c(), '83 x 47: 3669758214'),
  'colours with alpha, by a threshold of 200': (
    () => _c(threshold: 200),
    '83 x 47: 12916399',
  ),
  'colours with alpha, as their negative': (
    () => _c(invert: true),
    '83 x 47: 1201541361',
  ),
  'colours with alpha, Floyd–Steinberg': (
    () => _c(dither: _fs),
    '83 x 47: 4004713214',
  ),
  'colours with alpha, ordered': (
    () => _c(dither: _ordered),
    '83 x 47: 3456504567',
  ),
  'colours with alpha, 83 dots made 30': (
    () => _c(scaleTo: 30),
    '30 x 17: 4279108095',
  ),
  'colours with alpha, 83 dots made 190': (
    () => _c(scaleTo: 190),
    '190 x 108: 227104381',
  ),
  'colours with alpha, the negative, 83 dots made 57 and ordered': (
    () => _c(scaleTo: 57, invert: true, dither: _ordered),
    '57 x 32: 3995011321',
  ),
  'a million dots of colour made 576 wide': (
    () => ReceiptImage.fromRgba(_photo, width: 1280, scaleTo: 576),
    '576 x 360: 3301452446',
  ),
  'a million dots of colour made 384 wide, Floyd–Steinberg': (
    () => ReceiptImage.fromRgba(_photo, width: 1280, scaleTo: 384, dither: _fs),
    '384 x 240: 3658727737',
  ),
  'a quarter turn': (() => _mark.rotated(), '29 x 53: 1711933055'),
  'three quarter turns': (() => _mark.rotated(3), '29 x 53: 2838365823'),
  'trimmed, with an edge of 2': (
    () => _mark.trimmed(margin: 2),
    '57 x 33: 3076458455',
  ),
};

void main() {
  test('the generator of this file gives the values it gave on the VM', () {
    expect(_noise(8), [87, 199, 100, 113, 77, 206, 126, 6]);
    expect(_sum(_noise(4000)), 3430927521);
  });

  group('the same dots on every platform:', () {
    _cases.forEach((name, both) {
      final (make, pinned) = both;
      test(name, () => expect(_dots(make()), pinned));
    });
  });

  test('the sums of the large picture are past 32 bits and below 2^53', () {
    // A dot of the scaled picture is compared with the threshold times
    // 255000 (a grey value in thousandths, over white paper) times the
    // dots of the picture. 2^53 is the last whole number a JavaScript
    // number keeps exactly.
    const most = 255 * 255000 * 1280 * 800;
    expect(most, greaterThan(4294967296 * 4096));
    expect(most, lessThan(9007199254740992));
    // The README names the size of picture at which the two meet.
    expect(9007199254740992 ~/ (255 * 255000), 138519019);
  });

  test('the same bytes for a receipt with an image', () {
    final receipt = Receipt()
      ..image(
        ReceiptImage.fromLuminance(_noise(40 * 12, 9), width: 40),
        align: ReceiptAlign.center,
        paperDots: 384,
      )
      ..text('Total 12.50');
    final bytes = receipt.toEscPos();
    expect('${bytes.length}: ${_sum(bytes)}', '346: 137109745');
  });
}
