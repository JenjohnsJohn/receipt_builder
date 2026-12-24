import 'dart:convert';

import 'layout.dart';

/// How much of a damaged QR code can still be read.
///
/// A higher level makes the symbol larger for the same content.
enum ReceiptQrCorrection {
  /// About 7 % of the symbol may be unreadable.
  low,

  /// About 15 %. A good default for paper that is read once.
  medium,

  /// About 25 %.
  quartile,

  /// About 30 %, for paper that gets folded or wet.
  high;

  /// The most bytes a QR code of the largest version holds at this level.
  int get maxBytes => switch (this) {
    low => 2953,
    medium => 2331,
    quartile => 1663,
    high => 1273,
  };
}

/// The kind of barcode [Receipt.barcode] prints.
enum ReceiptBarcode {
  /// Code 128 with code set B: letters, digits and punctuation, for example
  /// an order number.
  code128('CODE128'),

  /// Code 128 with code set C: an even number of digits, two in each bar
  /// pattern. About half as wide as [code128] for the same number.
  code128C('CODE128'),

  /// EAN-13, the article number on retail goods: 12 digits, or 13 with the
  /// check digit.
  ean13('EAN-13'),

  /// EAN-8, the short article number: 7 digits, or 8 with the check digit.
  ean8('EAN-8'),

  /// UPC-A, the article number on retail goods in North America: 11 digits,
  /// or 12 with the check digit.
  upcA('UPC-A'),

  /// UPC-E, the short form of a UPC-A number for small packages: the 6
  /// digits printed between the guard bars, 7 with the number system `0` in
  /// front, or 8 with the check digit as well. A UPC-A number of 11 or 12
  /// digits is shortened when it has a short form.
  upcE('UPC-E'),

  /// Code 39: digits, capital letters, space and `- . $ / + %`. Wider than
  /// Code 128, but read by older scanners.
  code39('CODE39'),

  /// ITF (Interleaved 2 of 5): an even number of digits, common on shipping
  /// cartons.
  itf('ITF'),

  /// Codabar (NW-7): digits and `- $ : / . +` between a start and a stop
  /// character, each one of `A` to `D`. Still used by libraries, blood banks
  /// and parcel services. Content without the two letters gets `A` at both
  /// ends.
  codabar('CODABAR'),

  /// Code 93: the ASCII characters from space to `~`. Narrower than
  /// [code39] for the same content, and the printer adds its two check
  /// characters.
  code93('CODE93');

  const ReceiptBarcode(this.label);

  /// The name shown in text output.
  final String label;
}

/// Where the printer writes the content of a barcode in readable characters.
enum ReceiptBarcodeText {
  /// Bars only.
  none,

  /// Above the bars.
  above,

  /// Below the bars.
  below,
}

const _gs = 0x1D;

/// The bytes [data] takes in a QR code, checked against what fits at
/// [correction].
///
/// Throws an [ArgumentError] when [data] is empty or too long.
List<int> qrBytes(String data, ReceiptQrCorrection correction) {
  final bytes = utf8.encode(data);
  if (bytes.isEmpty) {
    throw ArgumentError.value(data, 'data', 'Must not be empty');
  }
  if (bytes.length > correction.maxBytes) {
    throw ArgumentError.value(
      '${bytes.length} bytes',
      'data',
      'A QR code holds at most ${correction.maxBytes} bytes '
          'at this correction level',
    );
  }
  return bytes;
}

/// The printer commands for one QR code (`GS ( k`, symbol type 49).
///
/// The content is sent with its length in front, so no byte of it can be
/// read as a command.
List<int> qrCommands(
  List<int> data, {
  required int moduleSize,
  required ReceiptQrCorrection correction,
}) {
  // Function 180 counts the three bytes in front of the data as well.
  final stored = data.length + 3;
  return [
    // Function 165: model 2, the one phones read.
    _gs, 0x28, 0x6B, 4, 0, 49, 65, 50, 0,
    // Function 167: dots per module.
    _gs, 0x28, 0x6B, 3, 0, 49, 67, moduleSize,
    // Function 169: correction level, 48 (L) to 51 (H).
    _gs, 0x28, 0x6B, 3, 0, 49, 69, 48 + correction.index,
    // Function 180: store the content.
    _gs, 0x28, 0x6B, stored & 0xFF, stored >> 8, 49, 80, 48, ...data,
    // Function 181: print what is stored.
    _gs, 0x28, 0x6B, 3, 0, 49, 81, 48,
  ];
}

/// The most codewords one PDF417 symbol has, with the one that says how
/// many there are and the ones for error correction.
const _pdf417Codewords = 928;

/// The codewords [bytes] bytes take in a PDF417 symbol in byte mode: one to
/// switch to it, five for every six bytes and one for each byte left over.
///
/// A printer packs digits and plain text tighter than that. Byte mode holds
/// any content, so it is the count that is sure to be enough.
int pdf417DataCodewords(int bytes) => 1 + bytes ~/ 6 * 5 + bytes % 6;

/// The most bytes a PDF417 symbol holds in byte mode at correction [level],
/// 0 to 8: 1108 at level 0, 496 at level 8.
int pdf417MaxBytes(int level) {
  // Without the length, the correction codewords and the switch to byte
  // mode.
  final room = _pdf417Codewords - 1 - (2 << level) - 1;
  return room ~/ 5 * 6 + room % 5;
}

/// The correction level for a PDF417 symbol with [codewords] data
/// codewords when the caller names none.
///
/// It is the lowest level the standard recommends for the size: 2 up to 40
/// codewords, 3 up to 160, 4 up to 320 and 5 above that. Content that
/// leaves no room for level 5 gets the highest level that still fits.
int pdf417Correction(int codewords) {
  final recommended = switch (codewords) {
    <= 40 => 2,
    <= 160 => 3,
    <= 320 => 4,
    _ => 5,
  };
  for (var level = recommended; level > 0; level--) {
    if (1 + codewords + (2 << level) <= _pdf417Codewords) return level;
  }
  return 0;
}

/// The bytes [data] takes in a PDF417 symbol and the correction level it
/// is printed with: [correction], or the one [pdf417Correction] picks when
/// it is null.
///
/// Throws an [ArgumentError] when [data] is empty or longer than a symbol
/// holds in byte mode at that level.
(List<int>, int) pdf417Bytes(String data, int? correction) {
  final bytes = utf8.encode(data);
  if (bytes.isEmpty) {
    throw ArgumentError.value(data, 'data', 'Must not be empty');
  }
  final level =
      correction ?? pdf417Correction(pdf417DataCodewords(bytes.length));
  if (bytes.length > pdf417MaxBytes(level)) {
    throw ArgumentError.value(
      '${bytes.length} bytes',
      'data',
      'A PDF417 symbol is sure to hold ${pdf417MaxBytes(level)} bytes '
          'at correction level $level',
    );
  }
  return (bytes, level);
}

/// The printer commands for one PDF417 symbol (`GS ( k`, symbol type 48).
///
/// Every setting is sent each time: the printer keeps them until the next
/// reset, and a symbol must not inherit the size of the one before it. The
/// content is sent with its length in front, so no byte of it can be read
/// as a command.
List<int> pdf417Commands(
  List<int> data, {
  required int columns,
  required int rows,
  required int moduleWidth,
  required int rowHeight,
  required int correction,
  required bool truncated,
}) {
  // Function 80 counts the three bytes in front of the data as well.
  final stored = data.length + 3;
  return [
    // Function 65: codewords per row, 0 lets the printer choose.
    _gs, 0x28, 0x6B, 3, 0, 48, 65, columns,
    // Function 66: rows, 0 lets the printer choose.
    _gs, 0x28, 0x6B, 3, 0, 48, 66, rows,
    // Function 67: dots per module.
    _gs, 0x28, 0x6B, 3, 0, 48, 67, moduleWidth,
    // Function 68: the height of a row in modules.
    _gs, 0x28, 0x6B, 3, 0, 48, 68, rowHeight,
    // Function 69: a fixed correction level (48), 48 (level 0) to 56.
    _gs, 0x28, 0x6B, 4, 0, 48, 69, 48, 48 + correction,
    // Function 70: 0 for the standard symbol, 1 for the truncated one.
    _gs, 0x28, 0x6B, 3, 0, 48, 70, truncated ? 1 : 0,
    // Function 80: store the content.
    _gs, 0x28, 0x6B, stored & 0xFF, stored >> 8, 48, 80, 48, ...data,
    // Function 81: print what is stored.
    _gs, 0x28, 0x6B, 3, 0, 48, 81, 48,
  ];
}

final _digits = RegExp(r'^[0-9]+$');

/// The check digit that follows [digits] in an EAN-13, EAN-8 or UPC-A
/// number.
///
/// Counted from the right, the digits weigh 3, 1, 3, 1 and so on; the check
/// digit brings the sum to a multiple of ten.
int eanCheckDigit(String digits) {
  var sum = 0;
  for (var i = 0; i < digits.length; i++) {
    final digit = digits.codeUnitAt(digits.length - 1 - i) - 0x30;
    sum += i.isEven ? digit * 3 : digit;
  }
  return (10 - sum % 10) % 10;
}

/// The eleven digits of the UPC-A number that the six digits of a UPC-E
/// number stand for, with the number system `0` in front and without the
/// check digit.
///
/// The last digit of [six] says where the zeros were taken out: `0` to `2`
/// is the third digit of a manufacturer number that ends in two zeros, `3`
/// and `4` say that the manufacturer number has three or four digits, and
/// `5` to `9` is the article number itself.
String upcEToUpcA(String six) {
  final last = six[5];
  final (maker, article) = switch (last) {
    '0' ||
    '1' ||
    '2' => ('${six.substring(0, 2)}${last}00', '00${six.substring(2, 5)}'),
    '3' => ('${six.substring(0, 3)}00', '000${six.substring(3, 5)}'),
    '4' => ('${six.substring(0, 4)}0', '0000${six[4]}'),
    _ => (six.substring(0, 5), '0000$last'),
  };
  return '0$maker$article';
}

/// The six digits of the UPC-E number for [eleven], a UPC-A number without
/// its check digit, or null when it has no short form.
///
/// Only numbers of number system `0` with enough zeros in the middle have
/// one, and each of them has exactly one: the rules are tried from the one
/// that keeps the most digits of the article number.
String? upcAToUpcE(String eleven) {
  if (eleven[0] != '0') return null;
  final maker = eleven.substring(1, 6);
  final article = eleven.substring(6);
  if (maker.endsWith('00') &&
      maker.codeUnitAt(2) <= 0x32 &&
      article.startsWith('00')) {
    return '${maker.substring(0, 2)}${article.substring(2)}${maker[2]}';
  }
  if (maker.endsWith('00') && article.startsWith('000')) {
    return '${maker.substring(0, 3)}${article.substring(3)}3';
  }
  if (maker.endsWith('0') && article.startsWith('0000')) {
    return '${maker.substring(0, 4)}${article[4]}4';
  }
  if (article.startsWith('0000') && article.codeUnitAt(4) >= 0x35) {
    return '$maker${article[4]}';
  }
  return null;
}

/// A UPC-E number as it is printed below the bars: the number system `0`,
/// the six digits and the check digit, which is the one of the UPC-A number
/// it stands for.
///
/// Throws an [ArgumentError] when [data] is not a UPC-E number or a UPC-A
/// number with a short form.
String _upcE(String data) {
  if (!_digits.hasMatch(data) ||
      !const {6, 7, 8, 11, 12}.contains(data.length)) {
    throw ArgumentError.value(
      data,
      'data',
      'UPC-E is 6 digits, 7 with the number system 0 in front or 8 with '
          'the check digit, or a UPC-A number of 11 or 12 digits',
    );
  }
  if (data.length != 6 && data[0] != '0') {
    throw ArgumentError.value(
      data,
      'data',
      'UPC-E is for number system 0 only, so the number starts with 0',
    );
  }
  if (data.length > 8) {
    final eleven = data.substring(0, 11);
    if (data.length == 12) _checkDigit(data, eleven);
    final six = upcAToUpcE(eleven);
    if (six == null) {
      throw ArgumentError.value(
        data,
        'data',
        'This UPC-A number has no UPC-E form: too few zeros in the middle',
      );
    }
    return '0$six${eanCheckDigit(eleven)}';
  }
  final six = data.length == 6 ? data : data.substring(1, 7);
  final eleven = upcEToUpcA(six);
  // Some digits can be written with two rules; scanners expect the one
  // that upcAToUpcE picks, and so does the printer.
  final shortest = upcAToUpcE(eleven);
  if (shortest != six) {
    throw ArgumentError.value(
      data,
      'data',
      'Not a UPC-E number: the same article is written $shortest',
    );
  }
  if (data.length == 8) _checkDigit(data, eleven);
  return '0$six${eanCheckDigit(eleven)}';
}

/// Throws an [ArgumentError] when the last digit of [data] is not the check
/// digit of [body].
void _checkDigit(String data, String body) {
  final check = eanCheckDigit(body);
  if (data.codeUnitAt(data.length - 1) - 0x30 != check) {
    throw ArgumentError.value(
      data,
      'data',
      'The check digit of ${data.substring(0, data.length - 1)} is $check',
    );
  }
}

final _code39 = RegExp(r'^[0-9A-Z \-.$/+%]+$');
final _codabarData = RegExp(r'^[0-9\-$:/.+]+$');
final _codabarFramed = RegExp(r'^[A-D][0-9\-$:/.+]+[A-D]$');

/// A Codabar number with its start and stop character.
///
/// The printer does not add the two, so they are part of what is sent:
/// [data] is kept when it has both, and gets `A` at both ends when it has
/// neither.
///
/// Throws an [ArgumentError] for anything else.
String _codabar(String data) {
  final String content;
  if (_codabarData.hasMatch(data)) {
    content = 'A${data}A';
  } else if (_codabarFramed.hasMatch(data)) {
    content = data;
  } else {
    throw ArgumentError.value(
      data,
      'data',
      'Codabar has digits and - \$ : / . + only, alone or between a start '
          'and a stop character, each one of A to D',
    );
  }
  if (content.length > 255) {
    throw ArgumentError.value(data, 'data', 'Too long for one barcode');
  }
  return content;
}

/// The content of a barcode as it is printed: an EAN or UPC-A number always
/// with its check digit, a UPC-E number with the number system and the
/// check digit, a Codabar number with its start and stop character, every
/// other kind as given.
///
/// Throws an [ArgumentError] when [data] is not valid for [type].
String barcodeContent(ReceiptBarcode type, String data) {
  switch (type) {
    case ReceiptBarcode.code128:
      if (data.isEmpty) {
        throw ArgumentError.value(data, 'data', 'Must not be empty');
      }
      if (data.codeUnits.any((unit) => unit < 0x20 || unit > 0x7E)) {
        throw ArgumentError.value(
          data,
          'data',
          'Code 128 set B has the ASCII characters from space to ~ only',
        );
      }
      // The command counts its bytes in one byte: two for the code set,
      // and two for every brace.
      final length = 2 + data.length + '{'.allMatches(data).length;
      if (length > 255) {
        throw ArgumentError.value(data, 'data', 'Too long for one barcode');
      }
      return data;
    case ReceiptBarcode.code128C:
      if (!_digits.hasMatch(data) || data.length.isOdd) {
        throw ArgumentError.value(
          data,
          'data',
          'Code 128 set C is an even number of digits',
        );
      }
      // Two bytes for the code set and one for every pair of digits.
      if (2 + data.length ~/ 2 > 255) {
        throw ArgumentError.value(data, 'data', 'Too long for one barcode');
      }
      return data;
    case ReceiptBarcode.code39:
      if (data.isEmpty) {
        throw ArgumentError.value(data, 'data', 'Must not be empty');
      }
      if (!_code39.hasMatch(data)) {
        throw ArgumentError.value(
          data,
          'data',
          'Code 39 has digits, capital letters, space and - . \$ / + % only',
        );
      }
      if (data.length > 255) {
        throw ArgumentError.value(data, 'data', 'Too long for one barcode');
      }
      return data;
    case ReceiptBarcode.itf:
      if (!_digits.hasMatch(data) || data.length.isOdd) {
        throw ArgumentError.value(
          data,
          'data',
          'ITF is an even number of digits; put a 0 in front of an odd one',
        );
      }
      // The largest even number one length byte can carry.
      if (data.length > 254) {
        throw ArgumentError.value(data, 'data', 'Too long for one barcode');
      }
      return data;
    case ReceiptBarcode.codabar:
      return _codabar(data);
    case ReceiptBarcode.code93:
      if (data.isEmpty) {
        throw ArgumentError.value(data, 'data', 'Must not be empty');
      }
      if (data.codeUnits.any((unit) => unit < 0x20 || unit > 0x7E)) {
        throw ArgumentError.value(
          data,
          'data',
          'Code 93 takes the ASCII characters from space to ~ only',
        );
      }
      if (data.length > 255) {
        throw ArgumentError.value(data, 'data', 'Too long for one barcode');
      }
      return data;
    case ReceiptBarcode.upcE:
      return _upcE(data);
    case ReceiptBarcode.ean13 || ReceiptBarcode.ean8 || ReceiptBarcode.upcA:
      final full = switch (type) {
        ReceiptBarcode.ean13 => 13,
        ReceiptBarcode.upcA => 12,
        _ => 8,
      };
      if (!_digits.hasMatch(data) ||
          (data.length != full && data.length != full - 1)) {
        throw ArgumentError.value(
          data,
          'data',
          '${type.label} is ${full - 1} digits, or $full with the check digit',
        );
      }
      final body = data.substring(0, full - 1);
      final check = eanCheckDigit(body);
      if (data.length == full && data.codeUnitAt(full - 1) - 0x30 != check) {
        throw ArgumentError.value(
          data,
          'data',
          'The check digit of $body is $check',
        );
      }
      return '$body$check';
  }
}

/// The printer commands for one barcode: height (`GS h`), module width
/// (`GS w`), readable text (`GS H`) and the barcode itself (`GS k`, with the
/// length in front of the content).
///
/// [content] comes from [barcodeContent].
List<int> barcodeCommands(
  ReceiptBarcode type,
  String content, {
  required int height,
  required int moduleWidth,
  required ReceiptBarcodeText text,
}) {
  final data = switch (type) {
    // "{B" selects code set B; a brace in the content is sent twice.
    ReceiptBarcode.code128 => [
      0x7B,
      0x42,
      ...content.replaceAll('{', '{{').codeUnits,
    ],
    // "{C" selects code set C; every pair of digits is one byte, 0 to 99.
    ReceiptBarcode.code128C => [
      0x7B,
      0x43,
      for (var i = 0; i < content.length; i += 2)
        int.parse(content.substring(i, i + 2)),
    ],
    // Sent as the UPC-A number it stands for, check digit included, and
    // shortened again by the printer: the command takes that form, and the
    // shorter ones are not in every printer's manual.
    ReceiptBarcode.upcE =>
      '${upcEToUpcA(content.substring(1, 7))}${content[7]}'.codeUnits,
    // The printer adds the start and stop character of Code 39, ITF and
    // Code 93, and the check characters of Code 93. A Codabar number has
    // its start and stop character in the content.
    _ => content.codeUnits,
  };
  final system = switch (type) {
    ReceiptBarcode.upcA => 65,
    ReceiptBarcode.upcE => 66,
    ReceiptBarcode.ean13 => 67,
    ReceiptBarcode.ean8 => 68,
    ReceiptBarcode.code39 => 69,
    ReceiptBarcode.itf => 70,
    ReceiptBarcode.codabar => 71,
    ReceiptBarcode.code93 => 72,
    ReceiptBarcode.code128 || ReceiptBarcode.code128C => 73,
  };
  return [
    _gs, 0x68, height, //
    _gs, 0x77, moduleWidth, //
    _gs, 0x48, text.index, //
    _gs, 0x6B, system, data.length, ...data,
  ];
}

/// What a code looks like in text output: its kind and content in brackets,
/// wrapped and placed like a line of text.
List<String> codeLines(
  String label,
  String content,
  int width,
  ReceiptAlign align,
) => [
  for (final line in wrap('[$label: $content]', width))
    alignLine(line, width, align),
];
