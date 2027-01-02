# receipt_builder

[![CI](https://github.com/JenjohnsJohn/receipt_builder/actions/workflows/ci.yml/badge.svg)](https://github.com/JenjohnsJohn/receipt_builder/actions/workflows/ci.yml)
[![pub package](https://img.shields.io/pub/v/receipt_builder.svg)](https://pub.dev/packages/receipt_builder)

Lay out a receipt on a fixed number of columns in pure Dart, then read it as plain text or as ESC/POS bytes for a thermal printer. No dependencies, no Flutter, no platform code: it runs in an app, on a server and in a test.

> Status: published on [pub.dev](https://pub.dev/packages/receipt_builder). The ESC/POS bytes are pinned by tests, command by command; they have not been run on a physical printer yet.

## Example

```dart
import 'package:receipt_builder/receipt_builder.dart';

final receipt = Receipt(width: 32)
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

print(receipt.toText());
```

```
          CORNER CAFE
        Open daily 8-18
--------------------------------
2 x Flat white              7.00
1 x Cheese toastie with     6.50
pickles and mustard
--------------------------------
TOTAL EUR                  13.50

           Thank you!
```

The same receipt for the printer:

```dart
final bytes = receipt.toEscPos(codePage: 16);
// Send the bytes over the connection your app already has:
// Bluetooth, USB, or a socket on port 9100.
```

## Leaders

On wide paper the eye loses the line between an article and its price. `fill:` on `row` puts a character into the gap on the first line, with a space on each side:

```dart
final receipt = Receipt(width: 32)
  ..row('2 x Flat white', '7.00', fill: '.')
  ..row('1 x Cheese toastie with pickles and mustard', '6.50', fill: '.')
  ..row('1 x Sparkling water, large', '3.90', fill: '.')
  ..rule()
  ..row('TOTAL EUR', '17.40', bold: true);
```

```
2 x Flat white ............ 7.00
1 x Cheese toastie with ... 6.50
pickles and mustard
1 x Sparkling water, large  3.90
--------------------------------
TOTAL EUR                  17.40
```

The leader needs three columns, one for a character and a space on each side; a narrower gap stays empty, as in the third row. Only the first line of a row is filled, because that is the line the price is on. A row with an empty left or right text gets no leader. The character is text like the rest of the row: it is bold, large or underlined with it, and it has to be in the code page (a full stop is in every one; a middle dot `·` is in all but PC852, and `missing` names a character that would print as `?`).

## A heading inside a rule

`fill:` on `text` fills the columns beside the text, again with a space between the two. Centred, that is a heading inside a line across the paper:

```dart
final receipt = Receipt(width: 32)
  ..text('DRINKS', align: ReceiptAlign.center, fill: '-')
  ..row('2 x Flat white', '7.00')
  ..text('FOOD', align: ReceiptAlign.center, fill: '-')
  ..row('1 x Cheese toastie', '6.50')
  ..rule()
  ..row('TOTAL EUR', '13.50', bold: true)
  ..feed()
  ..text('COPY', align: ReceiptAlign.center, fill: '*', bold: true);
```

```
------------ DRINKS ------------
2 x Flat white              7.00
------------- FOOD -------------
1 x Cheese toastie          6.50
--------------------------------
TOTAL EUR                  13.50

************* COPY *************
```

Text at the left edge is filled up to the right edge, text at the right edge from the left one. A side needs two columns, a space and a character; a side of one column stays empty, and a line that takes the whole width is printed as it is. Every line of a wrapped text is filled, an empty line stays empty. An odd spare column of a centred line is on the right, where it is without `fill:`, so the text does not move when the fill is added. As in a row, the character is text: bold, large or underlined with the heading, and it has to be in the code page.

## Notes and extras under an article

`indent:` on `text` and `row` starts every line a few characters in from the left edge, and the text wraps in the columns that remain. A note or an extra then stays under its article on every line:

```dart
final receipt = Receipt(width: 32)
  ..row('1 x Flat white', '3.50')
  ..text('with oat milk, an extra shot and not too hot, please', indent: 4)
  ..row('1 x Cheese toastie', '6.50')
  ..row('+ pickles', '0.50', indent: 4)
  ..row('+ mustard from the farm next door', '0.80', indent: 4)
  ..rule()
  ..row('TOTAL EUR', '11.30', bold: true);
```

```
1 x Flat white              3.50
    with oat milk, an extra shot
    and not too hot, please
1 x Cheese toastie          6.50
    + pickles               0.50
    + mustard from the farm 0.80
    next door
--------------------------------
TOTAL EUR                  11.30
```

The price of an indented row still ends at the right edge, and a leader (`fill:`) runs from the indented text to it. The indent counts characters of the item's size, so two characters of wide text are four columns of the paper. An underline starts at the text; the black of an inverted line starts at the edge of the paper, like every inverted line. An indent that leaves no column for the text throws when the item is added.

## Tables

`columns` adds a table row with any number of cells. Give the narrow columns a width and leave the name without one; it takes the columns that are left.

```dart
const right = ReceiptAlign.right;

List<ReceiptColumn> line(String qty, String name, String each, String sum) => [
  ReceiptColumn(qty, width: 3, align: right),
  ReceiptColumn(name),
  ReceiptColumn(each, width: 6, align: right),
  ReceiptColumn(sum, width: 7, align: right),
];

final receipt = Receipt(width: 32)
  ..columns(line('Qty', 'Article', 'Each', 'EUR'), bold: true)
  ..rule()
  ..columns(line('2', 'Flat white', '3.50', '7.00'))
  ..columns(line('1', 'Cheese toastie with pickles', '6.50', '6.50'))
  ..rule()
  ..row('TOTAL EUR', '13.50', bold: true);
```

```
Qty Article         Each     EUR
--------------------------------
  2 Flat white      3.50    7.00
  1 Cheese          6.50    6.50
    toastie with
    pickles
--------------------------------
TOTAL EUR                  13.50
```

Every cell wraps inside its own column, and a row is as tall as its tallest cell. Columns are one space apart unless you pass `gap:`.

## Large text

`text`, `row` and `columns` take a `size`: `ReceiptSize.wide`, `tall` or `large` (both). Use it for the line people look for, the total or an order number.

```dart
final receipt = Receipt(width: 32)
  ..text('No 47', align: ReceiptAlign.center, size: ReceiptSize.large)
  ..rule()
  ..row('2 x Flat white', '7.00')
  ..rule()
  ..row('TOTAL', '7.00', bold: true, size: ReceiptSize.large);
```

```
           N o   4 7
--------------------------------
2 x Flat white              7.00
--------------------------------
T O T A L               7 . 0 0
```

A double-width character takes two columns, so a wide line is laid out on half the width: 16 characters on 32 columns. The text output puts a space after each of them, which keeps the preview in the columns of the paper. Double height has no text form; a tall line is one line in `toText()` and two line heights on paper.

`columns` takes a `size` as well. The widths and the gap then count characters of that size, so a column of width 6 takes twelve columns of the paper:

```dart
final receipt = Receipt(width: 32)
  ..columns([
    ReceiptColumn('TOTAL'),
    ReceiptColumn('13.50', width: 6, align: ReceiptAlign.right),
  ], bold: true, size: ReceiptSize.large);
```

```
T O T A L             1 3 . 5 0
```

A wide row has half as many characters as a normal one, so it does not line up with normal rows that use the same widths. Give it widths of its own, as above. Widths that fit at normal size can be too many for a wide row; that throws when the row is added.

## Underline and white on black

`text`, `row` and `columns` take `underline: true` and `inverted: true`, for the heading of a table and for the one line that has to be seen from across the counter.

```dart
final receipt = Receipt(width: 32)
  ..text('ORDER 47', align: ReceiptAlign.center, bold: true, inverted: true)
  ..feed()
  ..columns([
    ReceiptColumn('Qty', width: 3),
    ReceiptColumn('Article'),
    ReceiptColumn('EUR', width: 6, align: ReceiptAlign.right),
  ], underline: true)
  ..columns([
    ReceiptColumn('2', width: 3),
    ReceiptColumn('Flat white'),
    ReceiptColumn('7.00', width: 6, align: ReceiptAlign.right),
  ]);
```

The line is drawn under each line of the item from its first to its last character (`ESC - 1`, one dot thick). The spaces that centre a text or move it to the right are sent before the underline is switched on, so the line sits under the words and does not start at the left edge. In a `row` or a table row it runs through the gaps between the texts.

Inverted text is white on black (`GS B`). A printer blackens only the characters it prints, so every line of the item is filled with spaces up to the right edge and the black goes across the paper: `ORDER 47` above is a bar of 32 columns with the words in the middle. A wrapped row gives bars of the same width.

The two cannot be combined: a printer does not underline inverted text, so asking for both throws when the line is added. Plain text has no form for either, as for bold; `toText()` is the same with and without them.

## Code pages

A thermal printer prints bytes from a code page, not Unicode. `toEscPos` encodes Windows-1252 by default; pass `charset:` for a printer that has no such table, or for text Windows-1252 cannot hold. Many low-cost models have PC858 instead.

```dart
const charset = ReceiptCharset.pc858;
final bytes = receipt.toEscPos(
  charset: charset,
  codePage: charset.epsonTable, // 19, the PC858 table on Epson-compatible printers
);
```

| `ReceiptCharset` | Has | Table on Epson-compatible printers |
| --- | --- | --- |
| `windows1252` | Western European letters, `€`, typographic punctuation (`…`, `–`) | 16 |
| `pc858` | Western European letters, `€`, box-drawing characters (`─ │ ┌ ═ █`) | 19 |
| `pc852` | Central European Latin letters (`ą ć ę ł ń ś ź ż`, `č ď ě ň ř š ť ů ž`, `ő ű`, `đ`), `ä ö ü ß`, box-drawing characters; no `€` | 18 |
| `pc866` | Cyrillic for Russian and Bulgarian, `Ё Є Ї Ў`, `№`, box-drawing characters; no `€`, no accented Latin letters | 17 |
| `pc737` | Greek with the accented vowels (`ά έ ή ί ό ύ ώ`), `ϊ ϋ`, `ς`, box-drawing characters; no `€`, no accented Latin letters | 14 |
| `pc775` | Lithuanian, Latvian and Estonian letters (`ą č ę ė į š ų ū ž`, `ā ē ģ ī ķ ļ ņ`, `õ ä ö ü`), Polish letters, `ß`, box-drawing characters; no `€` | 33 (listed as WPC775) |
| `pc857` | Turkish letters (`ç ğ ı İ ö ş ü`), the Western European letters of PC850, `ß`, box-drawing characters; no `€`, no `₺` | 13 |

`charset` says how the text becomes bytes and `codePage` tells the printer which table to print them with. The two belong together: the bytes of one code page printed with the table of another give wrong letters, with every column still in place. `epsonTable` is the number in the last column, so that the two are written once and cannot drift apart. It is the number of Epson's command reference, which most ESC/POS printers follow; a printer of another family can have the code page under another number, so check its manual or its self-test page and pass that number as `codePage` instead.

With the PC code pages a rule can be a solid line: `receipt.rule('─')`.

```dart
final receipt = Receipt(width: 32)
  ..row('Pączek z różą', '4,50')
  ..row('Żurek', '18,00')
  ..rule('─')
  ..row('RAZEM PLN', '22,50', bold: true);

final bytes = receipt.toEscPos(charset: ReceiptCharset.pc852, codePage: 18);
```

What a code page does not have is printed as `?`, and that is worth a look before a shop goes live: only Windows-1252 and PC858 have the euro sign, so write `EUR` with the others. PC852 has the Romanian `ş` and `ţ` with a cedilla, not `ș` and `ț` with a comma below. PC866 has `є ї ў` but not the `і` of Ukrainian and Belarusian or the Ukrainian `ґ`. PC737 has `ϊ` and `ϋ` but not `ΐ` and `ΰ`, the two letters that carry an accent as well. PC857 has no `€` here although a later version of the code page puts one at 0xD5: printers differ on that byte, so it is not sent, and the lira sign `₺` is newer than the code page.

### A letter typed as a letter and an accent

Unicode lets a text write `é` as one character or as `e` followed by a combining accent (U+0301), and the two look the same on a screen. The second form reaches an app in file names from macOS, in text pasted from a PDF and from some keyboards. A printer prints one byte as one character, so the accent would be a character of its own: `Cafe?`, one column longer than it looks.

The package puts such a pair together before it counts columns or encodes, wherever the result is a letter of one of the seven code pages (157 letters: the accented Latin letters of Western, Central and Baltic Europe and of Turkish, the Greek vowels with a tonos or dialytika, and `Й Ё Ї Ў`):

```dart
final receipt = Receipt(width: 16)..row('Cafe\u0301', '2,50');

receipt.toText();                             // Café        2,50
receipt.missing(ReceiptCharset.windows1252);  // {}
ReceiptCharset.windows1252.encode('e\u0301'); // [0xE9]
```

`toText()` shows the whole letter, and `missing` names the whole letter where the chosen code page lacks it (`Z` and U+0307 are `Ż`, missing in Windows-1252). Only a mark that directly follows its letter is taken, and one per letter. A pair that is no letter of a code page stays two characters and the mark prints as `?`, as before: `q` with an accent, the Romanian `s` with a comma below, a Greek vowel with two marks. The character of a `fill:` or a `rule` is taken the same way: `rule('e\u0301')` is a line of `é`, one per column; a pair that is no letter is two characters and throws, as any two do. A mark without its letter throws as well, and so does a character without a width, such as a zero-width space: a line of it would be empty on a screen and a line of `?` on paper. The content of a QR code, PDF417 symbol or barcode is sent as it is given.

The example has a receipt with such a name: the `ş` of `Kaşarlı tost` is typed there as `s` and the combining cedilla (U+0327), and `dart run example/receipt_builder_example.dart` prints the whole letter and the byte count of the name written with whole letters.

### Finding what will print as `?`

`missing` says which characters a code page does not have, so a missing letter is found on a screen and not on paper:

```dart
final receipt = Receipt(width: 32)
  ..row('Żurek', '18,00')
  ..row('RAZEM', '18,00 €', bold: true);

receipt.missing(ReceiptCharset.pc852);       // {€}
receipt.missing(ReceiptCharset.windows1252); // {Ż}

// The same for one piece of text, for example a product name as it is typed in.
ReceiptCharset.pc852.missing('Pączek z różą'); // {}
```

Each character is listed once, in the order it appears. `Receipt.missing` covers everything that is printed as text, the character of a rule included; the content of a QR code, PDF417 symbol or barcode does not go through the code page and is left out. To choose between the tables a printer has, take the first one with nothing missing:

```dart
final charset = [ReceiptCharset.pc858, ReceiptCharset.pc852]
    .firstWhere((charset) => receipt.missing(charset).isEmpty,
        orElse: () => ReceiptCharset.pc858);
```

A check like this belongs in a test over the texts a shop prints (its header, its footer, the names in its catalogue) as much as in the app.

## QR codes and barcodes

The printer draws these itself, so the package sends the content and a few settings, not a picture of the code.

```dart
final receipt = Receipt(width: 32)
  ..row('TOTAL EUR', '13.50', bold: true)
  ..feed()
  ..text('Your receipt online', align: ReceiptAlign.center)
  ..qrCode('https://example.com/r/4711')
  ..feed()
  ..barcode('ORDER-4711')
  ..feed(3)
  ..cut();
```

```
TOTAL EUR                  13.50

      Your receipt online
[QR: https://example.com/r/4711]

     [CODE128: ORDER-4711]
```

Text output has a line with the kind and the content in brackets where the paper has the symbol, so a preview or a test still shows what was encoded.

| Call | Settings |
| --- | --- |
| `qrCode(data)` | `moduleSize:` dots per square, 1 to 16 (default 6); `correction:` `low`, `medium` (default), `quartile` or `high`; `align:` |
| `pdf417(data)` | `columns:` codewords per row, 1 to 30, and `rows:` 3 to 90 (default 0 for both: the printer chooses); `moduleWidth:` 2 to 8 dots (default 3); `rowHeight:` 2 to 8 modules (default 3); `correction:` level 0 to 8 (default: by the size of the content); `truncated:`; `align:` |
| `barcode(data)` | `type:` one of the kinds below (default `code128`); `height:` in dots (default 80); `moduleWidth:` 2 to 6 dots (default 2); `text:` readable digits `below` (default), `above` or `none`; `align:` |

| `ReceiptBarcode` | Content | `GS k` type |
| --- | --- | --- |
| `code128` | Code 128, code set B: the ASCII characters from space to `~` | 73 |
| `code128C` | Code 128, code set C: an even number of digits | 73 |
| `ean13` | 12 digits, or 13 with the check digit | 67 |
| `ean8` | 7 digits, or 8 with the check digit | 68 |
| `upcA` | 11 digits, or 12 with the check digit | 65 |
| `upcE` | 6 digits, 7 with the number system `0` in front or 8 with the check digit; or a UPC-A number that has a short form | 66 |
| `code39` | Digits, capital letters, space and `- . $ / + %` | 69 |
| `itf` | An even number of digits | 70 |
| `codabar` | Digits and `- $ : / . +`, alone or between a start and a stop character, each one of `A` to `D` | 71 |
| `code93` | The ASCII characters from space to `~` | 72 |

```dart
final labels = Receipt(width: 32)
  ..barcode('03600029145', type: ReceiptBarcode.upcA)
  ..barcode('042100005264', type: ReceiptBarcode.upcE)
  ..barcode('PART-4711', type: ReceiptBarcode.code39)
  ..barcode('00012345678905', type: ReceiptBarcode.itf)
  ..barcode('A40156B', type: ReceiptBarcode.codabar)
  ..barcode('Lot 7/b', type: ReceiptBarcode.code93)
  ..barcode('2026122100004711', type: ReceiptBarcode.code128C);
```

```
     [UPC-A: 036000291452]
       [UPC-E: 04252614]
      [CODE39: PART-4711]
     [ITF: 00012345678905]
       [CODABAR: A40156B]
       [CODE93: Lot 7/b]
  [CODE128: 2026122100004711]
```

- QR content is sent as UTF-8. The printer picks the smallest symbol that holds it.
- PDF417 is the stacked code on boarding passes and parcel labels. Laser scanners that cannot read a QR code read it, which is a reason to print one on a receipt: a return label or a voucher for a till with such a scanner.

  ```dart
  final label = Receipt(width: 32)
    ..text('Return label', align: ReceiptAlign.center)
    ..pdf417('RMA-2026-004711', columns: 3);
  ```

  ```
            Return label
     [PDF417: RMA-2026-004711]
  ```

  Left alone, the printer chooses columns and rows so that the symbol fits the paper; `columns:` or `rows:` fixes one of them, for a label that has to look the same every time. Every setting is sent with every symbol, because the printer keeps them from one symbol to the next. Like the other kinds it has not been run on hardware yet.
- The correction level of a PDF417 symbol says how many codewords are kept for repair: 2 at level 0, twice as many with each step, 512 at level 8. Without `correction:` the level follows the size of the content the way the standard recommends, level 2 for a short number and up to level 5 for a long text. Content is sent as UTF-8 and is limited to what a symbol holds when every byte is stored as a byte: 1108 bytes at level 0, 1034 at level 5, 496 at level 8. A printer packs digits and plain text tighter, so the limit is on the safe side; it turns away a very long number that a symbol could still hold. Beyond ASCII, what a scanner makes of the bytes is up to the scanner.
- An EAN or UPC-A number may come with or without its check digit. A missing one is added, a wrong one throws, and both outputs carry the full number.
- UPC-E is the short form of a UPC-A number with zeros in the middle, for packages too small for twelve digits. Give the six digits between the guard bars (`425261`), with the number system `0` in front, with the check digit as well (`04252614`), or the UPC-A number itself, which is shortened and throws if it has no short form. Text output shows the eight digits. The printer gets the twelve digits of the UPC-A number and shortens them itself: the `GS k` command for UPC-E takes that form, and the shorter ones are not in every printer's manual. Like the other kinds it has not been run on hardware yet. Six digits that are not the short form of their number throw, and the message has the right ones: `120003` is written `120000`.
- Code 128 set C packs two digits into each bar pattern, so a long number is about half as wide as in set B. Both print as `CODE128` in text output, because a scanner reads the same content from either.
- Code 39 and ITF are sent as given. The package adds no check digit to them; if your scanner expects one, put it in the content. The printer adds the start and stop character of Code 39, so `*` is not accepted in the content, and lower-case letters are not part of Code 39.
- ITF needs an even number of digits. Put a `0` in front of an odd one.
- A Codabar number is printed between a start and a stop character, each one of `A`, `B`, `C` or `D`, and the printer does not add them. Content that has both is sent as given (`A40156B`); content without them gets `A` at both ends, and text output shows what is sent. Which letters a system expects is its own convention, so pass them when yours has one. Small letters throw: some printers take `a` to `d` as well, others take capitals only. One letter without the other throws too, and so does a pair with nothing between them. The package adds no check digit.
- Code 93 is sent as given. The printer adds the start and stop character and the two check characters. It holds the same content as Code 128 set B in a different symbol, for scanners and systems that ask for Code 93.
- Printers differ in the kinds of barcode they have. The numbers in the table are the ones in the ESC/POS command reference; a printer that does not know a kind prints nothing or prints the content as text. Check the manual or the self-test page.
- Codes are centred unless you pass `align:`.
- A symbol wider than the paper is not printed by the printer. On 58 mm paper keep QR and PDF417 content short or lower `moduleSize` / `moduleWidth`; a long Code 128 needs 80 mm paper.

## Images

A logo or a small mark is a `ReceiptImage`: a grid of dots that are black or white, because a thermal printer has no grey. `image` adds it to the receipt.

```dart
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

final receipt = Receipt(width: 32)
  ..image(cup, align: ReceiptAlign.center, size: ReceiptSize.large, paperDots: 384)
  ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true);
```

```
     [Image: 32 x 24 dots]
          CORNER CAFE
```

Text output has a line with the size on paper where the paper has the picture.

| Constructor | Takes |
| --- | --- |
| `ReceiptImage.fromRows(rows)` | One string per row of dots: a space or `.` is white, any other character black. For a mark kept in the source code, and for tests. |
| `ReceiptImage.fromLuminance(pixels, width:, threshold:, dither:, scaleTo:, invert:)` | Grey values from 0 (black) to 255 (white), row by row. A dot is black below `threshold` (default 128), or grey becomes a mix of dots with a `dither`. `scaleTo:` is the width the image gets, in dots. `invert:` takes the picture as its negative. |
| `ReceiptImage.fromRgba(bytes, width:, threshold:, dither:, scaleTo:, invert:)` | Red, green, blue and alpha for every dot, as a picture library hands out a decoded PNG. Colours become grey by the usual weights, and a transparent dot counts as paper. `invert:` turns the colours around and keeps the alpha. |

`toRows()` gives the dots back as rows of `#` and `.`, to look at what a threshold made of a picture, and `isBlack(x, y)` reads one dot. `rotated()` gives the image turned by a quarter turn and `trimmed()` the image without its white edges, see below; `isBlank` says whether there is no black dot at all.

- One dot of the image is one dot of the printer, about an eighth of a millimetre at the common 203 dpi. A picture of another size is brought to its dots with `scaleTo:`, see below.
- `size:` lets the printer double the dots: `wide`, `tall` or `large`, as for text. A logo of 96 dots printed `large` is 192 dots wide for a quarter of the bytes, with visible steps on its edges.
- An image is printed at the left edge. To centre it or move it to the right, pass `paperDots:`, the dots the printer has across the paper: usually 384 on 58 mm paper and 576, on some models 512, on 80 mm paper. The manual or the self-test page has the number. The image is then moved with white dots in front of every row, and an image wider than the paper throws when it is added.
- The bytes are the raster command `GS v 0`, eight dots to a byte. An image of more than 2303 rows, the limit Epson's reference gives for most models, is sent as several commands one after the other.

### A picture of another size

A logo comes as a file of some size, and the paper has 384 or 576 dots. `scaleTo:` is the number of dots the image gets across; the rows follow in proportion, to the nearest whole row.

```dart
// A decoded PNG, 600 x 200. On paper: 384 x 128 dots.
final logo = ReceiptImage.fromRgba(bytes, width: 600, scaleTo: 384);
```

A black disc drawn 48 dots across, with `scaleTo: 16`:

```
......####......
....########....
..############..
..############..
.##############.
.##############.
################
################
################
################
.##############.
.##############.
..############..
..############..
....########....
......####......
```

- Every dot is the average of the part of the picture it covers, each value counted by the share of it that lies inside the dot. So 600 dots on 384 work like 3 on 1, and no row or column of the picture is skipped.
- The grey values are scaled, not the dots: the threshold or the dither comes after. A black line one dot thin in a picture scaled to a third is a line of light grey, 170 of 255. A threshold of 128 leaves it out, one of 171 or more prints it, and a dither prints some of its dots. Scaling dots that are already black and white could only keep the line or lose it, by where it happens to lie.
- `width:` stays the width of the picture you pass. `scaleTo:` with that same number changes nothing.
- A larger number makes the picture larger: its dots are repeated, and mixed where an edge falls inside a dot. For twice the size the printer's own doubling (`size:`) gives the same dots for a quarter of the bytes.
- The work is in whole numbers, so the dots are the same on every platform: on the Dart VM, compiled to JavaScript and compiled to WebAssembly. A test pins the dots of a set of pictures as numbers, and CI runs it on all three. One limit comes from JavaScript, where a whole number is exact up to 2^53: a picture given to `fromRgba` together with `scaleTo:` stays exact there up to about 138 million dots (width times height). Above that a dot whose grey lies right at the threshold could come out the other way; on the VM and in WebAssembly there is no such limit in sight. Bilinear and sharper filters are not there; for a photo that needs them, scale with the picture library and leave `scaleTo:` out.

### A picture on its side

A wordmark or a banner can be longer than the paper is wide. The paper has no end in the other direction, so the picture is turned: `rotated()` gives the image a quarter turn clockwise, and its left edge becomes the top edge.

```dart
final arrow = ReceiptImage.fromRows([
  '....#...',
  '.....#..',
  '########',
  '.....#..',
  '....#...',
]);

arrow.rotated().toRows();
```

```
..#..
..#..
..#..
..#..
#.#.#
.###.
..#..
..#..
```

- `rotated(2)` stands the image on its head and `rotated(3)`, or `rotated(-1)`, turns it the other way. Any whole number is taken, and four turns are none.
- The image that is turned stays as it is: `rotated` gives a new one, `height` dots wide and `width` rows tall.
- A quarter turn moves every dot and changes none, so it is done to the finished dots and can be undone by turning back. That is the difference to a new size, which has to work on the grey. With a dither the pattern turns with the picture; dither first and turn after, or turn the grey values yourself, as you like.
- Other angles are not there: a dot that lands between four dots would have to be guessed.

### A picture with a white edge

A logo is often saved with white around it. On a receipt the rows above and below it are paper fed for nothing, and an edge that is wider on one side moves a centred logo off the middle. `trimmed()` gives the image without the white rows and columns at its edges.

```dart
final logo = ReceiptImage.fromRows([
  '............',
  '............',
  '....###.....',
  '...#...#....',
  '...#...#....',
  '....###.....',
  '............',
]);

logo.trimmed().toRows();
logo.trimmed(margin: 1).toRows();
```

```
.###.    .......
#...#    ..###..
#...#    .#...#.
.###.    .#...#.
         ..###..
         .......
```

- Only whole white rows and columns at the four edges go. White inside the picture stays, and no dot changes.
- `margin:` is the white edge the result has on every side, whatever edge the picture had: `trimmed(margin: 8)` leaves a millimetre around the logo at 203 dpi, and gives one to a logo that had none.
- "White" means the dots, after the threshold or the dither. A scan with a grey shade at its edge may keep a few stray dots there, and they count; a higher contrast before, or a lower `threshold:`, takes them away.
- An image without a black dot has no edge to measure from and comes back as it is. `isBlank` tells: it is `true` for a logo that is lighter than the threshold, and for white on a transparent ground that was not inverted.
- The image that is trimmed stays as it is, and one that already has exactly the edge asked for is given back.

### A light logo on a dark ground

Many logos exist only in the version made for a dark page: white on a transparent ground, or white on black. On paper the first prints as nothing, because white is white and a transparent dot counts as paper, and the second as a black block with the logo cut out of it. `invert:` takes the picture as its negative:

```dart
// A decoded PNG, white on transparent, 5 dots across.
ReceiptImage.fromRgba(bytes, width: 5).toRows();
ReceiptImage.fromRgba(bytes, width: 5, invert: true).toRows();
```

```
.....    ..#..
.....    .###.
.....    #####
.....    .###.
.....    ..#..
```

- With `fromRgba` the colours are turned around and the alpha is kept, so the ground stays paper. That is not the same as changing every finished dot over, which would print the mark white inside a black square.
- With `fromLuminance` every value `v` counts as `255 - v`. There is no alpha there, so a dark ground becomes paper and the light mark black.
- The negative is taken first: `threshold:`, a `dither` and `scaleTo:` work on the turned values, and the image is the one the negative of the picture would give without `invert:`.
- It is for marks and line art. The negative of a photo is a negative.

### Photos and grey

A threshold turns a grey area all black or all white. That is right for a logo and wrong for a photo or a shaded drawing, where the grey is the picture. A `dither` mixes black and white dots so that an area is as dark as its grey:

```dart
// Grey values of a decoded picture, 1200 dots across, for 58 mm paper.
final photo = ReceiptImage.fromLuminance(
  greys,
  width: 1200,
  scaleTo: 384,
  dither: ReceiptDither.floydSteinberg,
);
```

A ramp from black to white, 32 dots wide, both ways:

```
ReceiptDither.floydSteinberg        ReceiptDither.ordered
##########.##.#.#.#..#..........    ####.#.#.#.#.#.#...#............
######.#.##.##.#.#.#...#.#......    #########.###.#.#.#.#.#.#.#.....
#########.##.#.#.#..#.#.........    ######.#.#.#.#.#.#...#..........
####.##.##.##.#.#.#..#...#..#...    ###########.###.#.#.#.#.#.#.#...
```

| Dither | What it does |
| --- | --- |
| `ReceiptDither.none` | The default: every dot on its own, black below the threshold. For logos, signatures and line art. |
| `ReceiptDither.floydSteinberg` | What a dot is darker or lighter than the picture goes to its neighbours to the right and below (7, 3, 5 and 1 parts of 16). Scattered dots without a visible pattern; the usual choice for a photo. |
| `ReceiptDither.ordered` | Every dot is compared with a threshold that depends on its place in a 4 x 4 Bayer matrix. A grey becomes one of 17 regular patterns, and a dot does not depend on its neighbours. |

- Both keep black black and white white, so a logo in pure black on white comes out the same with or without a dither. A logo with soft edges is the case for `none`: a dither would print the edge as loose dots.
- Floyd–Steinberg works from left to right in every row, and what would leave the picture at an edge is dropped. The result is the same on every run and on every platform; it uses whole numbers only.
- Which one prints better depends on the printer. Single scattered dots are the hardest thing for a thermal head, so on a worn or fast printer the patterns of `ordered` can come out more evenly; try both on the paper you use.
- `threshold:` has no part in a dither, so passing one other than 128 together with a dither throws. To make a dithered picture lighter or darker, change its grey values before they come here.
- With `size:` the printer doubles every dot of the dithered image, which makes the pattern coarse. Dither at the size on paper when the bytes allow it.

## Cash drawer

A cash drawer has no connection of its own: it is plugged into the printer and opens when the printer sends a pulse down the cable. `openDrawer` adds that pulse to the job.

```dart
final receipt = Receipt(width: 32)
  ..openDrawer()
  ..row('TOTAL EUR', '13.50', bold: true)
  ..row('Cash', '20.00')
  ..row('Change', '6.50')
  ..feed(3)
  ..cut();
```

The pulse is sent where it was added. Called first, the drawer opens while the receipt prints and the change can be counted in the meantime; called last, it opens when the paper is out. To open the drawer without printing, send a receipt that contains nothing else.

| Setting | Meaning |
| --- | --- |
| `pin:` | `ReceiptDrawerPin.pin2` (default) or `pin5`. Most drawers are wired to pin 2; a second drawer on the same printer uses pin 5. |
| `on:` | How long the pulse lasts, 2 to 510 ms (default 50 ms). A drawer that stays shut usually needs a longer pulse. |
| `off:` | The pause before the printer sends another pulse, 2 to 510 ms (default 500 ms). |

Times are sent in steps of 2 ms. `toText()` has no line for the drawer, so a preview shows the paper and nothing else. The package cannot tell whether the drawer opened or is open: that is a status the printer reports over the connection, which belongs to the app.

## A header written once

The name of the shop, its address and the line at the bottom are the same on every receipt. Build them once as receipts of their own and `add` them:

```dart
final header = Receipt(width: 32)
  ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
  ..text('Open daily 8-18', align: ReceiptAlign.center)
  ..rule();
final footer = Receipt(width: 32)
  ..feed()
  ..text('Thank you!', align: ReceiptAlign.center)
  ..feed(3)
  ..cut();

final receipt = Receipt(width: 32)
  ..add(header)
  ..row('2 x Flat white', '7.00')
  ..rule()
  ..row('TOTAL EUR', '7.00', bold: true)
  ..add(footer);
```

```
          CORNER CAFE
        Open daily 8-18
--------------------------------
2 x Flat white              7.00
--------------------------------
TOTAL EUR                   7.00

           Thank you!
```

Text and bytes are the same as if every call had been made on the one receipt: the added part brings no reset of its own, and a logo, a cut or the pulse for the drawer come along with the text. The content is taken as it is when `add` is called, so a header that gets another line afterwards does not change the receipts it is already in. The widths have to be equal, because every line was laid out when it was added; a header for 32 columns added to a receipt of 48 throws.

## Install

```sh
dart pub add receipt_builder
```

## What a receipt can contain

| Call | Result |
| --- | --- |
| `text(text, align:, fill:, indent:, bold:, size:, underline:, inverted:)` | Text, wrapped between words. A line break in the text starts a new line. `fill:` is a character for the columns beside the text, `indent:` moves every line in from the left edge. |
| `row(left, right, fill:, indent:, bold:, size:, underline:, inverted:)` | Two columns, for an article and its price. The right text stays in one piece on the first line; the left text wraps beside and below it. `fill:` is a character for the gap between them, `indent:` moves the left text in. |
| `columns(columns, gap:, bold:, size:, underline:, inverted:)` | A table row. Each `ReceiptColumn` has its text, an optional width and its own alignment. |
| `rule([character])` | A line across the paper. |
| `qrCode(data, moduleSize:, correction:, align:)` | A QR code drawn by the printer. A bracketed line in text output. |
| `pdf417(data, columns:, rows:, moduleWidth:, rowHeight:, correction:, truncated:, align:)` | A PDF417 symbol drawn by the printer. A bracketed line in text output. |
| `barcode(data, type:, height:, moduleWidth:, text:, align:)` | A Code 128, EAN, UPC-A, UPC-E, Code 39, ITF, Codabar or Code 93 barcode drawn by the printer. A bracketed line in text output. |
| `image(image, align:, size:, paperDots:)` | A `ReceiptImage`, dot for dot. A bracketed line with its size in text output. |
| `add(other)` | Everything another receipt of the same width contains, for a header or footer built once. |
| `feed([lines])` | Empty lines. |
| `cut(partial:)` | Cuts the paper. Ignored in text output. |
| `openDrawer(pin:, on:, off:)` | Opens the cash drawer plugged into the printer. Ignored in text output. |

`Receipt(width:)` is the number of characters per line. In the standard font that is usually 32 on 58 mm paper and 42 or 48 on 80 mm paper; the printer's manual has the number.

## Decisions

- **One layout, two outputs.** Alignment is done with spaces, not with the printer's alignment command. So `toText()` shows exactly the columns the printer prints, and a receipt can be checked in a unit test or shown as a preview without a printer.
- **Laid out when added.** The width is fixed in the constructor, and each call lays out its lines at once. A row whose right text cannot fit throws at the call that added it, where the stack trace is useful, and not later at the printer.
- **A table is rows that use the same widths.** There is no table object that has to see all rows before it can print the first: `columns` lays out one row, and rows line up because the caller passes the same widths each time. A fixed width is kept as given; a text that is longer wraps, it is never cut. That costs a line of paper but never a digit of a price.
- **Wide text is laid out, not just switched on.** Sending the double-width command alone would let the printer wrap a line wherever it runs out of paper. The package halves the column count first, so a wide line wraps between words and a wide row still ends at the right edge. A value that no longer fits throws when it is added. The size is set per item and reset after it (`GS ! 0`), like bold.
- **A heading is filled, a rule is not given a label.** `------ ITEMS ------` could have been a rule with a text in it. It is a text with a fill, because then it wraps, takes an indent, a size and an alignment like every other text, and nothing new has to be learned for it; `rule` stays one line of one character.
- **A style covers the text or the paper, never half of each.** Alignment is done with spaces, and a printer underlines and blackens spaces like letters. So the underline is switched on after the spaces in front of a line, and an inverted line is filled to the right edge: the first follows the words, the second is a bar across the paper, and neither stops where the padding happens to end.
- **Text cannot carry printer commands.** Article names and notes are typed by people. Control characters are replaced with spaces during layout and again with `?` when encoding, so a name containing an escape character cannot reset the printer or cut the paper. There is a test for it.
- **One byte per character, and `?` for the rest.** Thermal printers print bytes from a code page, not Unicode. The package encodes the code page you choose and prints `?` for a character the chosen code page does not have, so a missing character is visible on paper and never shifts the columns. `missing` names those characters beforehand; it reports and never swaps a letter for a similar one, because whether `Ż` may print as `Z` is the shop's call.
- **A letter and its accent are put together, and nothing else is normalized.** Text that looks right on a screen should print right, and `e` with a combining accent looks like `é`. So the pairs that are a letter of a code page become that letter during layout, where the columns are counted, and again in `encode` and `missing` for text that comes without a receipt. The table holds those 157 pairs and no more: full Unicode normalization needs data many times the size of this package, and a letter no code page has would print as `?` in either form.
- **The code page is chosen at the output, not in the receipt.** Layout counts characters and every code page here is one byte per character, so the same `Receipt` can go to two printers with different tables. Only `toEscPos` knows about bytes.
- **The printer's table is selected only when asked.** The number of a table differs between printer families, so `toEscPos(codePage:)` sends `ESC t n` only when you pass it, and `charset:` never sends it for you. `ReceiptCharset.epsonTable` knows Epson's number for each code page and is sent only when you pass it, too. Without a `codePage`, only ASCII is certain to print as written.
- **Codes are the one place where the printer aligns.** Text is placed with spaces, but a QR code or barcode is drawn by the printer and its width in dots is not known here. So a code is wrapped in the printer's alignment command (`ESC a`), which is set back to the left right after it; text never depends on it.
- **Code content is counted, not escaped.** The commands for QR codes and barcodes carry the length of the content in front of it, so the printer reads exactly that many bytes as content. Barcode content is also checked when it is added: Code 128 takes printable ASCII only, EAN, UPC-A and UPC-E take digits and a correct check digit, Code 39 its own 43 characters, ITF an even number of digits.
- **An image is moved with white dots, not with the printer's alignment.** Epson's reference for the raster command does not mention the alignment command, and printers that copy the command set differ in such corners. White dots in front of every row are certain to work, and they are the same idea as the spaces in front of a centred line. The price is the width of the paper in dots, which the caller has to know, and a few more bytes per row; in return an image that is too wide is found when it is added.
- **A picture is scaled as grey, before its dots are chosen.** Dots that are black or white cannot be made smaller without guessing: three columns on one keep a thin line or drop it. Grey values can be averaged, and the threshold or the dither then works on the size that is printed, which is also the only size at which a dither is right. That is why `scaleTo:` sits on the two constructors that take grey or colour and there is no `resize` on a finished `ReceiptImage`.
- **A negative is taken from the picture, not from the dots.** The logo that needs it is usually white on a transparent ground. Changing the finished dots over would turn that ground black; turning the colours and keeping the alpha leaves it paper. So `invert:` sits on the two constructors that see the picture, next to `scaleTo:`, and a finished `ReceiptImage` has no such method.
- **A dither and a threshold do not mix.** With error diffusion a threshold moves single dots but not how dark an area is, and with an ordered dither the matrix is the threshold. An argument that looks like a brightness control and is none would be a trap, so the combination throws, and brightness stays with whoever decoded the picture.
- **The drawer is part of the job, not a second call.** A sale in cash is one thing for the app: print and open. With the pulse inside the receipt, both travel in one write, in the order they were added, and a job that fails on the way opens no drawer without a receipt. The times are `Duration`s and are checked when the call is made; the printer would silently take a byte that means something else.
- **The same dots on every platform are tested, not assumed.** The image code uses whole numbers only, but a whole number is not the same thing everywhere: compiled to JavaScript it is a floating-point number, exact up to 2^53, and shifts work on 32 bits. So the tests run three times in CI (Dart VM, JavaScript, WebAssembly), and `test/platform_test.dart` holds the dots of a set of pictures as numbers written down once on the VM, because a test that works its expectation out on the platform it runs on would be wrong together with the code.
- **Every job starts with a reset** (`ESC @`), so bold or a code page left behind by an earlier job does not leak into this one.

## Limits

- A style is for a whole item: one word inside a line cannot be bold, underlined or inverted on its own. The underline is one dot thick.
- Sizes are normal and double. Larger multipliers, a size per cell of a table row and scripts with wide characters are not supported yet.
- Images are black and white, by a threshold or by one of two dithers (Floyd–Steinberg, ordered 4 x 4). There is no gamma or contrast correction before a dither, scaling by averaging only (no bilinear or sharper filter), no cropping except the white edges `trimmed()` takes off, turned by quarter turns only, no reading of PNG or JPEG files (a picture library decodes them; this package has no dependencies). The newer image commands (`GS ( L`, `GS 8 L`) and logos stored in the printer's memory are not used. The drawer can be opened, but its state (open or closed) is not read. Barcodes are Code 128 (set B or set C, not mixed in one symbol), EAN-13, EAN-8, UPC-A, UPC-E (number system 0), Code 39, ITF, Codabar and Code 93; the GS1 DataBar kinds are not there. QR codes are model 2. PDF417 content is checked against byte mode only, and whether it fits into a fixed number of columns and rows is not checked. The package cannot tell whether a code fits on the paper, because the printer decides its size.
- Code pages are Windows-1252, PC858, PC852, PC866, PC737, PC775 and PC857. Hebrew, Arabic and other tables are not there yet, and one receipt uses one code page, so Greek or Cyrillic and accented Latin letters cannot share a receipt.
- Sending the bytes is up to the app: the package has no Bluetooth, USB or network code, on purpose.

## Roadmap

- More code pages (Hebrew, Arabic) if someone needs them
- A test run on real hardware, with the models listed here

## Develop

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
dart test -p node                # the same tests compiled to JavaScript
dart test -p node -c dart2wasm   # and to WebAssembly (Node.js 22 or newer)
dart run example/receipt_builder_example.dart
```

## Licence

[MIT](LICENSE)
