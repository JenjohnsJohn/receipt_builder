import 'package:receipt_builder/receipt_builder.dart';
import 'package:receipt_builder/src/compose.dart';
import 'package:receipt_builder/src/layout.dart';
import 'package:test/test.dart';

/// The letters of the seven code pages that Unicode also lets a text write
/// as a base letter and one combining mark, in the order of their code
/// points.
const _letters =
    'ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäåçèéêëìíî'
    'ïñòóôõöùúûüýÿĀāĂăĄąĆćČčĎďĒēĖėĘęĚěĞğĢģĪīĮ'
    'įİĶķĹĺĻļĽľŃńŅņŇňŌōŐőŔŕŖŗŘřŚśŞşŠšŢţŤťŪūŮů'
    'ŰűŲųŸŹźŻżŽžΆΈΉΊΌΎΏΪΫάέήίϊϋόύώЁЇЎЙйёїў';

/// The same letters, each as its base letter and its mark (what Unicode's
/// normalization form D gives for them).
const _decomposed =
    'A\u0300A\u0301A\u0302A\u0303A\u0308A\u030AC\u0327E\u0300'
    'E\u0301E\u0302E\u0308I\u0300I\u0301I\u0302I\u0308N\u0303'
    'O\u0300O\u0301O\u0302O\u0303O\u0308U\u0300U\u0301U\u0302'
    'U\u0308Y\u0301a\u0300a\u0301a\u0302a\u0303a\u0308a\u030A'
    'c\u0327e\u0300e\u0301e\u0302e\u0308i\u0300i\u0301i\u0302'
    'i\u0308n\u0303o\u0300o\u0301o\u0302o\u0303o\u0308u\u0300'
    'u\u0301u\u0302u\u0308y\u0301y\u0308A\u0304a\u0304A\u0306'
    'a\u0306A\u0328a\u0328C\u0301c\u0301C\u030Cc\u030CD\u030C'
    'd\u030CE\u0304e\u0304E\u0307e\u0307E\u0328e\u0328E\u030C'
    'e\u030CG\u0306g\u0306G\u0327g\u0327I\u0304i\u0304I\u0328'
    'i\u0328I\u0307K\u0327k\u0327L\u0301l\u0301L\u0327l\u0327'
    'L\u030Cl\u030CN\u0301n\u0301N\u0327n\u0327N\u030Cn\u030C'
    'O\u0304o\u0304O\u030Bo\u030BR\u0301r\u0301R\u0327r\u0327'
    'R\u030Cr\u030CS\u0301s\u0301S\u0327s\u0327S\u030Cs\u030C'
    'T\u0327t\u0327T\u030Ct\u030CU\u0304u\u0304U\u030Au\u030A'
    'U\u030Bu\u030BU\u0328u\u0328Y\u0308Z\u0301z\u0301Z\u0307'
    'z\u0307Z\u030Cz\u030C\u0391\u0301\u0395\u0301\u0397\u0301\u0399\u0301\u039F\u0301'
    '\u03A5\u0301\u03A9\u0301\u0399\u0308\u03A5\u0308\u03B1\u0301\u03B5\u0301\u03B7\u0301\u03B9\u0301'
    '\u03B9\u0308\u03C5\u0308\u03BF\u0301\u03C5\u0301\u03C9\u0301\u0415\u0308\u0406\u0308\u0423\u0306'
    '\u0418\u0306\u0438\u0306\u0435\u0308\u0456\u0308\u0443\u0306';

void main() {
  group('compose', () {
    test('the lists of this file have 157 letters, two code units each', () {
      expect(_letters.length, 157);
      expect(_letters.runes.toSet().length, 157);
      expect(_decomposed.length, 314);
    });

    test('every such letter comes back from its two parts', () {
      for (var index = 0; index < _letters.length; index++) {
        final parts = _decomposed.substring(index * 2, index * 2 + 2);
        expect(compose(parts), _letters[index], reason: _letters[index]);
        expect(
          compose('x${parts}y$parts'),
          'x${_letters[index]}y${_letters[index]}',
        );
      }
    });

    test('all of them in one text', () {
      expect(compose(_decomposed), _letters);
    });

    test('every such letter is in a code page, in one byte', () {
      for (var index = 0; index < _letters.length; index++) {
        final parts = _decomposed.substring(index * 2, index * 2 + 2);
        final pages = [
          for (final charset in ReceiptCharset.values)
            if (charset.encode(_letters[index]).single != 0x3F) charset,
        ];
        expect(pages, isNotEmpty, reason: _letters[index]);
        for (final charset in pages) {
          expect(
            charset.encode(parts),
            charset.encode(_letters[index]),
            reason: '${_letters[index]} in ${charset.name}',
          );
        }
      }
    });

    test('text without a combining mark is the same text', () {
      const text = 'Flat white 3,50 € – Żurek, Καφές, Чай';
      expect(identical(compose(text), text), isTrue);
      expect(compose(''), '');
      expect(compose('e'), 'e');
    });

    test('letters that are already one stay', () {
      expect(compose(_letters), _letters);
    });

    test('a mark with no letter in front of it stays', () {
      expect(compose('\u0301'), '\u0301');
      expect(compose('\u0301e'), '\u0301e');
      expect(compose(' \u0301'), ' \u0301');
      expect(compose('a \u0308b'), 'a \u0308b');
    });

    test('a pair that is no letter of a code page stays', () {
      expect(compose('q\u0301'), 'q\u0301');
      expect(compose('a\u030C'), 'a\u030C'); // ǎ is in none of the seven
      expect(compose('s\u0326'), 's\u0326'); // ș with a comma below
      expect(compose('e\u0323'), 'e\u0323'); // a mark outside the table
      expect(compose('ι\u0301\u0308'), 'ί\u0308');
    });

    test('one mark per letter: a second one stays', () {
      expect(compose('e\u0301\u0301'), 'é\u0301');
      expect(compose('ι\u0308\u0301'), 'ϊ\u0301'); // ΐ is not in PC737
      expect(compose('é\u0301'), 'é\u0301');
    });

    test('only a mark right after its letter is taken', () {
      expect(compose('e\u0323\u0301'), 'e\u0323\u0301');
      expect(compose('e \u0301'), 'e \u0301');
    });

    test('the same mark makes different letters', () {
      expect(compose('I\u0307 i\u0307 Z\u0307'), 'İ i\u0307 Ż');
      expect(compose('И\u0306 и\u0306 g\u0306 a\u0306'), 'Й й ğ ă');
      expect(compose('C\u0327 c\u030C c\u0301'), 'Ç č ć');
    });

    test('a character outside the basic plane is left alone', () {
      expect(compose('😀\u0301e\u0301😀'), '😀\u0301é😀');
    });

    test('pairs at the start, at the end and side by side', () {
      expect(compose('e\u0301te\u0301'), 'été');
      expect(compose('a\u0308o\u0308u\u0308'), 'äöü');
      expect(compose('Cre\u0300me bru\u0302le\u0301e'), 'Crème brûlée');
    });
  });

  group('layout of a text typed as letters and marks', () {
    test('sanitize puts them together and still takes control characters', () {
      expect(sanitize('Cafe\u0301\x1B'), 'Café ');
      expect(sanitize('e\x07\u0301'), 'e \u0301');
    });

    test('a word counts the columns it prints in', () {
      expect(wrap('Cafe\u0301 cre\u0300me', 10), ['Café crème']);
      expect(wrap('Cafe\u0301 cre\u0300me', 5), ['Café', 'crème']);
      expect(wrap('bru\u0302le\u0301e', 3), ['brû', 'lée']);
    });

    test('a row ends at the right edge', () {
      expect(layoutRow('Cafe\u0301', '2,50', 12), ['Café    2,50']);
      expect(layoutRow('Tee', '2,50 z\u0142', 12), ['Tee  2,50 zł']);
      expect(layoutRow('Cre\u0300me', '1,00 Z\u0307', 14, fill: '.'), [
        'Crème . 1,00 Ż',
      ]);
    });

    test('the cell of a table keeps its width', () {
      expect(
        layoutColumns([
          const ReceiptColumn('2 x'),
          const ReceiptColumn('Z\u0307urek', width: 6),
          const ReceiptColumn('18,00', width: 5, align: ReceiptAlign.right),
        ], 16),
        ['2 x Żurek  18,00'],
      );
    });

    test('centred and right-aligned text is placed by what prints', () {
      expect(
        alignLine(sanitize('e\u0301te\u0301'), 7, ReceiptAlign.center),
        '  été',
      );
      expect(
        alignLine(sanitize('e\u0301te\u0301'), 7, ReceiptAlign.right),
        '    été',
      );
    });
  });

  group('a receipt typed as letters and marks', () {
    Receipt build(String name, String heading) => Receipt(width: 24)
      ..text(heading, align: ReceiptAlign.center, fill: '=')
      ..row(name, '3,50', fill: '.')
      ..text(name, size: ReceiptSize.wide)
      ..text(name, indent: 2, underline: true)
      ..text(heading, inverted: true)
      ..columns([
        ReceiptColumn(name),
        ReceiptColumn(heading, align: ReceiptAlign.right),
      ]);

    const samples = <ReceiptCharset, (String, String, String, String)>{
      ReceiptCharset.windows1252: (
        'Cre\u0300me bru\u0302le\u0301e',
        'Crème brûlée',
        'Cafe\u0301 A\u030Ase',
        'Café Åse',
      ),
      ReceiptCharset.pc858: (
        'Jalapen\u0303o',
        'Jalapeño',
        'Mu\u0308sli',
        'Müsli',
      ),
      ReceiptCharset.pc852: (
        'Z\u0307urek s\u0301la\u0328ski',
        'Żurek śląski',
        'Kola\u0301c\u030C',
        'Koláč',
      ),
      ReceiptCharset.pc866: (
        'Чаи\u0306 зеле\u0308ныи\u0306',
        'Чай зелёный',
        'И\u0306огурт',
        'Йогурт',
      ),
      ReceiptCharset.pc737: (
        'Καφε\u0301ς ελληνικο\u0301ς',
        'Καφές ελληνικός',
        'Τσα\u0301ι\u0308',
        'Τσάϊ',
      ),
      ReceiptCharset.pc775: (
        'S\u030Caltibars\u030Cc\u030Ciai',
        'Šaltibarščiai',
        'Ke\u0304fi\u0304rs',
        'Kēfīrs',
      ),
      ReceiptCharset.pc857: (
        'C\u0327ig\u0306 ko\u0308fte',
        'Çiğ köfte',
        'I\u0307skender',
        'İskender',
      ),
    };

    test('has the lines of the receipt typed with whole letters', () {
      for (final (parts, whole, headingParts, heading) in samples.values) {
        expect(
          build(parts, headingParts).toLines(),
          build(whole, heading).toLines(),
          reason: whole,
        );
      }
    });

    test('has its bytes in every code page, and no question mark', () {
      for (final MapEntry(
            key: charset,
            value: (parts, whole, headingParts, heading),
          )
          in samples.entries) {
        final bytes = build(parts, headingParts).toEscPos(charset: charset);
        expect(
          bytes,
          build(whole, heading).toEscPos(charset: charset),
          reason: charset.name,
        );
        expect(bytes, isNot(contains(0x3F)), reason: charset.name);
      }
    });

    test('misses nothing in its code page', () {
      for (final MapEntry(key: charset, value: (parts, _, headingParts, _))
          in samples.entries) {
        expect(
          build(parts, headingParts).missing(charset),
          isEmpty,
          reason: charset.name,
        );
      }
    });

    test('shows whole letters as text', () {
      final receipt = Receipt(width: 16)..row('Cafe\u0301', '2,50');
      expect(receipt.toText(), 'Café        2,50\n');
    });

    test('lists the letter, not the mark, where the code page lacks it', () {
      final receipt = Receipt(width: 16)..row('Z\u0307urek', '18,00');
      expect(receipt.missing(ReceiptCharset.windows1252), {'Ż'});
      expect(receipt.missing(ReceiptCharset.pc852), isEmpty);
    });

    test('a mark that makes no letter still prints as a question mark', () {
      final receipt = Receipt(width: 16)..text('q\u0301');
      expect(receipt.toLines(), ['q\u0301']);
      expect(receipt.missing(ReceiptCharset.windows1252), {'\u0301'});
      final bytes = receipt.toEscPos();
      expect(String.fromCharCodes(bytes), contains('q?'));
    });
  });

  group('ReceiptCharset with letters and marks', () {
    test('encode gives one byte for the pair', () {
      expect(ReceiptCharset.windows1252.encode('Cafe\u0301'), [
        0x43,
        0x61,
        0x66,
        0xE9,
      ]);
      expect(
        ReceiptCharset.pc858.encode('e\u0301'),
        ReceiptCharset.pc858.encode('é'),
      );
    });

    test('encode gives one question mark where the page lacks the letter', () {
      expect(ReceiptCharset.windows1252.encode('o\u030B'), [0x3F]);
      expect(ReceiptCharset.pc866.encode('e\u0301'), [0x3F]);
    });

    test('encode keeps a mark that makes no letter as a question mark', () {
      expect(ReceiptCharset.windows1252.encode('q\u0301'), [0x71, 0x3F]);
    });

    test('missing lists nothing for a pair the page has', () {
      expect(
        ReceiptCharset.windows1252.missing('Cafe\u0301 cre\u0300me'),
        isEmpty,
      );
      expect(ReceiptCharset.pc852.missing('Z\u0307urek'), isEmpty);
    });

    test('missing lists the letter where the page lacks it, once', () {
      expect(ReceiptCharset.windows1252.missing('o\u030B ő'), {'ő'});
      expect(ReceiptCharset.pc866.missing('e\u0301'), {'é'});
    });

    test('missing agrees with encode for every pair in every page', () {
      for (final charset in ReceiptCharset.values) {
        for (var index = 0; index < _letters.length; index++) {
          final parts = _decomposed.substring(index * 2, index * 2 + 2);
          final lacks = charset.encode(parts).single == 0x3F;
          expect(
            charset.missing(parts),
            lacks ? {_letters[index]} : isEmpty,
            reason: '${_letters[index]} in ${charset.name}',
          );
        }
      }
    });
  });
}
