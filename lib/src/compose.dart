/// The combining marks this package puts together with the letter in front
/// of them, each with the letters it is known after and, at the same
/// position, the one letter the two become.
///
/// These are the letters of the code pages in `ReceiptCharset` that Unicode
/// also lets a text write as a base letter and one combining mark.
const _table = <int, (String, String)>{
  0x0300: ('AEIOUaeiou', 'ÀÈÌÒÙàèìòù'), // grave
  0x0301: (
    'ACEILNORSUYZaceilnorsuyzΑΕΗΙΟΥΩαεηιουω',
    'ÁĆÉÍĹŃÓŔŚÚÝŹáćéíĺńóŕśúýźΆΈΉΊΌΎΏάέήίόύώ',
  ), // acute
  0x0302: ('AEIOUaeiou', 'ÂÊÎÔÛâêîôû'), // circumflex
  0x0303: ('ANOano', 'ÃÑÕãñõ'), // tilde
  0x0304: ('AEIOUaeiou', 'ĀĒĪŌŪāēīōū'), // macron
  0x0306: ('AGagИУиу', 'ĂĞăğЙЎйў'), // breve
  0x0307: ('EIZez', 'ĖİŻėż'), // dot above
  0x0308: ('AEIOUYaeiouyΙΥιυІЕеі', 'ÄËÏÖÜŸäëïöüÿΪΫϊϋЇЁёї'), // diaeresis
  0x030A: ('AUau', 'ÅŮåů'), // ring above
  0x030B: ('OUou', 'ŐŰőű'), // double acute
  0x030C: ('CDELNRSTZcdelnrstz', 'ČĎĚĽŇŘŠŤŽčďěľňřšťž'), // caron
  0x0327: ('CGKLNRSTcgklnrst', 'ÇĢĶĻŅŖŞŢçģķļņŗşţ'), // cedilla
  0x0328: ('AEIUaeiu', 'ĄĘĮŲąęįų'), // ogonek
};

/// For every mark of [_table]: the letter in front of it, as a code unit,
/// and the letter the two become.
final Map<int, Map<int, int>> _byMark = {
  for (final MapEntry(key: mark, value: (bases, letters)) in _table.entries)
    mark: {
      for (var index = 0; index < bases.length; index++)
        bases.codeUnitAt(index): letters.codeUnitAt(index),
    },
};

/// Puts a letter and the combining mark right after it together into the
/// one letter they are, where a code page of this package has that letter:
/// `e` and U+0301 become `é`.
///
/// Text can arrive either way and looks the same on a screen. A printer
/// prints one byte as one character, so the mark on its own would be a
/// second character, a `?` after the bare letter.
///
/// Only a mark that directly follows its letter is taken, and only one per
/// letter. A pair that makes no letter of a code page stays as it is, and
/// so does everything else in [text].
String compose(String text) {
  StringBuffer? composed;
  var kept = 0;
  for (var index = 1; index < text.length; index++) {
    final letter = _byMark[text.codeUnitAt(index)]?[text.codeUnitAt(index - 1)];
    if (letter == null) continue;
    (composed ??= StringBuffer())
      ..write(text.substring(kept, index - 1))
      ..writeCharCode(letter);
    kept = index + 1;
  }
  if (composed == null) return text;
  composed.write(text.substring(kept));
  return composed.toString();
}
