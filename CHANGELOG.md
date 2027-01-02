## 0.15.0

- `ReceiptCharset.epsonTable`: the number of a code page's table on Epson-compatible printers (13 for PC857, 14 for PC737, 16 for Windows-1252, 17 for PC866, 18 for PC852, 19 for PC858, 33 for PC775), to pass as `codePage`: `receipt.toEscPos(charset: charset, codePage: charset.epsonTable)`. The code page and its table number are then written once, where they were two arguments that had to agree. The numbers were in the doc comments and the README before; a test now holds those to the getter.
- Unchanged: `toEscPos` selects a table only when `codePage` is passed, and any number from 0 to 255 is still taken, for a printer that has the code page under another number. No receipt has other bytes than before.

## 0.14.1

- A combining mark without its letter is no longer taken as the character of `fill:` on `text` and `row` or of `rule`, and neither is a character without a width (a zero-width space, a joiner, a direction mark, a variation selector). `rule('\u0301')` gave a line that looked empty on a screen and printed as a line of `?`; it throws now, when it is added, like a space or two characters do. A letter typed as a letter and its mark is still the one letter.
- Unchanged: in the text of `text`, `row` and `columns` such a character is still a character of its own that takes a column and prints as `?`, and `missing` still names it.

## 0.14.0

- A letter typed as a base letter and a combining mark is printed as the letter: `e` followed by U+0301 is `é`, one column and one byte, where it took two columns and printed as `e?`. Text arrives in that form in file names from macOS, pasted from a PDF and from some keyboards. The pair is put together during layout, so `text`, `row` and `columns` count the columns that print and `toText()` shows the whole letter. This covers the 157 letters of the seven code pages that Unicode writes as a letter and one mark: accented Latin letters, the Greek vowels with a tonos or dialytika, and `Й Ё Ї Ў`.
- `ReceiptCharset.encode` and `ReceiptCharset.missing` take such a pair as one character too. `missing` no longer lists the accent of a letter the code page has, and lists the whole letter where the code page lacks it. Code that relied on `missing('e\u0301')` naming the accent gets an empty set now.
- The character of `fill:` on `text` and `row` and of `rule` is taken the same way: a letter typed as a letter and its mark is the one letter, repeated once per column. Before, such a character threw as not one visible character. A pair that makes no letter of a code page still throws.
- Unchanged: a mark that makes no letter of a code page with the letter in front of it is still a character of its own and prints as `?`; a receipt whose text has no combining marks has the lines and bytes it had; the content of QR codes, PDF417 symbols and barcodes is not touched.

## 0.13.0

- `invert:` on `ReceiptImage.fromLuminance` and `ReceiptImage.fromRgba`: the picture is taken as its negative, for a logo made for a dark ground. With `fromRgba` the colours are turned around and the alpha is kept, so white on transparent prints as a black mark on paper, where it printed as nothing, and white on black no longer prints as a black block. With `fromLuminance` every value `v` counts as `255 - v`. The negative is taken before `threshold:`, a `dither` and `scaleTo:` see the picture. Images made without `invert:` have the dots they had.
- `ReceiptImage.trimmed({margin})`: the image without the white rows and columns at its edges, for a logo that was saved with white around it: less paper is fed, and a centred logo is centred by what is black. White inside the picture stays and no dot changes. `margin:` is the white edge the result has on every side, whatever edge the picture had. An image without a black dot comes back as it is, and so does one that already has the edge asked for. A negative `margin:` throws.
- `ReceiptImage.isBlank`: whether no dot is black, as for a logo that is lighter than the threshold.
- The tests now also run compiled to JavaScript and to WebAssembly, and the dots of a set of pictures are pinned as numbers that have to be the same on all three platforms. No dot differed, and no code of the package changed for it. The README names the one limit: in JavaScript a picture given to `fromRgba` with `scaleTo:` is exact up to about 138 million dots.

## 0.12.0

- `dither:` on `ReceiptImage.fromLuminance` and `ReceiptImage.fromRgba`, with the new `ReceiptDither`: grey becomes a mix of black and white dots, so a photo or a shaded drawing can be printed. `floydSteinberg` passes what a dot is off to its neighbours and gives scattered dots; `ordered` compares every dot with a 4 x 4 Bayer matrix and gives one of 17 regular patterns. Black stays black and white stays white with both. `none` is the default, and images made without `dither:` have the dots they had.
- A dither together with a `threshold:` other than 128 throws, because the threshold would have no effect.
- `scaleTo:` on `ReceiptImage.fromLuminance` and `ReceiptImage.fromRgba`: the width the image gets in dots, with rows in proportion, for a picture that is not the size it should have on paper. Every dot is the average of the part of the picture it covers, taken from the grey values before the threshold or the dither, in whole numbers. A picture can be made smaller or larger; a `scaleTo:` below 1 throws. Images made without `scaleTo:` have the dots they had.
- `ReceiptImage.rotated([quarterTurns])`: the image turned by quarter turns, clockwise by default, for a wordmark or a banner that is longer than the paper is wide and is printed along it. Every dot moves and none changes; the image it is called on stays as it is.

## 0.11.0

- `fill:` on `Receipt.row`: a character that fills the gap between the left and the right text on the first line, for example `Flat white ........ 7.00`. A space stays on each side of the leader, so a gap of one or two columns stays empty, and a row with an empty left or right text gets none. Anything but one visible character throws when the row is added. Rows without `fill:` are laid out as before.
- `fill:` on `Receipt.text`: a character that fills the columns beside the text, one space away from it, for a heading inside a line across the paper: `------ ITEMS ------` when centred. Text at the left edge is filled to the right edge, text at the right edge from the left one. A side needs two columns, so a side of one column stays empty; every line of a wrapped text is filled and an empty line stays empty. Anything but one visible character throws when the text is added. Text without `fill:` is laid out as before.
- `indent:` on `Receipt.text` and `Receipt.row`: every line starts that many characters in from the left edge and the text wraps in the columns that remain, for a note or an extra under an article. The right text of a row still ends at the right edge. The indent counts characters of the item's size. A negative indent and one that leaves no column throw when the item is added. Items without `indent:` are laid out as before.
- `Receipt.add(other)`: adds everything another receipt contains, in its order, for a header or footer that is built once and used on every receipt. The content is taken as it is at the call, so later additions to the other receipt do not follow. A receipt of another width throws, because its lines are already laid out.

## 0.10.0

- `ReceiptBarcode.codabar`: Codabar (NW-7), digits and `- $ : / . +` between a start and a stop character, each one of `A` to `D`. The printer does not add the two, so they are sent with the content; content without them gets `A` at both ends. Small letters, one letter without the other and a pair with nothing between them throw.
- `ReceiptBarcode.code93`: Code 93 with the ASCII characters from space to `~`. The printer adds the start and stop character and the two check characters.
- Code that switches over every `ReceiptBarcode` value needs a case for the new ones.
- `Receipt.pdf417`: a PDF417 symbol drawn by the printer (`GS ( k`), with `columns`, `rows`, `moduleWidth`, `rowHeight`, `truncated` and a `correction` level from 0 to 8. Without a level it follows the size of the content, 2 to 5, as the standard recommends. Content is sent as UTF-8 and limited to what a symbol holds in byte mode, 1108 bytes at level 0. Text output shows `[PDF417: ...]`.
- `underline:` and `inverted:` on `text`, `row` and `columns`. The line under a text runs from its first to its last character on every line, so the spaces that centre it stay clear. Inverted text is white on black, and every line is filled with spaces up to the edge of the paper, so a heading becomes a bar. Both together throw, because a printer does not underline inverted text. Text output is unchanged by either.
- `Receipt.image` and `ReceiptImage`: a picture in black and white, for example a logo, sent as a raster bit image (`GS v 0`). An image is made from rows of characters (`fromRows`), from grey values (`fromLuminance`) or from the RGBA bytes of a decoded picture (`fromRgba`), with a threshold between black and white. `size:` lets the printer double the dots. With `paperDots:` the image is centred or moved to the right by white dots in front of every row, and an image wider than the paper throws. Text output shows `[Image: 96 x 40 dots]`.

## 0.9.0

- `ReceiptCharset.pc737`: Greek, capital and small letters with the accented vowels, `ϊ ϋ Ϊ Ϋ`, the final sigma and box-drawing characters. Table 14 on Epson-compatible printers. `ΐ` and `ΰ` are not in the code page, and it has no euro sign.
- `ReceiptCharset.pc775`: the letters of Lithuanian, Latvian and Estonian, with the Polish letters, `ß` and box-drawing characters. Table 33 on Epson-compatible printers, which list it as WPC775. It has no euro sign.
- `ReceiptCharset.pc857`: Turkish (`ç ğ ı İ ö ş ü` and their capitals) with the Western European letters of PC850 and box-drawing characters. Table 13 on Epson-compatible printers. `€` is not sent: the first version of the code page has none and printers differ on the later one. `₺` is not in the code page.
- Code that switches over every `ReceiptCharset` value needs a case for the new ones.
- `Receipt.missing(charset)` and `ReceiptCharset.missing(text)`: the characters a code page does not have and that would print as `?`, each once, in the order they appear. For checking a receipt or a product name before it reaches the printer, and for choosing between the code pages a printer has.
- `ReceiptBarcode.upcE`: UPC-E from its 6 digits, from 7 with the number system `0` or 8 with the check digit, or from a UPC-A number of 11 or 12 digits that has a short form. A wrong check digit, a UPC-A number without a short form and six digits that are not the short form of their number throw. Text output shows the eight digits; the printer gets the UPC-A number, which it shortens.

## 0.8.0

- `ReceiptCharset.pc852`: the Latin letters of Central Europe (Polish, Czech, Slovak, Hungarian, Croatian, Slovenian) with box-drawing characters. Table 18 on Epson-compatible printers. It has no euro sign.
- `ReceiptCharset.pc866`: Cyrillic for Russian and Bulgarian, with `Ё Є Ї Ў`, `№` and box-drawing characters. Table 17 on Epson-compatible printers. The Ukrainian and Belarusian `і` is not in the code page.
- Code that switches over every `ReceiptCharset` value needs a case for the new ones.

## 0.7.0

- `ReceiptBarcode.upcA`: UPC-A, 11 digits or 12 with the check digit. A missing check digit is added, a wrong one throws, as for EAN.
- `ReceiptBarcode.code39`: Code 39 with digits, capital letters, space and `- . $ / + %`. The printer adds the start and stop character.
- `ReceiptBarcode.itf`: ITF (Interleaved 2 of 5), an even number of digits.
- `ReceiptBarcode.code128C`: Code 128 with code set C, an even number of digits at two per bar pattern. `code128` is unchanged and still sends code set B.
- Code that switches over every `ReceiptBarcode` value needs a case for the new ones.
- `size:` on `Receipt.columns`: a table row in double width, double height or both. A wide row is laid out on half the columns, and its widths and gap count characters of that size.

## 0.6.1

- Docs: the README says the package is on pub.dev and installs it with `dart pub add receipt_builder`. No code changes.

## 0.6.0

- `Receipt.openDrawer`: opens the cash drawer plugged into the printer (`ESC p`), on pin 2 or pin 5, with the length of the pulse and of the pause after it. It is sent where it was added, so the drawer can open before the receipt prints or after it. Text output ignores it.

## 0.5.0

- `Receipt.qrCode`: a QR code drawn by the printer (`GS ( k`), with module size, error correction level and alignment. Content is sent as UTF-8.
- `Receipt.barcode`: Code 128, EAN-13 or EAN-8 drawn by the printer (`GS k`), with height, module width and readable text above or below. A missing EAN check digit is added, a wrong one throws.
- In `toText()` a code is a line with its kind and content in brackets, for example `[QR: https://example.com/r/4711]`.

## 0.4.0

- `ReceiptCharset` and `charset:` on `toEscPos`: the text can be encoded as PC858 for printers that have no Windows-1252 table. PC858 has the euro sign and the box-drawing characters, so `rule('─')` prints a solid line. Windows-1252 stays the default.

## 0.3.0

- `ReceiptSize` and `size:` on `text` and `row`: double-width, double-height and double-size lines (`GS !`). Wide text is laid out on half the columns, and `toText()` shows it with a space after each character, so a preview still has the columns of the paper.

## 0.2.0

- `Receipt.columns` and `ReceiptColumn`: table rows with any number of columns. A column has a fixed width or shares what is left, every cell wraps inside its own column, and each column has its own alignment.

## 0.1.0

- `Receipt`: text with alignment and word wrap, two-column rows, rules, feeds and cuts on a fixed number of columns.
- `toText()` for previews, logs and tests; `toEscPos()` for thermal printers that understand ESC/POS.
- Text is encoded as Windows-1252; characters outside it are printed as `?`.
- Control characters in text are replaced, so text that comes from outside cannot carry printer commands.
