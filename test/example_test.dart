@TestOn('vm')
library;

import 'dart:io';

import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// Runs the example the way the README says and reads what it prints.
///
/// The Turkish receipt of the example has a name typed as a letter and a
/// combining mark. These tests hold the example to what its comment says
/// about it. One group holds the first receipt: what the example prints
/// at its start, the two byte counts, and the receipt the README shows
/// under "Example". One holds the three receipts that follow it: the
/// table, the leaders, and the note and extra under their articles.
/// Another holds the three with codes the printer draws: the QR code and
/// the order number, the seven kinds of barcode, and the PDF417 label. One
/// holds the pictures: the cup above the name of the shop with its byte
/// count, and the rows of dots the example prints for a dither, a scaled
/// disc, a turned arrow, a trimmed logo and an inverted mark. The last
/// holds what the example ends with: the cash sale that opens the drawer,
/// the receipt put together from a header and a footer, the Polish and the
/// Greek receipt with their byte counts, and the two lines that say what
/// would print as "?".
void main() {
  const examplePath = 'example/receipt_builder_example.dart';
  const cedilla = '\u0327';

  late ProcessResult result;
  late List<String> printed;

  setUpAll(() {
    result = Process.runSync(Platform.resolvedExecutable, ['run', examplePath]);
    printed = (result.stdout as String).split('\n');
  });

  // The receipt of the example, with the name typed as whole letters.
  Receipt composed() => Receipt(width: 32)
    ..row('Türk kahvesi', '45,00')
    ..row('Kaşarlı tost', '120,00')
    ..rule('─')
    ..row('TOPLAM TRY', '165,00', bold: true);

  test('the example runs and prints nothing as an error', () {
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect(result.stderr, isEmpty);
  });

  test('the name in the example is typed as a letter and its mark', () {
    final source = File(examplePath).readAsStringSync();
    expect(source, contains(r"..row('Kas\u0327arlı tost', '120,00')"));
    expect(source, isNot(contains('Kaşarlı')));
  });

  test('the Turkish receipt prints the name as whole letters', () {
    final lines = composed().toLines();
    final start = printed.indexOf(lines.first);
    expect(start, isNot(-1), reason: 'first line of the Turkish receipt');
    expect(printed.sublist(start, start + lines.length), lines);
    expect(lines[1], 'Kaşarlı tost              120,00');
    expect(result.stdout, isNot(contains(cedilla)));
  });

  test('every line of the Turkish receipt fills the paper', () {
    for (final line in composed().toLines()) {
      expect(line.runes.length, 32, reason: line);
    }
  });

  test('the byte count is the one of the name typed as whole letters', () {
    final bytes = composed().toEscPos(
      charset: ReceiptCharset.pc857,
      codePage: 13,
    );
    expect(printed, contains('${bytes.length} bytes as PC857'));
    expect(composed().missing(ReceiptCharset.pc857), isEmpty);
  });

  test('typed with the mark the receipt has the same bytes', () {
    final typed = Receipt(width: 32)
      ..row('Türk kahvesi', '45,00')
      ..row('Kas${cedilla}arlı tost', '120,00')
      ..rule('─')
      ..row('TOPLAM TRY', '165,00', bold: true);
    expect(typed.toLines(), composed().toLines());
    expect(
      typed.toEscPos(charset: ReceiptCharset.pc857, codePage: 13),
      composed().toEscPos(charset: ReceiptCharset.pc857, codePage: 13),
    );
  });

  group('the first receipt', () {
    // The receipt the example starts with. Its total is large; the one in
    // the README is bold only and names the currency.
    Receipt first() => Receipt(width: 32)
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

    test('the example starts with it, line for line', () {
      const paper = [
        '          CORNER CAFE',
        '        Open daily 8-18',
        '--------------------------------',
        '2 x Flat white              7.00',
        '1 x Cheese toastie with     6.50',
        'pickles and mustard',
        '--------------------------------',
        'T O T A L             1 3 . 5 0',
        '',
        '           Thank you!',
        '',
        '',
        '',
      ];
      expect(printed.sublist(0, paper.length), paper);
      // Three fed lines and the end of the text, then the table follows.
      expect(printed.sublist(paper.length, paper.length + 2), [
        '',
        'Qty Article         Each     EUR',
      ]);
      expect(first().toText().split('\n').sublist(0, paper.length), paper);
    });

    test('the example builds it with the calls of this file', () {
      final source = File(examplePath).readAsStringSync();
      expect(
        source,
        contains(
          "..row('TOTAL', '13.50', bold: true, size: ReceiptSize.large)",
        ),
      );
      expect(
        source,
        contains(
          "..row('1 x Cheese toastie with pickles and mustard', '6.50')",
        ),
      );
      expect(source, contains('print(receipt.toText());'));
    });

    test('the two byte counts are those of the receipt', () {
      final bytes = first().toEscPos(codePage: 16);
      final pc858 = first().toEscPos(
        charset: ReceiptCharset.pc858,
        codePage: 19,
      );
      expect(printed, contains('${bytes.length} bytes for the printer'));
      expect(printed, contains('${pc858.length} bytes as PC858'));
    });

    test('the README shows its receipt as the package lays it out', () {
      final readme = File('README.md').readAsStringSync();
      final start = readme.indexOf('\n## Example\n');
      final end = readme.indexOf('\n## ', start + 1);
      expect(start, isNot(-1));
      // The parts between the code fences: text, code, text, paper, ...
      final parts = readme.substring(start, end).split('```');
      expect(parts.length, greaterThanOrEqualTo(5));
      final code = parts[1];
      final paper = parts[3];
      expect(code, startsWith('dart\n'));

      const calls = [
        'Receipt(width: 32)',
        "..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)",
        "..text('Open daily 8-18', align: ReceiptAlign.center)",
        '..rule()',
        "..row('2 x Flat white', '7.00')",
        "..row('1 x Cheese toastie with pickles and mustard', '6.50')",
        '..rule()',
        "..row('TOTAL EUR', '13.50', bold: true)",
        '..feed()',
        "..text('Thank you!', align: ReceiptAlign.center)",
        '..feed(3)',
        '..cut();',
      ];
      // The calls are in the block, one after the other.
      final lines = code.split('\n').map((line) => line.trim()).toList();
      final from = lines.indexWhere((line) => line.endsWith(calls.first));
      expect(from, isNot(-1));
      expect(lines.sublist(from + 1, from + calls.length), calls.sublist(1));

      final shown = Receipt(width: 32)
        ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
        ..text('Open daily 8-18', align: ReceiptAlign.center)
        ..rule()
        ..row('2 x Flat white', '7.00')
        ..row('1 x Cheese toastie with pickles and mustard', '6.50')
        ..rule()
        ..row('TOTAL EUR', '13.50', bold: true)
        ..feed()
        ..text('Thank you!', align: ReceiptAlign.center)
        ..feed(3)
        ..cut();
      // The block leaves out the empty lines the paper is fed at the end.
      final text = shown.toText().replaceFirst(RegExp(r'\n+$'), '');
      expect(paper, '\n$text\n');
    });
  });

  group('the table, the leaders and the extras', () {
    // The three receipts the example prints after the first one, built
    // here with the calls of the example.
    const right = ReceiptAlign.right;
    List<ReceiptColumn> line(String qty, String name, String each, String sum) {
      return [
        ReceiptColumn(qty, width: 3, align: right),
        ReceiptColumn(name),
        ReceiptColumn(each, width: 6, align: right),
        ReceiptColumn(sum, width: 7, align: right),
      ];
    }

    Receipt table() => Receipt(width: 32)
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

    Receipt led() => Receipt(width: 42)
      ..text('YOUR ORDER', align: ReceiptAlign.center, fill: '-')
      ..row('2 x Flat white', '7.00', fill: '.')
      ..row('1 x Cheese toastie with pickles', '6.50', fill: '.')
      ..rule()
      ..row('TOTAL', '13.50', bold: true);

    Receipt extras() => Receipt(width: 32)
      ..row('1 x Flat white', '3.50')
      ..text('with oat milk, an extra shot and not too hot, please', indent: 4)
      ..row('1 x Cheese toastie', '6.50')
      ..row('+ pickles', '0.50', indent: 4);

    const tablePaper = [
      'Qty Article         Each     EUR',
      '--------------------------------',
      '  2 Flat white      3.50    7.00',
      '  1 Cheese          6.50    6.50',
      '    toastie with',
      '    pickles',
      '--------------------------------',
      'T O T A L             1 3 . 5 0',
    ];
    const ledPaper = [
      '--------------- YOUR ORDER ---------------',
      '2 x Flat white ...................... 7.00',
      '1 x Cheese toastie with pickles ..... 6.50',
      '------------------------------------------',
      'TOTAL                                13.50',
    ];
    const extrasPaper = [
      '1 x Flat white              3.50',
      '    with oat milk, an extra shot',
      '    and not too hot, please',
      '1 x Cheese toastie          6.50',
      '    + pickles               0.50',
    ];

    // Where the table starts: after the first receipt's 13 lines and the
    // line that ends its text.
    const tableAt = 14;

    test('the example prints the three, one after the other', () {
      // Every receipt is printed with `print(toText())`, so an empty line
      // follows its last one.
      final expected = [
        ...tablePaper,
        '',
        ...ledPaper,
        '',
        ...extrasPaper,
        '',
        // The receipt with the QR code comes next.
        '      Your receipt online',
      ];
      expect(printed.sublist(tableAt, tableAt + expected.length), expected);
    });

    test('the package lays them out as the example prints them', () {
      expect(table().toLines(), tablePaper);
      expect(led().toLines(), ledPaper);
      expect(extras().toLines(), extrasPaper);
    });

    test('the long article wraps inside its own column', () {
      final lines = table().toLines();
      // Three columns for the quantity and a space, then 13 for the name.
      expect(lines[3].substring(4, 17), 'Cheese       ');
      expect(lines[4], '    toastie with');
      expect(lines[5], '    pickles');
      // The prices stand on the first line of the article only.
      expect(lines[3], endsWith('6.50    6.50'));
    });

    test('the leaders end one space before the price', () {
      final lines = led().toLines();
      for (final line in lines) {
        expect(line.length, 42, reason: line);
      }
      expect(lines[1], matches(RegExp(r'^2 x Flat white \.+ 7\.00$')));
      expect(
        lines[2],
        matches(RegExp(r'^1 x Cheese toastie with pickles \.+ 6\.50$')),
      );
      // The heading has the same number of dashes on both sides.
      expect(lines[0], '${'-' * 15} YOUR ORDER ${'-' * 15}');
    });

    test('the note and the extra start four characters in', () {
      final lines = extras().toLines();
      expect(lines[1], startsWith('    with'));
      expect(lines[2], startsWith('    and'));
      expect(lines[4], startsWith('    + pickles'));
      // The price of the extra ends at the right edge, as the others do.
      expect(lines[4].length, 32);
      expect(lines[4], endsWith(' 0.50'));
      expect(lines[0].length, 32);
    });

    test('the example builds them with the calls of this file', () {
      final source = File(examplePath).readAsStringSync();
      for (final call in [
        "..columns(line('Qty', 'Article', 'Each', 'EUR'), bold: true)",
        "..columns(line('1', 'Cheese toastie with pickles', '6.50', '6.50'))",
        "ReceiptColumn('13.50', width: 6, align: right),",
        "..text('YOUR ORDER', align: ReceiptAlign.center, fill: '-')",
        "..row('1 x Cheese toastie with pickles', '6.50', fill: '.')",
        "..text('with oat milk, an extra shot and not too hot, please', indent: 4)",
        "..row('+ pickles', '0.50', indent: 4);",
        'print(table.toText());',
        'print(led.toText());',
        'print(extras.toText());',
      ]) {
        expect(source, contains(call), reason: call);
      }
    });
  });

  group('the codes, the labels and the return label', () {
    // The three receipts with codes, built here with the calls of the
    // example. In text a code is one centred line with its content in
    // brackets; the printer draws it from the bytes.
    Receipt codes() => Receipt(width: 32)
      ..text('Your receipt online', align: ReceiptAlign.center)
      ..qrCode('https://example.com/r/4711')
      ..feed()
      ..barcode('ORDER-4711');

    Receipt labels() => Receipt(width: 32)
      ..barcode('03600029145', type: ReceiptBarcode.upcA)
      ..barcode('042100005264', type: ReceiptBarcode.upcE)
      ..barcode('PART-4711', type: ReceiptBarcode.code39)
      ..barcode('00012345678905', type: ReceiptBarcode.itf)
      ..barcode('A40156B', type: ReceiptBarcode.codabar)
      ..barcode('Lot 7/b', type: ReceiptBarcode.code93)
      ..barcode('2026122100004711', type: ReceiptBarcode.code128C);

    Receipt label() => Receipt(width: 32)
      ..text('Return label', align: ReceiptAlign.center)
      ..pdf417('RMA-2026-004711', columns: 3);

    const codesPaper = [
      '      Your receipt online',
      '[QR: https://example.com/r/4711]',
      '',
      '     [CODE128: ORDER-4711]',
    ];
    const labelsPaper = [
      '     [UPC-A: 036000291452]',
      '       [UPC-E: 04252614]',
      '      [CODE39: PART-4711]',
      '     [ITF: 00012345678905]',
      '       [CODABAR: A40156B]',
      '       [CODE93: Lot 7/b]',
      '  [CODE128: 2026122100004711]',
    ];
    const labelPaper = [
      '          Return label',
      '   [PDF417: RMA-2026-004711]',
    ];

    // Where the codes start: after the first receipt (14 lines with the
    // end of its text) and the table, the leaders and the extras with an
    // empty line each (9, 6 and 6 lines).
    const codesAt = 35;

    test('the example prints the three, one after the other', () {
      final bytes = codes().toEscPos();
      final expected = [
        ...codesPaper,
        '',
        // The count is printed with a line end of its own after it.
        '${bytes.length} bytes with a QR code and a barcode',
        '',
        ...labelsPaper,
        '',
        ...labelPaper,
        '',
        // The receipt with the cup comes next.
        '     [Image: 32 x 24 dots]',
      ];
      expect(printed.sublist(codesAt, codesAt + expected.length), expected);
      expect(printed[codesAt - 1], isEmpty);
      expect(printed[codesAt - 2], '    + pickles               0.50');
    });

    test('the package lays them out as the example prints them', () {
      expect(codes().toLines(), codesPaper);
      expect(labels().toLines(), labelsPaper);
      expect(label().toLines(), labelPaper);
    });

    test('the byte count is 135, and the link is in the bytes', () {
      final bytes = codes().toEscPos();
      expect(bytes.length, 135);
      expect(printed, contains('135 bytes with a QR code and a barcode'));
      // The content of both codes goes to the printer as it was given.
      final sent = String.fromCharCodes(bytes);
      expect(sent, contains('https://example.com/r/4711'));
      expect(sent, contains('ORDER-4711'));
      expect(sent, contains('Your receipt online'));
      // The brackets are for reading only.
      expect(sent, isNot(contains('[QR:')));
      expect(sent, isNot(contains('[CODE128:')));
    });

    test('every code is one centred line with its content in brackets', () {
      final lines = [
        ...codes().toLines().skip(1),
        ...labels().toLines(),
        ...label().toLines().skip(1),
      ].where((line) => line.isNotEmpty).toList();
      expect(lines, hasLength(10));
      for (final line in lines) {
        final code = line.trimLeft();
        expect(code, matches(RegExp(r'^\[[A-Z0-9-]+: .+\]$')), reason: line);
        // Centred on 32 columns; an odd rest goes to the right, and the
        // line has no spaces at its end.
        expect(
          line.length - code.length,
          (32 - code.length) ~/ 2,
          reason: line,
        );
      }
      // The link fills the paper exactly.
      expect(codes().toLines()[1].length, 32);
    });

    test('the article numbers are shown as the scanner reads them', () {
      final lines = labels().toLines();
      // Eleven digits given, the check digit added.
      expect(lines[0].trim(), '[UPC-A: 036000291452]');
      // Twelve digits given, shown in the short form of eight.
      expect(lines[1].trim(), '[UPC-E: 04252614]');
      // The other five are shown as they were given.
      expect(lines[2].trim(), '[CODE39: PART-4711]');
      expect(lines[3].trim(), '[ITF: 00012345678905]');
      expect(lines[4].trim(), '[CODABAR: A40156B]');
      expect(lines[5].trim(), '[CODE93: Lot 7/b]');
      // Set C is a way to pack digits; the text names the symbology.
      expect(lines[6].trim(), '[CODE128: 2026122100004711]');
    });

    test('the example builds them with the calls of this file', () {
      final source = File(examplePath).readAsStringSync();
      for (final call in [
        "..text('Your receipt online', align: ReceiptAlign.center)",
        "..qrCode('https://example.com/r/4711')",
        "..barcode('ORDER-4711');",
        "..barcode('03600029145', type: ReceiptBarcode.upcA)",
        "..barcode('042100005264', type: ReceiptBarcode.upcE)",
        "..barcode('PART-4711', type: ReceiptBarcode.code39)",
        "..barcode('00012345678905', type: ReceiptBarcode.itf)",
        "..barcode('A40156B', type: ReceiptBarcode.codabar)",
        "..barcode('Lot 7/b', type: ReceiptBarcode.code93)",
        "..barcode('2026122100004711', type: ReceiptBarcode.code128C);",
        "..pdf417('RMA-2026-004711', columns: 3);",
        'print(codes.toText());',
        r"print('${codes.toEscPos().length} bytes with a QR code and a barcode\n');",
        'print(labels.toText());',
        'print(label.toText());',
      ]) {
        expect(source, contains(call), reason: call);
      }
    });
  });

  group('the cup and the pictures', () {
    // The pictures of the example, built here with its calls. In text an
    // image is one centred line with its size; the example prints the
    // others as rows of `#` and `.`, one character per dot.
    ReceiptImage cup() => ReceiptImage.fromRows([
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

    Receipt branded() => Receipt(width: 32)
      ..image(
        cup(),
        align: ReceiptAlign.center,
        size: ReceiptSize.large,
        paperDots: 384,
      )
      ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true);

    List<int> ramp() => [
      for (var y = 0; y < 4; y++)
        for (var x = 0; x < 32; x++) x * 255 ~/ 31,
    ];

    List<int> disc() => [
      for (var y = 0; y < 48; y++)
        for (var x = 0; x < 48; x++)
          (2 * x - 47) * (2 * x - 47) + (2 * y - 47) * (2 * y - 47) <= 47 * 47
              ? 0
              : 255,
    ];

    ReceiptImage arrow() => ReceiptImage.fromRows([
      '....#...',
      '.....#..',
      '########',
      '.....#..',
      '....#...',
    ]);

    ReceiptImage framed() => ReceiptImage.fromRows([
      '............',
      '............',
      '....###.....',
      '...#...#....',
      '...#...#....',
      '....###.....',
      '............',
    ]);

    const mark = ['..#..', '.###.', '#####', '.###.', '..#..'];
    List<int> onDark() => [
      for (final row in mark)
        for (final unit in row.codeUnits) ...[
          255,
          255,
          255,
          unit == 0x23 ? 255 : 0,
        ],
    ];

    const brandedPaper = [
      '     [Image: 32 x 24 dots]',
      '          CORNER CAFE',
    ];
    const scattered = [
      '##########.##.#.#.#..#..........',
      '######.#.##.##.#.#.#...#.#......',
      '#########.##.#.#.#..#.#.........',
      '####.##.##.##.#.#.#..#...#..#...',
    ];
    const regular = [
      '####.#.#.#.#.#.#...#............',
      '#########.###.#.#.#.#.#.#.#.....',
      '######.#.#.#.#.#.#...#..........',
      '###########.###.#.#.#.#.#.#.#...',
    ];
    const smallDisc = [
      '......####......',
      '....########....',
      '..############..',
      '..############..',
      '.##############.',
      '.##############.',
      '################',
      '################',
      '################',
      '################',
      '.##############.',
      '.##############.',
      '..############..',
      '..############..',
      '....########....',
      '......####......',
    ];
    const turned = [
      '..#..',
      '..#..',
      '..#..',
      '..#..',
      '#.#.#',
      '.###.',
      '..#..',
      '..#..',
    ];
    const trimmed = ['.###.', '#...#', '#...#', '.###.'];
    const withMargin = [
      '.......',
      '..###..',
      '.#...#.',
      '.#...#.',
      '..###..',
      '.......',
    ];
    const sideBySide = [
      '.....    ..#..',
      '.....    .###.',
      '.....    #####',
      '.....    .###.',
      '.....    ..#..',
    ];

    // Where the cup starts: after the codes (8 lines with the count and
    // the empty lines), the labels and the return label with an empty
    // line each (8 and 3 lines).
    const cupAt = 53;

    test('the example prints them, one after the other', () {
      final bytes = branded().toEscPos();
      final expected = [
        ...brandedPaper,
        '',
        // The count is printed with a line end of its own after it.
        '${bytes.length} bytes with the cup',
        '',
        ...scattered,
        '',
        ...regular,
        '',
        ...smallDisc,
        '',
        ...turned,
        '',
        ...trimmed,
        '',
        ...withMargin,
        '',
        ...sideBySide,
        '',
        // The cash receipt comes next.
        'TOTAL EUR                  13.50',
      ];
      expect(printed.sublist(cupAt, cupAt + expected.length), expected);
      expect(printed[cupAt - 1], isEmpty);
      expect(printed[cupAt - 2], '   [PDF417: RMA-2026-004711]');
    });

    test('the package makes them as the example prints them', () {
      expect(branded().toLines(), brandedPaper);
      expect(
        ReceiptImage.fromLuminance(
          ramp(),
          width: 32,
          dither: ReceiptDither.floydSteinberg,
        ).toRows(),
        scattered,
      );
      expect(
        ReceiptImage.fromLuminance(
          ramp(),
          width: 32,
          dither: ReceiptDither.ordered,
        ).toRows(),
        regular,
      );
      expect(
        ReceiptImage.fromLuminance(disc(), width: 48, scaleTo: 16).toRows(),
        smallDisc,
      );
      expect(arrow().rotated().toRows(), turned);
      expect(framed().trimmed().toRows(), trimmed);
      expect(framed().trimmed(margin: 1).toRows(), withMargin);
      final asItIs = ReceiptImage.fromRgba(onDark(), width: 5).toRows();
      final inverted = ReceiptImage.fromRgba(
        onDark(),
        width: 5,
        invert: true,
      ).toRows();
      expect([
        for (var y = 0; y < mark.length; y++) '${asItIs[y]}    ${inverted[y]}',
      ], sideBySide);
    });

    test('the byte count is 194, and the cup is sent at its own size', () {
      final bytes = branded().toEscPos();
      expect(bytes.length, 194);
      expect(printed, contains('194 bytes with the cup'));
      // The line says the size on paper: the printer doubles the 16 x 12
      // dots the image has.
      expect(cup().width, 16);
      expect(cup().height, 12);
      expect(branded().toLines().first.trim(), '[Image: 32 x 24 dots]');
      // The name of the shop is in the bytes; the line with the size is
      // for reading only.
      final sent = String.fromCharCodes(bytes);
      expect(sent, contains('CORNER CAFE'));
      expect(sent, isNot(contains('[Image:')));
    });

    test('both dithers go from black to white, each in its own way', () {
      for (final rows in [scattered, regular]) {
        expect(rows, hasLength(4));
        for (final row in rows) {
          expect(row.length, 32, reason: row);
          // Black at the dark end of the ramp, paper at the light end.
          expect(row, startsWith('####'), reason: row);
          expect(row, endsWith('...'), reason: row);
        }
      }
      expect(scattered, isNot(regular));
      // The ordered dither repeats: the ramp is the same in every row, so
      // rows a matrix apart would be equal. Four rows are one matrix.
      expect(regular.toSet(), hasLength(4));
    });

    test('the small disc is round: the same from every side', () {
      expect(smallDisc, hasLength(16));
      expect(smallDisc.reversed.toList(), smallDisc);
      for (final row in smallDisc) {
        expect(row.length, 16, reason: row);
        expect(row.split('').reversed.join(), row, reason: row);
      }
      // A quarter turn leaves it as it is.
      final small = ReceiptImage.fromLuminance(disc(), width: 48, scaleTo: 16);
      expect(small.rotated().toRows(), smallDisc);
    });

    test('the turned arrow points down and has the dots it had', () {
      int dots(List<String> rows) => rows.join().split('#').length - 1;
      expect(arrow().rotated().width, arrow().height);
      expect(arrow().rotated().height, arrow().width);
      expect(dots(turned), dots(arrow().toRows()));
      // The shaft runs down the middle, the head is at the lower end.
      for (final row in turned) {
        expect(row[2], '#', reason: row);
      }
      expect(turned[4], '#.#.#');
    });

    test('trimming takes the white edge off and changes no dot', () {
      int dots(List<String> rows) => rows.join().split('#').length - 1;
      expect(dots(trimmed), dots(framed().toRows()));
      expect(dots(withMargin), dots(trimmed));
      // The margin is one white dot on every side of the trimmed picture.
      expect(withMargin.first, '.' * 7);
      expect(withMargin.last, '.' * 7);
      expect([
        for (final row in withMargin.sublist(1, 5)) row.substring(1, 6),
      ], trimmed);
      expect(framed().isBlank, isFalse);
    });

    test('as it is the mark prints nothing, inverted it is the mark', () {
      final asItIs = ReceiptImage.fromRgba(onDark(), width: 5);
      expect(asItIs.isBlank, isTrue);
      expect(
        ReceiptImage.fromRgba(onDark(), width: 5, invert: true).toRows(),
        mark,
      );
    });

    test('the example builds them with the calls of this file', () {
      final source = File(examplePath).readAsStringSync();
      for (final call in [
        'paperDots: 384,',
        "..text('CORNER CAFE', align: ReceiptAlign.center, bold: true);",
        'print(branded.toText());',
        r"print('${branded.toEscPos().length} bytes with the cup\n');",
        'for (var x = 0; x < 32; x++) x * 255 ~/ 31,',
        'for (final dither in [ReceiptDither.floydSteinberg, ReceiptDither.ordered]) {',
        'ReceiptImage.fromLuminance(ramp, width: 32, dither: dither);',
        'ReceiptImage.fromLuminance(disc, width: 48, scaleTo: 16);',
        "print(arrow.rotated().toRows().join('\\n'));",
        "print(framed.trimmed().toRows().join('\\n'));",
        "print(framed.trimmed(margin: 1).toRows().join('\\n'));",
        "const mark = ['..#..', '.###.', '#####', '.###.', '..#..'];",
        'invert: true,',
        r"print('${asItIs[y]}    ${inverted[y]}');",
      ]) {
        expect(source, contains(call), reason: call);
      }
      // The rows of the cup, the arrow and the framed logo are the ones
      // of this file.
      for (final row in [
        ...cup().toRows(),
        ...arrow().toRows(),
        ...framed().toRows(),
      ]) {
        expect(source, contains("'$row',"), reason: row);
      }
    });
  });

  group('the cash sale, the parts and the other code pages', () {
    // The receipts the example ends with, built here with its calls.
    Receipt cash() => Receipt(width: 32)
      ..openDrawer()
      ..row('TOTAL EUR', '13.50', bold: true)
      ..row('Cash', '20.00')
      ..row('Change', '6.50')
      ..feed(3)
      ..cut();

    Receipt header() => Receipt(width: 32)
      ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
      ..rule();

    Receipt footer() => Receipt(width: 32)
      ..feed()
      ..text('Thank you!', align: ReceiptAlign.center);

    Receipt takeaway() => Receipt(width: 32)
      ..add(header())
      ..row('1 x Espresso to go', '2.40')
      ..add(footer());

    Receipt polish() => Receipt(width: 32)
      ..row('Pączek z różą', '4,50')
      ..row('Żurek', '18,00')
      ..rule('─')
      ..row('RAZEM PLN', '22,50', bold: true);

    Receipt greek() => Receipt(width: 32)
      ..row('Καφές ελληνικός', '2,50')
      ..row('Γλυκό του κουταλιού', '3,00')
      ..rule('─')
      ..row('ΣΥΝΟΛΟ EUR', '5,50', bold: true);

    const boxLine = '────────────────────────────────';

    // Where a run of lines starts in what the example printed.
    int startOf(List<String> lines) {
      for (var i = 0; i + lines.length <= printed.length; i++) {
        var same = true;
        for (var j = 0; same && j < lines.length; j++) {
          same = printed[i + j] == lines[j];
        }
        if (same) return i;
      }
      return -1;
    }

    test('the cash sale is printed line for line', () {
      const paper = [
        'TOTAL EUR                  13.50',
        'Cash                       20.00',
        'Change                      6.50',
        '',
        '',
        '',
      ];
      expect(cash().toLines(), paper);
      final start = startOf(paper);
      expect(start, isNot(-1), reason: 'the cash sale');
      // The end of the text, then the shop's name of the next receipt.
      expect(printed.sublist(start + paper.length, start + paper.length + 2), [
        '',
        '          CORNER CAFE',
      ]);
    });

    test('the drawer has no line in the text', () {
      final without = Receipt(width: 32)
        ..row('TOTAL EUR', '13.50', bold: true)
        ..row('Cash', '20.00')
        ..row('Change', '6.50')
        ..feed(3)
        ..cut();
      expect(cash().toText(), without.toText());
      expect(cash().toLines(), without.toLines());
    });

    test('the drawer opens before anything of the sale is printed', () {
      const pulse = [0x1B, 0x70, 0, 25, 250];
      final bytes = cash().toEscPos();
      List<int> places(List<int> part) => [
        for (var i = 0; i + part.length <= bytes.length; i++)
          if ([
            for (var j = 0; j < part.length; j++) bytes[i + j] == part[j],
          ].every((same) => same))
            i,
      ];

      expect(places(pulse), hasLength(1), reason: 'one pulse for the drawer');
      expect(places('TOTAL EUR'.codeUnits), hasLength(1));
      expect(
        places(pulse).single,
        lessThan(places('TOTAL EUR'.codeUnits).single),
      );
      // Five bytes more than the sale without it.
      final without = Receipt(width: 32)
        ..row('TOTAL EUR', '13.50', bold: true)
        ..row('Cash', '20.00')
        ..row('Change', '6.50')
        ..feed(3)
        ..cut();
      expect(bytes.length, without.toEscPos().length + pulse.length);
    });

    test('the receipt made of parts is printed line for line', () {
      const paper = [
        '          CORNER CAFE',
        '--------------------------------',
        '1 x Espresso to go          2.40',
        '',
        '           Thank you!',
      ];
      expect(takeaway().toLines(), paper);
      final start = startOf(paper);
      expect(start, isNot(-1), reason: 'the receipt made of parts');
      // The end of the text, then the first byte count.
      expect(printed.sublist(start + paper.length, start + paper.length + 2), [
        '',
        '270 bytes for the printer',
      ]);
    });

    test('added parts give the receipt the calls in a row give', () {
      final inARow = Receipt(width: 32)
        ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
        ..rule()
        ..row('1 x Espresso to go', '2.40')
        ..feed()
        ..text('Thank you!', align: ReceiptAlign.center);
      expect(takeaway().toText(), inARow.toText());
      expect(takeaway().toEscPos(), inARow.toEscPos());
      // The parts can be added to the next receipt as well.
      final head = header();
      final foot = footer();
      final one = Receipt(width: 32)
        ..add(head)
        ..row('1 x Espresso to go', '2.40')
        ..add(foot);
      final two = Receipt(width: 32)
        ..add(head)
        ..row('1 x Flat white', '3.50')
        ..add(foot);
      expect(one.toLines(), takeaway().toLines());
      expect(two.toLines()[2], '1 x Flat white              3.50');
      expect(head.toLines(), hasLength(2));
      expect(foot.toLines(), hasLength(2));
    });

    test('the Polish receipt is printed line for line', () {
      const paper = [
        'Pączek z różą               4,50',
        'Żurek                      18,00',
        boxLine,
        'RAZEM PLN                  22,50',
      ];
      expect(polish().toLines(), paper);
      final start = startOf(paper);
      expect(start, isNot(-1), reason: 'the Polish receipt');
      for (final line in paper) {
        expect(line.runes.length, 32, reason: line);
      }
      final bytes = polish().toEscPos(
        charset: ReceiptCharset.pc852,
        codePage: 18,
      );
      expect(printed.sublist(start + paper.length, start + paper.length + 2), [
        '',
        '${bytes.length} bytes as PC852',
      ]);
    });

    test('PC852 has every character of the Polish receipt', () {
      expect(polish().missing(ReceiptCharset.pc852), isEmpty);
      expect(polish().missing(ReceiptCharset.windows1252), {
        'ą',
        'ż',
        'Ż',
        '─',
      });
      // No euro sign: the example writes the currency out.
      expect(ReceiptCharset.pc852.missing('€'), {'€'});
      expect(polish().toText(), isNot(contains('€')));
      expect(polish().toText(), contains('PLN'));
    });

    test('the Greek receipt is printed line for line', () {
      const paper = [
        'Καφές ελληνικός             2,50',
        'Γλυκό του κουταλιού         3,00',
        boxLine,
        'ΣΥΝΟΛΟ EUR                  5,50',
      ];
      expect(greek().toLines(), paper);
      final start = startOf(paper);
      expect(start, isNot(-1), reason: 'the Greek receipt');
      for (final line in paper) {
        expect(line.runes.length, 32, reason: line);
      }
      final bytes = greek().toEscPos(
        charset: ReceiptCharset.pc737,
        codePage: 14,
      );
      expect(printed.sublist(start + paper.length, start + paper.length + 2), [
        '',
        '${bytes.length} bytes as PC737',
      ]);
    });

    test('PC737 and PC775 have no euro sign either', () {
      expect(ReceiptCharset.pc737.missing('€'), {'€'});
      expect(ReceiptCharset.pc775.missing('€'), {'€'});
      expect(greek().toText(), isNot(contains('€')));
      expect(greek().toText(), contains('EUR'));
    });

    test('a receipt of 32 columns and a letter per byte: the same count', () {
      // Three rows and a rule of 32 characters each, one of them bold: the
      // Polish, the Greek and the Turkish receipt have the same number of
      // bytes, each in its own code page.
      final inPc852 = polish().toEscPos(
        charset: ReceiptCharset.pc852,
        codePage: 18,
      );
      final inPc737 = greek().toEscPos(
        charset: ReceiptCharset.pc737,
        codePage: 14,
      );
      final inPc857 = composed().toEscPos(
        charset: ReceiptCharset.pc857,
        codePage: 13,
      );
      expect(inPc852.length, inPc737.length);
      expect(inPc857.length, inPc737.length);
      expect(printed, contains('${inPc852.length} bytes as PC852'));
      expect(printed, contains('${inPc737.length} bytes as PC737'));
      expect(inPc852, isNot(contains(0x3F)));
      expect(inPc737, isNot(contains(0x3F)));
    });

    test('the example ends with what would print as "?"', () {
      final inWindows1252 = greek().missing(ReceiptCharset.windows1252);
      expect(inWindows1252, hasLength(23));
      expect(inWindows1252.first, 'Κ');
      expect(greek().missing(ReceiptCharset.pc737), isEmpty);
      // Nothing follows the two lines but the end of the last one.
      expect(printed.sublist(printed.length - 3), [
        'windows1252: 23 characters print as "?", the first is Κ',
        'pc737: prints as written',
        '',
      ]);
    });

    test('what is missing in Windows-1252 is every Greek letter and the '
        'line', () {
      final inWindows1252 = greek().missing(ReceiptCharset.windows1252);
      final written = {
        ...'Καφές ελληνικός'.split(''),
        ...'Γλυκό του κουταλιού'.split(''),
        ...'ΣΥΝΟΛΟ'.split(''),
        '─',
      }..remove(' ');
      expect(inWindows1252, written);
      // In the order they are first written.
      expect(inWindows1252.take(5), ['Κ', 'α', 'φ', 'έ', 'ς']);
      final bytes = greek().toEscPos();
      expect(bytes.where((byte) => byte == 0x3F), isNotEmpty);
    });

    test('the example builds them with the calls of this file', () {
      final source = File(examplePath).readAsStringSync();
      for (final call in [
        '..openDrawer()',
        "..row('TOTAL EUR', '13.50', bold: true)",
        "..row('Cash', '20.00')",
        "..row('Change', '6.50')",
        'print(cash.toText());',
        '..add(header)',
        "..row('1 x Espresso to go', '2.40')",
        '..add(footer);',
        'print(takeaway.toText());',
        "..row('Pączek z różą', '4,50')",
        "..row('Żurek', '18,00')",
        "..row('RAZEM PLN', '22,50', bold: true);",
        'polish.toEscPos(charset: ReceiptCharset.pc852, codePage: 18);',
        r"print('${pc852.length} bytes as PC852');",
        "..row('Καφές ελληνικός', '2,50')",
        "..row('Γλυκό του κουταλιού', '3,00')",
        "..row('ΣΥΝΟΛΟ EUR', '5,50', bold: true);",
        'greek.toEscPos(charset: ReceiptCharset.pc737, codePage: 14);',
        r"print('${pc737.length} bytes as PC737');",
        '[ReceiptCharset.windows1252, ReceiptCharset.pc737]',
        'final missing = greek.missing(charset);',
        r"? '${charset.name}: prints as written'",
      ]) {
        expect(source, contains(call), reason: call);
      }
      // Three receipts end with a line of the box character.
      expect("..rule('─')".allMatches(source), hasLength(3));
    });
  });
}
