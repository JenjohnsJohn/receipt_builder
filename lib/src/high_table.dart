/// A code page that is ASCII up to 0x7E and has its own 128 characters from
/// 0x80 to 0xFF, as the DOS code pages do.
final class HighTable {
  /// [high] is the upper half of the code page in its own order: the
  /// character at position n is the byte 0x80 + n. A position the code page
  /// leaves empty is written as U+FFFD; no character is encoded as its byte.
  HighTable(String high)
    : assert(high.length == 128, 'a code page has 128 upper characters'),
      _bytes = {
        for (final (index, unit) in high.codeUnits.indexed)
          if (unit != _empty) unit: 0x80 + index,
      };

  final Map<int, int> _bytes;

  static const _questionMark = 0x3F;
  static const _empty = 0xFFFD;

  /// The bytes of [text], one per character.
  ///
  /// A character the code page does not have becomes `?`. So does a control
  /// character: a byte below 0x20 would be read by the printer as a command.
  List<int> encode(String text) {
    final bytes = <int>[];
    for (final rune in text.runes) {
      final printableAscii = rune >= 0x20 && rune < 0x7F;
      bytes.add(printableAscii ? rune : _bytes[rune] ?? _questionMark);
    }
    return bytes;
  }
}
