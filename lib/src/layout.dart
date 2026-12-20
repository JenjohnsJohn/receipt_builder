/// Where a line of text sits within the width of the paper.
enum ReceiptAlign {
  /// At the left edge.
  left,

  /// In the middle. An odd number of spare columns leaves the extra one on
  /// the right.
  center,

  /// At the right edge.
  right,
}

final _control = RegExp(r'[\x00-\x09\x0B-\x1F\x7F]');

/// Replaces control characters, except line breaks, with spaces.
///
/// Product names and notes are typed by people. Without this, a name that
/// contains an escape character could send a command to the printer.
String sanitize(String text) =>
    text.replaceAll('\r\n', '\n').replaceAll(_control, ' ');

/// Breaks [text] into lines of at most [width] characters.
///
/// Lines break between words, a line break in the text is kept, and runs of
/// spaces collapse to one. A word longer than a line is cut at the width.
List<String> wrap(String text, int width) {
  final lines = <String>[];
  for (final paragraph in sanitize(text).split('\n')) {
    final firstLine = lines.length;
    var current = '';
    for (var word in paragraph.split(' ')) {
      while (word.length > width) {
        if (current.isNotEmpty) {
          lines.add(current);
          current = '';
        }
        lines.add(word.substring(0, width));
        word = word.substring(width);
      }
      if (word.isEmpty) continue;
      if (current.isEmpty) {
        current = word;
      } else if (current.length + 1 + word.length <= width) {
        current = '$current $word';
      } else {
        lines.add(current);
        current = word;
      }
    }
    // An empty paragraph is still a line.
    if (current.isNotEmpty || lines.length == firstLine) lines.add(current);
  }
  return lines;
}

/// Pads [line] on the left so that it sits at [align] within [width].
///
/// Nothing is added on the right: trailing spaces only cost paper feed time.
String alignLine(String line, int width, ReceiptAlign align) {
  final spare = width - line.length;
  if (spare <= 0) return line;
  return switch (align) {
    ReceiptAlign.left => line,
    ReceiptAlign.center => ' ' * (spare ~/ 2) + line,
    ReceiptAlign.right => ' ' * spare + line,
  };
}

/// Lays out [left] and [right] as one row: [right] ends at the right edge of
/// the first line, [left] wraps in the columns that remain.
///
/// Throws an [ArgumentError] when [right] leaves no column for [left].
List<String> layoutRow(String left, String right, int width) {
  final value = sanitize(right).replaceAll('\n', ' ').trim();
  final leftWidth = width - value.length - 1;
  if (leftWidth < 1) {
    throw ArgumentError.value(
      right,
      'right',
      'Leaves no room for the left text on $width columns',
    );
  }
  final lines = wrap(left, leftWidth);
  return [
    (lines.first.padRight(leftWidth + 1) + value).trimRight(),
    ...lines.skip(1),
  ];
}
