import 'package:receipt_builder/src/layout.dart';
import 'package:test/test.dart';

void main() {
  group('wrap', () {
    test('keeps a line that fits', () {
      expect(wrap('Flat white', 10), ['Flat white']);
    });

    test('breaks between words', () {
      expect(wrap('one two three four', 9), ['one two', 'three', 'four']);
    });

    test('cuts a word that is longer than a line', () {
      expect(wrap('abcdefghij', 4), ['abcd', 'efgh', 'ij']);
      expect(wrap('abcdefgh', 4), ['abcd', 'efgh']);
    });

    test('goes on after a long word on the line of its last piece', () {
      expect(wrap('a abcdefghij b', 4), ['a', 'abcd', 'efgh', 'ij b']);
    });

    test('keeps line breaks, including empty lines', () {
      expect(wrap('one\n\ntwo', 10), ['one', '', 'two']);
      expect(wrap('', 10), ['']);
    });

    test('reads a Windows line ending as one line break', () {
      expect(wrap('one\r\ntwo', 10), ['one', 'two']);
    });

    test('collapses runs of spaces and drops them at the edges', () {
      expect(wrap('  one   two  ', 10), ['one two']);
    });

    test('never returns a line longer than the width', () {
      const text =
          'The quick brown fox jumps over the extraordinarily lazy dog';
      for (var width = 1; width <= 60; width++) {
        expect(wrap(text, width).every((line) => line.length <= width), isTrue);
      }
    });
  });

  group('sanitize', () {
    test('replaces control characters with spaces', () {
      expect(sanitize('a\x1Bb\tc\x7Fd\x00e'), 'a b c d e');
    });

    test('keeps line breaks and everything printable', () {
      expect(sanitize('Grüße\n5 €'), 'Grüße\n5 €');
    });
  });

  group('alignLine', () {
    test('left adds nothing', () {
      expect(alignLine('abc', 8, ReceiptAlign.left), 'abc');
    });

    test('right ends at the last column', () {
      expect(alignLine('abc', 8, ReceiptAlign.right), '     abc');
    });

    test('center leaves the odd column on the right', () {
      expect(alignLine('abc', 8, ReceiptAlign.center), '  abc');
      expect(alignLine('abcd', 8, ReceiptAlign.center), '  abcd');
    });

    test('leaves a full line alone', () {
      expect(alignLine('abcdefgh', 8, ReceiptAlign.center), 'abcdefgh');
    });
  });

  group('layoutRow', () {
    test('puts the right text at the right edge', () {
      expect(layoutRow('Tea', '2.50', 12), ['Tea     2.50']);
    });

    test('wraps the left text without running under the right text', () {
      expect(layoutRow('Cheese toastie with pickles', '6.50', 17), [
        'Cheese       6.50',
        'toastie with',
        'pickles',
      ]);
    });

    test('keeps one space between the two when the left text is full', () {
      expect(layoutRow('abcdefg', '1.00', 12), ['abcdefg 1.00']);
      expect(layoutRow('abcdefgh', '1.00', 12), ['abcdefg 1.00', 'h']);
    });

    test('does not pad a row without a right text', () {
      expect(layoutRow('Note', '', 12), ['Note']);
    });

    test('throws when the right text leaves no room', () {
      expect(() => layoutRow('Tea', '12345678901', 12), throwsArgumentError);
      expect(layoutRow('Tea', '1234567890', 12), ['T 1234567890', 'e', 'a']);
    });

    test('puts a right text with a line break on one line', () {
      expect(layoutRow('Tea', '2\n50', 12), ['Tea     2 50']);
    });
  });
}
