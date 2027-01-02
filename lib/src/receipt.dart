import 'dart:typed_data';

import 'charset.dart';
import 'codes.dart';
import 'drawer.dart';
import 'image.dart';
import 'layout.dart';

sealed class _Item {}

final class _Lines extends _Item {
  _Lines(
    this.lines, {
    required this.bold,
    this.size = ReceiptSize.normal,
    this.underline = false,
    this.inverted = false,
  }) {
    if (underline && inverted) {
      throw ArgumentError.value(
        underline,
        'underline',
        'A printer does not underline inverted text; choose one of the two',
      );
    }
  }

  final List<String> lines;
  final bool bold;
  final ReceiptSize size;
  final bool underline;
  final bool inverted;
}

/// A QR code, PDF417 symbol or barcode: drawn by the printer, a bracketed
/// line in text.
final class _Code extends _Item {
  _Code(this.lines, this.commands, this.align);

  final List<String> lines;
  final List<int> commands;
  final ReceiptAlign align;
}

/// A picture: dots for the printer, a bracketed line in text.
final class _Image extends _Item {
  _Image(this.lines, this.commands);

  final List<String> lines;
  final List<int> commands;
}

final class _Feed extends _Item {
  _Feed(this.lines);

  final int lines;
}

final class _Cut extends _Item {
  _Cut({required this.partial});

  final bool partial;
}

final class _Drawer extends _Item {
  _Drawer(this.command);

  final List<int> command;
}

/// A receipt on paper that is [width] characters wide.
///
/// Add content from top to bottom, then read it as text or as printer bytes:
///
/// ```dart
/// final receipt = Receipt(width: 32)
///   ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
///   ..rule()
///   ..row('2 x Flat white', '7.00')
///   ..row('TOTAL', '7.00', bold: true)
///   ..feed(3)
///   ..cut();
///
/// print(receipt.toText());
/// final bytes = receipt.toEscPos();
/// ```
///
/// Every line is laid out when it is added, so a row that cannot fit throws
/// at the call that added it and not later at the printer.
final class Receipt {
  /// Creates an empty receipt.
  ///
  /// Common widths in the standard font are 32 characters on 58 mm paper and
  /// 42 or 48 characters on 80 mm paper; the printer's manual has the number.
  /// Throws an [ArgumentError] below 8 columns.
  Receipt({this.width = 32}) {
    if (width < 8) {
      throw ArgumentError.value(width, 'width', 'Needs at least 8 columns');
    }
  }

  /// Characters per line.
  final int width;

  final _items = <_Item>[];

  /// Adds [text], wrapped between words and placed at [align].
  ///
  /// A line break in [text] starts a new line. With a wide [size] the text
  /// wraps at half the width, because every character takes two columns.
  ///
  /// [underline] draws a line under every line of the text, from its first
  /// to its last character: the spaces that move a centred or right-aligned
  /// line into place stay clear. [inverted] prints white on black, and the
  /// black goes across the paper on every line, also where the line has no
  /// text, so that a heading becomes a bar. Text output shows neither, as
  /// with [bold].
  ///
  /// [indent] starts every line that many characters in from the left
  /// edge, and the text wraps in the columns that remain, so the second
  /// line of a note under an article stays under the note. [align] places
  /// a line within those columns. The indent counts characters of [size]:
  /// two characters of wide text are four columns of the paper. An
  /// underline starts at the text, and the black of an inverted line
  /// starts at the edge of the paper.
  ///
  /// [fill] is a character for the columns beside the text, one space
  /// away from it, for a heading inside a line across the paper:
  /// `------ ITEMS ------` when centred. Text at the left edge is filled to
  /// the right edge, text at the right edge from the left one. A side
  /// needs two columns, a space and a character; a side of one column
  /// stays empty. Every line of a wrapped text is filled, an empty line
  /// stays empty, and with [indent] the fill starts where the text may
  /// start. The fill is text like the rest: it is bold, large or
  /// underlined with it, and it has to be in the code page of the printer.
  ///
  /// Throws an [ArgumentError] when [underline] and [inverted] are both
  /// set: a printer does not underline inverted text, when [indent]
  /// leaves no column for the text, or when [fill] is not one visible
  /// character, and a [RangeError] when [indent] is negative.
  void text(
    String text, {
    ReceiptAlign align = ReceiptAlign.left,
    String? fill,
    int indent = 0,
    bool bold = false,
    ReceiptSize size = ReceiptSize.normal,
    bool underline = false,
    bool inverted = false,
  }) {
    final columns = indentedWidth(size.columnsOn(width), indent);
    final lines = indentLines([
      for (final line in wrap(text, columns))
        fill == null
            ? alignLine(line, columns, align)
            : fillLine(line, columns, align, fill),
    ], indent);
    _items.add(
      _Lines(
        lines,
        bold: bold,
        size: size,
        underline: underline,
        inverted: inverted,
      ),
    );
  }

  /// Adds a row with [left] at the left edge and [right] at the right edge,
  /// for example an article and its price.
  ///
  /// [right] stays on the first line in one piece; [left] wraps beside and
  /// below it without running under it. With a wide [size] the row has half
  /// the columns, for example for the total.
  ///
  /// [fill] is a character that leads the eye from [left] to [right] on
  /// the first line, usually a dot: `Flat white ........ 7.00`. A space
  /// stays on each side of the leader, so a gap of one or two columns stays
  /// empty, and a row with an empty [left] or [right] gets none. Further
  /// lines of a wrapped [left] are not filled. The leader is text like the
  /// rest of the row: it is bold, large or underlined with it, and it has
  /// to be in the code page of the printer.
  ///
  /// [underline] and [inverted] work as for [text]. The line under a row
  /// runs from the start of [left] to the end of [right], through the gap
  /// between them.
  ///
  /// [indent] starts every line of the row that many characters in from
  /// the left edge, as for [text], for example for an extra with a price
  /// of its own under an article. [right] still ends at the right edge,
  /// and [left] wraps in the columns between the two.
  ///
  /// Throws an [ArgumentError] when [right] or [indent] leaves no column
  /// for [left], when [fill] is not one visible character, or when
  /// [underline] and [inverted] are both set, and a [RangeError] when
  /// [indent] is negative.
  void row(
    String left,
    String right, {
    String? fill,
    int indent = 0,
    bool bold = false,
    ReceiptSize size = ReceiptSize.normal,
    bool underline = false,
    bool inverted = false,
  }) {
    final columns = indentedWidth(size.columnsOn(width), indent);
    final lines = indentLines(
      layoutRow(left, right, columns, fill: fill),
      indent,
    );
    _items.add(
      _Lines(
        lines,
        bold: bold,
        size: size,
        underline: underline,
        inverted: inverted,
      ),
    );
  }

  /// Adds a table row with one cell per entry of [columns], [gap] spaces
  /// apart, for example quantity, article, unit price and amount.
  ///
  /// A column with a width keeps it; the others share what is left. Every
  /// cell wraps inside its own column. Use the same widths in every call and
  /// the rows line up as a table:
  ///
  /// ```dart
  /// receipt.columns([
  ///   ReceiptColumn('2', width: 2, align: ReceiptAlign.right),
  ///   ReceiptColumn('Flat white'),
  ///   ReceiptColumn('7.00', width: 7, align: ReceiptAlign.right),
  /// ]);
  /// ```
  ///
  /// With a wide [size] the row has half the columns of the paper, and the
  /// widths and [gap] count characters of that size: a column of width 4
  /// takes eight columns of the paper. So a wide row does not line up with
  /// normal rows that use the same widths.
  ///
  /// [underline] and [inverted] work as for [text] and are for the heading
  /// of a table: the line runs under each line of the row from its first to
  /// its last character, through the gaps between the cells.
  ///
  /// Throws an [ArgumentError] when [columns] is empty, a width is below
  /// one, [gap] is negative, the columns do not fit on the paper, or
  /// [underline] and [inverted] are both set.
  void columns(
    List<ReceiptColumn> columns, {
    int gap = 1,
    bool bold = false,
    ReceiptSize size = ReceiptSize.normal,
    bool underline = false,
    bool inverted = false,
  }) {
    final lines = layoutColumns(columns, size.columnsOn(width), gap: gap);
    _items.add(
      _Lines(
        lines,
        bold: bold,
        size: size,
        underline: underline,
        inverted: inverted,
      ),
    );
  }

  /// Adds a line across the paper made of [character].
  ///
  /// A letter typed as a letter and its combining mark counts as the one
  /// letter, as in text.
  ///
  /// Throws an [ArgumentError] unless [character] is one visible character.
  void rule([String character = '-']) {
    final one = oneCharacter(character, 'character');
    _items.add(_Lines([one * width], bold: false));
  }

  /// Adds a QR code with [data] as its content, for example a link to the
  /// digital receipt.
  ///
  /// The printer draws the symbol: [moduleSize] is the edge of one square in
  /// printer dots, from 1 to 16, and [correction] says how much damage the
  /// code survives. The printer picks the smallest symbol that holds the
  /// content; a symbol wider than the paper is not printed, so keep the
  /// content short or the modules small on narrow paper.
  ///
  /// Text output shows the content in brackets, `[QR: ...]`.
  ///
  /// Throws an [ArgumentError] when [data] is empty or longer than a QR code
  /// holds at [correction], and a [RangeError] for a [moduleSize] outside
  /// 1 to 16.
  void qrCode(
    String data, {
    int moduleSize = 6,
    ReceiptQrCorrection correction = ReceiptQrCorrection.medium,
    ReceiptAlign align = ReceiptAlign.center,
  }) {
    RangeError.checkValueInInterval(moduleSize, 1, 16, 'moduleSize');
    final commands = qrCommands(
      qrBytes(data, correction),
      moduleSize: moduleSize,
      correction: correction,
    );
    _items.add(_Code(codeLines('QR', data, width, align), commands, align));
  }

  /// Adds a PDF417 symbol with [data] as its content: the stacked code on
  /// boarding passes and parcel labels, which a laser scanner reads that
  /// cannot read a QR code.
  ///
  /// The printer draws the symbol. [columns] is the number of codewords in
  /// a row, from 1 to 30, and [rows] the number of rows, from 3 to 90; 0
  /// leaves either to the printer, which then fits the symbol to the paper.
  /// [moduleWidth] is the width of the thinnest bar in printer dots, from 2
  /// to 8, and [rowHeight] the height of a row in modules, from 2 to 8.
  /// [truncated] prints the narrower form without the indicator column on
  /// the right, for paper that is not folded or scratched before it is
  /// read.
  ///
  /// [correction] is the level from 0 to 8: each step doubles the codewords
  /// kept for repair, from 2 to 512. Without it the level is the one the
  /// standard recommends for the size of the content, 2 to 5.
  ///
  /// The content is sent as UTF-8. Its length is checked against what a
  /// symbol holds when every byte is stored as a byte, 1108 bytes at level
  /// 0. A printer packs digits and plain text tighter than that, so the
  /// limit is on the safe side and turns away long content of digits that
  /// a symbol could hold. A symbol wider or taller than the printer allows
  /// is not printed, and neither is one whose content does not fit into
  /// [columns] times [rows].
  ///
  /// Text output shows the content in brackets, `[PDF417: ...]`.
  ///
  /// Throws an [ArgumentError] when [data] is empty or too long for the
  /// level, or when [columns] times [rows] is more than the 928 codewords
  /// of the largest symbol, and a [RangeError] for a setting outside its
  /// range.
  void pdf417(
    String data, {
    int columns = 0,
    int rows = 0,
    int moduleWidth = 3,
    int rowHeight = 3,
    int? correction,
    bool truncated = false,
    ReceiptAlign align = ReceiptAlign.center,
  }) {
    RangeError.checkValueInInterval(columns, 0, 30, 'columns');
    if (rows != 0) RangeError.checkValueInInterval(rows, 3, 90, 'rows');
    RangeError.checkValueInInterval(moduleWidth, 2, 8, 'moduleWidth');
    RangeError.checkValueInInterval(rowHeight, 2, 8, 'rowHeight');
    if (correction != null) {
      RangeError.checkValueInInterval(correction, 0, 8, 'correction');
    }
    if (columns * rows > 928) {
      throw ArgumentError.value(
        '$columns x $rows',
        'columns, rows',
        'A PDF417 symbol has at most 928 codewords',
      );
    }
    final (bytes, level) = pdf417Bytes(data, correction);
    final commands = pdf417Commands(
      bytes,
      columns: columns,
      rows: rows,
      moduleWidth: moduleWidth,
      rowHeight: rowHeight,
      correction: level,
      truncated: truncated,
    );
    _items.add(_Code(codeLines('PDF417', data, width, align), commands, align));
  }

  /// Adds a barcode of [type] with [data] as its content.
  ///
  /// The printer draws the bars: [height] is in printer dots, from 1 to
  /// 255, and [moduleWidth] is the width of the thinnest bar in dots, from
  /// 2 to 6. [text] says whether the printer writes the content in readable
  /// characters above or below the bars. A barcode wider than the paper is
  /// not printed.
  ///
  /// An EAN or UPC-A number may come with or without its check digit; it is
  /// checked or added here, and both outputs carry the full number. A UPC-E
  /// number may be the six digits alone, or a UPC-A number that has a short
  /// form; text output shows its eight digits. Code 39 and ITF are sent as
  /// given, without a check digit of their own. A Codabar number is sent
  /// with its start and stop character, `A` at both ends when [data] has
  /// none. Code 93 is sent as given; the printer adds its check characters.
  /// Text output shows the content in brackets, for example
  /// `[EAN-13: 4006381333931]`.
  ///
  /// The kinds are those of the ESC/POS command `GS k`. Not every printer
  /// has all of them, so check the manual or the self-test page of yours.
  ///
  /// Throws an [ArgumentError] when [data] is not valid for [type], and a
  /// [RangeError] for a [height] or [moduleWidth] outside its range.
  void barcode(
    String data, {
    ReceiptBarcode type = ReceiptBarcode.code128,
    int height = 80,
    int moduleWidth = 2,
    ReceiptBarcodeText text = ReceiptBarcodeText.below,
    ReceiptAlign align = ReceiptAlign.center,
  }) {
    RangeError.checkValueInInterval(height, 1, 255, 'height');
    RangeError.checkValueInInterval(moduleWidth, 2, 6, 'moduleWidth');
    final content = barcodeContent(type, data);
    final commands = barcodeCommands(
      type,
      content,
      height: height,
      moduleWidth: moduleWidth,
      text: text,
    );
    _items.add(
      _Code(codeLines(type.label, content, width, align), commands, align),
    );
  }

  /// Adds [image], for example the logo at the top of the receipt.
  ///
  /// The dots are sent as they are: one dot of the image is one dot of the
  /// printer. A [size] other than normal lets the printer double them, so
  /// [ReceiptSize.large] prints a logo of 96 dots 192 dots wide from a
  /// quarter of the bytes.
  ///
  /// The image is printed at the left edge. To centre it or move it to the
  /// right, pass [paperDots], the number of dots the printer has across
  /// the paper: usually 384 on 58 mm paper and 576, on some models 512, on
  /// 80 mm paper; the manual has the number. The image is then moved with
  /// white dots in front of every row, the way text is moved with spaces,
  /// and an image wider than the paper throws here; a printer would not
  /// print the part that does not fit.
  ///
  /// An image starts on a line of its own and the next item starts below
  /// it. Text output shows a line with the size on paper in brackets,
  /// `[Image: 96 x 40 dots]`.
  ///
  /// Throws an [ArgumentError] when [align] is not the left edge and
  /// [paperDots] is missing, or when the image is wider than [paperDots].
  void image(
    ReceiptImage image, {
    ReceiptAlign align = ReceiptAlign.left,
    ReceiptSize size = ReceiptSize.normal,
    int? paperDots,
  }) {
    final padding = imagePadding(image.width, align, size, paperDots);
    _items.add(
      _Image(
        codeLines('Image', imageLabel(image, size), width, align),
        imageCommands(image, size: size, padding: padding),
      ),
    );
  }

  /// Adds everything [other] contains, in its order, as if the same calls
  /// had been made on this receipt.
  ///
  /// For the parts every receipt of a shop has: build the header or the
  /// footer once and add it to each receipt.
  ///
  /// ```dart
  /// final header = Receipt(width: 32)
  ///   ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
  ///   ..rule();
  ///
  /// final receipt = Receipt(width: 32)
  ///   ..add(header)
  ///   ..row('2 x Flat white', '7.00');
  /// ```
  ///
  /// The content is taken as it is now: what is added to [other] later
  /// does not appear here, and [other] is not changed. A receipt can be
  /// added any number of times, to itself as well, which doubles it.
  ///
  /// Throws an [ArgumentError] when [other] has another [width]: its lines
  /// were laid out on that width when they were added and cannot be laid
  /// out again.
  void add(Receipt other) {
    if (other.width != width) {
      throw ArgumentError.value(
        other.width,
        'other.width',
        'Was laid out on ${other.width} columns, this receipt has $width',
      );
    }
    _items.addAll(other._items.toList());
  }

  /// Adds [lines] empty lines.
  ///
  /// Throws a [RangeError] outside 1 to 255, the range of the printer command.
  void feed([int lines = 1]) {
    RangeError.checkValueInInterval(lines, 1, 255, 'lines');
    _items.add(_Feed(lines));
  }

  /// Cuts the paper here. A [partial] cut leaves a small bridge, so the
  /// receipt stays on the printer until somebody tears it off.
  ///
  /// Feed a few lines first: the cutter sits above the print head. Text
  /// output ignores the cut.
  void cut({bool partial = false}) {
    _items.add(_Cut(partial: partial));
  }

  /// Opens the cash drawer that is plugged into the printer.
  ///
  /// The printer sends a pulse down [pin] that lasts [on] and then waits
  /// [off] before the next one. The defaults, 50 and 500 milliseconds, open
  /// common drawers; a drawer that stays shut usually needs a longer pulse,
  /// and its data sheet has the number. Times are sent in steps of two
  /// milliseconds.
  ///
  /// The drawer opens when the printer reaches this point of the job, so
  /// call it first to open the drawer while the receipt prints, or last to
  /// open it when the paper is out. Text output ignores it.
  ///
  /// Throws a [RangeError] when [on] or [off] is outside 2 to 510
  /// milliseconds, the range of the printer command.
  void openDrawer({
    ReceiptDrawerPin pin = ReceiptDrawerPin.pin2,
    Duration on = const Duration(milliseconds: 50),
    Duration off = const Duration(milliseconds: 500),
  }) {
    _items.add(_Drawer(drawerCommand(pin, on, off)));
  }

  /// The receipt line by line, without line endings.
  ///
  /// A QR code, PDF417 symbol or barcode is a line with its kind and
  /// content in brackets, an image a line with its size.
  ///
  /// A line of double-width text has a space after each character, so it
  /// takes the columns it takes on paper. Double height cannot be shown in
  /// text: such a line is one line here and two line heights on paper.
  List<String> toLines() => [
    for (final item in _items)
      ...switch (item) {
        _Lines(:final lines, :final size) when size.isWide => lines.map(spread),
        _Lines(:final lines) => lines,
        _Code(:final lines) || _Image(:final lines) => lines,
        _Feed(:final lines) => List.filled(lines, ''),
        _Cut() || _Drawer() => const <String>[],
      },
  ];

  /// The receipt as plain text, every line ending with a line feed.
  ///
  /// For previews, logs and tests: the columns are the ones the printer
  /// prints, because alignment is done with spaces in both outputs.
  String toText() => toLines().map((line) => '$line\n').join();

  /// The characters of this receipt that [charset] does not have and that
  /// [toEscPos] would print as `?`, each once, in the order they appear on
  /// the receipt. Empty when the receipt prints as [toText] shows it.
  ///
  /// Check it before a receipt goes to the printer, or in a test over the
  /// texts a shop prints, so that a missing letter is found on a screen and
  /// not on paper:
  ///
  /// ```dart
  /// final missing = receipt.missing(ReceiptCharset.pc852);
  /// if (missing.isNotEmpty) log('prints as ?: ${missing.join(' ')}');
  /// ```
  ///
  /// Covers what is printed as text: [text], [row], [columns] and the
  /// character of a [rule]. The content of a QR code, PDF417 symbol or
  /// barcode is not encoded in the code page and is left out.
  Set<String> missing(ReceiptCharset charset) => {
    for (final item in _items)
      if (item is _Lines)
        for (final line in item.lines) ...charset.missing(line),
  };

  /// The receipt as bytes for a printer that understands ESC/POS.
  ///
  /// Starts by resetting the printer (`ESC @`), so settings left behind by an
  /// earlier job do not leak into this one. Text is encoded in [charset],
  /// Windows-1252 unless you pass another, and characters the code page does
  /// not have are printed as `?`.
  ///
  /// With [codePage], the printer is told which character table to use
  /// (`ESC t n`). The number depends on the printer; on Epson-compatible
  /// models PC857 is 13, PC737 is 14, Windows-1252 is 16, PC866 is 17, PC852
  /// is 18, PC858 is 19 and PC775 is 33, and [ReceiptCharset.epsonTable]
  /// has that number for each code page. Without [codePage], only ASCII is
  /// certain to print as written.
  ///
  /// Throws a [RangeError] when [codePage] is outside 0 to 255.
  Uint8List toEscPos({
    int? codePage,
    ReceiptCharset charset = ReceiptCharset.windows1252,
  }) {
    const esc = 0x1B;
    const gs = 0x1D;
    const lineFeed = 0x0A;

    final bytes = BytesBuilder()..add([esc, 0x40]);
    if (codePage != null) {
      RangeError.checkValueInInterval(codePage, 0, 255, 'codePage');
      bytes.add([esc, 0x74, codePage]);
    }
    for (final item in _items) {
      switch (item) {
        case _Lines(
          :final lines,
          :final bold,
          :final size,
          :final underline,
          :final inverted,
        ):
          // GS ! n: the high half of n is the width, the low half the
          // height, each as the multiplier minus one.
          final scale = (size.isWide ? 0x10 : 0) | (size.isTall ? 0x01 : 0);
          final columns = size.columnsOn(width);
          if (bold) bytes.add([esc, 0x45, 1]);
          if (scale != 0) bytes.add([gs, 0x21, scale]);
          // GS B 1: white on black. Only printed characters get the black
          // background, so every line is filled up with spaces to the edge.
          if (inverted) bytes.add([gs, 0x42, 1]);
          for (final line in lines) {
            if (inverted) {
              bytes.add(charset.encode(line.padRight(columns)));
            } else if (underline && line.trim().isNotEmpty) {
              // ESC - 1: a line one dot thick, switched on after the spaces
              // that place the text, because a space is underlined too.
              final text = line.trimLeft();
              bytes
                ..add(
                  charset.encode(line.substring(0, line.length - text.length)),
                )
                ..add([esc, 0x2D, 1])
                ..add(charset.encode(text))
                ..add([esc, 0x2D, 0]);
            } else {
              bytes.add(charset.encode(line));
            }
            bytes.addByte(lineFeed);
          }
          if (inverted) bytes.add([gs, 0x42, 0]);
          if (scale != 0) bytes.add([gs, 0x21, 0]);
          if (bold) bytes.add([esc, 0x45, 0]);
        case _Code(:final commands, :final align):
          // The printer draws the symbol, so it has to place it as well:
          // ESC a 1 is the middle, 2 the right edge, 0 back to the left.
          if (align != ReceiptAlign.left) {
            bytes.add([esc, 0x61, align == ReceiptAlign.center ? 1 : 2]);
          }
          bytes.add(commands);
          if (align != ReceiptAlign.left) bytes.add([esc, 0x61, 0]);
        case _Image(:final commands):
          bytes.add(commands);
        case _Feed(:final lines):
          bytes.add([esc, 0x64, lines]);
        case _Cut(:final partial):
          // GS V with feed to the cutter: 65 cuts through, 66 leaves a bridge.
          bytes.add([gs, 0x56, partial ? 66 : 65, 0]);
        case _Drawer(:final command):
          bytes.add(command);
      }
    }
    return bytes.toBytes();
  }
}
