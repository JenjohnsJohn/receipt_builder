import 'package:receipt_builder/receipt_builder.dart';

void main() {
  final receipt = Receipt(width: 32)
    ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
    ..text('Open daily 8-18', align: ReceiptAlign.center)
    ..rule()
    ..row('2 x Flat white', '7.00')
    ..row('1 x Cheese toastie with pickles and mustard', '6.50')
    ..rule()
    ..row('TOTAL', '13.50', bold: true, size: ReceiptSize.large)
    ..feed()
    ..text('Thank you!', align: ReceiptAlign.center)
    ..feed(3)
    ..cut();

  // What the paper will show.
  print(receipt.toText());

  // The same order as a table: quantity, article, unit price, amount.
  const right = ReceiptAlign.right;
  List<ReceiptColumn> line(String qty, String name, String each, String sum) =>
      [
        ReceiptColumn(qty, width: 3, align: right),
        ReceiptColumn(name),
        ReceiptColumn(each, width: 6, align: right),
        ReceiptColumn(sum, width: 7, align: right),
      ];
  final table = Receipt(width: 32)
    ..columns(line('Qty', 'Article', 'Each', 'EUR'), bold: true)
    ..rule()
    ..columns(line('2', 'Flat white', '3.50', '7.00'))
    ..columns(line('1', 'Cheese toastie with pickles', '6.50', '6.50'))
    ..rule()
    ..columns(
      const [
        ReceiptColumn('TOTAL'),
        ReceiptColumn('13.50', width: 6, align: right),
      ],
      bold: true,
      size: ReceiptSize.large,
    );
  print(table.toText());

  // Leaders from the article to its price, for wide paper. A space stays
  // on each side of the dots.
  // The heading stands inside a rule: `fill:` on a text fills both sides.
  final led = Receipt(width: 42)
    ..text('YOUR ORDER', align: ReceiptAlign.center, fill: '-')
    ..row('2 x Flat white', '7.00', fill: '.')
    ..row('1 x Cheese toastie with pickles', '6.50', fill: '.')
    ..rule()
    ..row('TOTAL', '13.50', bold: true);
  print(led.toText());

  // A note and an extra under their article: every line of them starts
  // four characters in, and the price of the extra stays at the edge.
  final extras = Receipt(width: 32)
    ..row('1 x Flat white', '3.50')
    ..text('with oat milk, an extra shot and not too hot, please', indent: 4)
    ..row('1 x Cheese toastie', '6.50')
    ..row('+ pickles', '0.50', indent: 4);
  print(extras.toText());

  // A link to the digital receipt and an order number, drawn by the
  // printer. In text they are a line each, with the content in brackets.
  final codes = Receipt(width: 32)
    ..text('Your receipt online', align: ReceiptAlign.center)
    ..qrCode('https://example.com/r/4711')
    ..feed()
    ..barcode('ORDER-4711');
  print(codes.toText());
  print('${codes.toEscPos().length} bytes with a QR code and a barcode\n');

  // Other kinds of barcode. An article number gets its check digit, a UPC-A
  // number with zeros in the middle has a short form, and a number of
  // digits only is narrower in Code 128 set C.
  final labels = Receipt(width: 32)
    ..barcode('03600029145', type: ReceiptBarcode.upcA)
    ..barcode('042100005264', type: ReceiptBarcode.upcE)
    ..barcode('PART-4711', type: ReceiptBarcode.code39)
    ..barcode('00012345678905', type: ReceiptBarcode.itf)
    ..barcode('A40156B', type: ReceiptBarcode.codabar)
    ..barcode('Lot 7/b', type: ReceiptBarcode.code93)
    ..barcode('2026122100004711', type: ReceiptBarcode.code128C);
  print(labels.toText());

  // A PDF417 symbol, for scanners that read stacked codes and no QR codes.
  // Three codewords per row; the printer chooses the number of rows.
  final label = Receipt(width: 32)
    ..text('Return label', align: ReceiptAlign.center)
    ..pdf417('RMA-2026-004711', columns: 3);
  print(label.toText());

  // A small mark above the name of the shop, drawn with characters and
  // centred on 58 mm paper (384 dots). The printer doubles the dots, so
  // the cup is 32 dots wide on paper. Text output has a line with the size.
  final cup = ReceiptImage.fromRows([
    '....#...#...#...',
    '...#...#...#....',
    '....#...#...#...',
    '................',
    '.############...',
    '.############.#.',
    '.############..#',
    '.############..#',
    '.############.#.',
    '..##########....',
    '...########.....',
    '################',
  ]);
  final branded = Receipt(width: 32)
    ..image(
      cup,
      align: ReceiptAlign.center,
      size: ReceiptSize.large,
      paperDots: 384,
    )
    ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true);
  print(branded.toText());
  print('${branded.toEscPos().length} bytes with the cup\n');

  // Grey has to become dots. A ramp from black to white, 32 dots wide,
  // dithered both ways and shown as rows of `#` and `.`: scattered dots by
  // Floyd–Steinberg, a regular pattern by the ordered dither.
  final ramp = [
    for (var y = 0; y < 4; y++)
      for (var x = 0; x < 32; x++) x * 255 ~/ 31,
  ];
  for (final dither in [ReceiptDither.floydSteinberg, ReceiptDither.ordered]) {
    final shaded = ReceiptImage.fromLuminance(ramp, width: 32, dither: dither);
    print(shaded.toRows().join('\n'));
    print('');
  }

  // A picture of another size is scaled with `scaleTo:`. A black disc drawn
  // 48 dots across becomes one of 16: every dot is the average of the nine
  // it replaces, and the threshold decides after that.
  final disc = [
    for (var y = 0; y < 48; y++)
      for (var x = 0; x < 48; x++)
        (2 * x - 47) * (2 * x - 47) + (2 * y - 47) * (2 * y - 47) <= 47 * 47
            ? 0
            : 255,
  ];
  final small = ReceiptImage.fromLuminance(disc, width: 48, scaleTo: 16);
  print(small.toRows().join('\n'));
  print('');

  // A picture that is longer than the paper is wide is turned and printed
  // along the paper: a quarter turn clockwise, every dot moved, none
  // changed.
  final arrow = ReceiptImage.fromRows([
    '....#...',
    '.....#..',
    '########',
    '.....#..',
    '....#...',
  ]);
  print(arrow.rotated().toRows().join('\n'));
  print('');

  // A logo saved with white around it: the white rows are paper fed for
  // nothing. `trimmed()` takes the white edges off, `margin:` leaves or
  // gives an edge of that many dots.
  final framed = ReceiptImage.fromRows([
    '............',
    '............',
    '....###.....',
    '...#...#....',
    '...#...#....',
    '....###.....',
    '............',
  ]);
  print(framed.trimmed().toRows().join('\n'));
  print('');
  print(framed.trimmed(margin: 1).toRows().join('\n'));
  print('');

  // A mark made for a dark page, white on a transparent ground: as it is,
  // nothing of it would print. `invert:` turns the colours around and
  // keeps the alpha, so the mark is black and the ground stays paper.
  const mark = ['..#..', '.###.', '#####', '.###.', '..#..'];
  final onDark = [
    for (final row in mark)
      for (final unit in row.codeUnits) ...[
        255,
        255,
        255,
        unit == 0x23 ? 255 : 0,
      ],
  ];
  final asItIs = ReceiptImage.fromRgba(onDark, width: 5).toRows();
  final inverted = ReceiptImage.fromRgba(
    onDark,
    width: 5,
    invert: true,
  ).toRows();
  for (var y = 0; y < mark.length; y++) {
    print('${asItIs[y]}    ${inverted[y]}');
  }
  print('');

  // A cash sale: the drawer opens first, so the change can be counted
  // while the receipt prints. Text output has no line for it.
  final cash = Receipt(width: 32)
    ..openDrawer()
    ..row('TOTAL EUR', '13.50', bold: true)
    ..row('Cash', '20.00')
    ..row('Change', '6.50')
    ..feed(3)
    ..cut();
  print(cash.toText());

  // The parts every receipt of the shop has are built once and added.
  final header = Receipt(width: 32)
    ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
    ..rule();
  final footer = Receipt(width: 32)
    ..feed()
    ..text('Thank you!', align: ReceiptAlign.center);
  final takeaway = Receipt(width: 32)
    ..add(header)
    ..row('1 x Espresso to go', '2.40')
    ..add(footer);
  print(takeaway.toText());

  // What goes to the printer, over whatever connection the app has
  // (Bluetooth, USB, a socket on port 9100).
  final bytes = receipt.toEscPos(codePage: 16);
  print('${bytes.length} bytes for the printer');

  // For a printer that has PC858 and no Windows-1252 table.
  final pc858 = receipt.toEscPos(charset: ReceiptCharset.pc858, codePage: 19);
  print('${pc858.length} bytes as PC858');

  // Polish letters need PC852, which has no euro sign: the currency is
  // written out. The same calls with ReceiptCharset.pc866 print Cyrillic.
  final polish = Receipt(width: 32)
    ..row('Pączek z różą', '4,50')
    ..row('Żurek', '18,00')
    ..rule('─')
    ..row('RAZEM PLN', '22,50', bold: true);
  print(polish.toText());
  final pc852 = polish.toEscPos(charset: ReceiptCharset.pc852, codePage: 18);
  print('${pc852.length} bytes as PC852');

  // Greek needs PC737 and Lithuanian, Latvian or Estonian PC775. Neither has
  // a euro sign either.
  final greek = Receipt(width: 32)
    ..row('Καφές ελληνικός', '2,50')
    ..row('Γλυκό του κουταλιού', '3,00')
    ..rule('─')
    ..row('ΣΥΝΟΛΟ EUR', '5,50', bold: true);
  print(greek.toText());
  final pc737 = greek.toEscPos(charset: ReceiptCharset.pc737, codePage: 14);
  print('${pc737.length} bytes as PC737');

  // Turkish needs PC857. The name of the toastie arrives the way a file
  // name from macOS or text pasted from a PDF does: its "ş" is an "s" and
  // the combining cedilla U+0327. It prints as the one letter, in one
  // column and one byte.
  final turkish = Receipt(width: 32)
    ..row('Türk kahvesi', '45,00')
    ..row('Kas\u0327arlı tost', '120,00')
    ..rule('─')
    ..row('TOPLAM TRY', '165,00', bold: true);
  print(turkish.toText());
  final pc857 = turkish.toEscPos(charset: ReceiptCharset.pc857, codePage: 13);
  print('${pc857.length} bytes as PC857');

  // What would print as "?": asked before the receipt goes to the printer.
  for (final charset in [ReceiptCharset.windows1252, ReceiptCharset.pc737]) {
    final missing = greek.missing(charset);
    print(
      missing.isEmpty
          ? '${charset.name}: prints as written'
          : '${charset.name}: ${missing.length} characters print as "?", '
                'the first is ${missing.first}',
    );
  }
}
