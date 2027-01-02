# Contributing

Issues and pull requests are welcome. The package is small on purpose, so the most useful
contributions are bug reports with the bytes or the text you got, results from a real printer, and
new code pages.

## Checks

Every pull request has to pass what CI runs:

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
dart test -p node
dart test -p node -c dart2wasm
dart run example/receipt_builder_example.dart
dart pub publish --dry-run
```

The two `-p node` lines run the same tests compiled to JavaScript and to WebAssembly and need
Node.js 22 or newer. A new test of the image code that expects fixed dots belongs in
`test/platform_test.dart` if the numbers in it could differ between platforms; its generator and
its sums stay in the range a JavaScript number keeps exactly.

What the example prints is held in `test/example_test.dart`, one group per part of the example:
the lines, the byte counts and the calls that build them. Every receipt and picture of the example
is held there, from the first receipt to the two lines about what would print as `?`. A change to
the example needs the matching change there, and a new part gets a test in the group it fits or a
group of its own.

## Reporting a problem

[Open an issue](https://github.com/JenjohnsJohn/receipt_builder/issues/new/choose): there is a form for a bug and one for a result from a real printer, and both ask for what is listed here. Please include:

- the calls that built the receipt, and the width;
- what `toText()` printed and what you expected, or the bytes of `toEscPos()` around the place that is wrong;
- for a printing problem: the printer model, the paper width and the table number you passed as `codePage`.

A photo of the paper helps, but please cover anything that identifies a shop or a customer.

## Results from a real printer

The ESC/POS bytes are pinned by tests and have not been run on hardware yet. If you print the
example on a printer, open an issue with the model, the code page table you used and whether bold,
large text, the rule and the cut came out as in `toText()`, whether the QR code and the barcode
scan, and whether `openDrawer()` opened a drawer (with the drawer model and the pulse you used). Models that work will be listed in the README.

## Adding a code page

A code page is one file in `lib/src/` and one value of `ReceiptCharset`:

1. Write the upper half of the table (bytes 0x80 to 0xFF) as eight strings of sixteen characters, in
   code-page order, and hand it to `HighTable`, the way `lib/src/pc858.dart` does. It can then be read
   against a published chart of the code page.
2. Add the value to `ReceiptCharset` with the number of its table on Epson-compatible printers (`epsonTable`)
   and a doc comment that says what the code page has and names that number, route `encode` to the new
   function, and add a row to the table under "Code pages" in the README. `test/epson_table_docs_test.dart`
   fails when the three numbers differ.
3. Add tests like `test/pc852_test.dart`: a few known bytes, `?` for a character the page does not
   have, `?` for control characters, and the check that every byte from 0x80 to 0xFF is produced by
   exactly one character.
4. Say in the pull request which chart the table was checked against.

The package only handles code pages with one byte per character; layout counts characters and relies on it.

## What stays out

- Sending bytes to a printer (Bluetooth, USB, network). The package returns bytes; transport belongs to the app.
- Dependencies. The package has none, and a feature that needs one should be a separate package.
- Aligning text through printer commands. Text is laid out with spaces so that `toText()` and the paper
  agree. Only QR codes and barcodes, which the printer draws itself, are placed with its alignment command.

## Style

- Public API has doc comments that say what happens at the edges (text too long, unknown character).
- A call that cannot be laid out throws when it is made, not when the receipt is printed.
- Commit messages follow Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `chore:`).
- Behaviour changes come with a test and a line in `CHANGELOG.md`.
