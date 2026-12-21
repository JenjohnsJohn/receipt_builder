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

  /// Code 39: digits, capital letters, space and `- . $ / + %`. Wider than
  /// Code 128, but read by older scanners.
  code39('CODE39'),

  /// ITF (Interleaved 2 of 5): an even number of digits, common on shipping
  /// cartons.
  itf('ITF');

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

final _code39 = RegExp(r'^[0-9A-Z \-.$/+%]+$');

/// The content of a barcode as it is printed: an EAN or UPC-A number always
/// with its check digit, every other kind as given.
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
    // The printer adds the start and stop character of Code 39 and ITF.
    _ => content.codeUnits,
  };
  final system = switch (type) {
    ReceiptBarcode.upcA => 65,
    ReceiptBarcode.ean13 => 67,
    ReceiptBarcode.ean8 => 68,
    ReceiptBarcode.code39 => 69,
    ReceiptBarcode.itf => 70,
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
