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
