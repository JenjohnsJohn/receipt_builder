import 'compose.dart';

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

/// How large the characters of a line are printed.
enum ReceiptSize {
  /// The standard font: one character is one column.
  normal,

  /// Twice as wide. A line holds half as many characters.
  wide,

  /// Twice as high, at the normal width.
  tall,

  /// Twice as wide and twice as high.
  large;

  /// Whether a character takes two columns of the paper.
  bool get isWide => this == wide || this == large;

  /// Whether a line takes two line heights of the paper.
  bool get isTall => this == tall || this == large;

  /// How many characters of this size fit on paper that is [width] columns
  /// wide. An odd column is left empty at the right edge.
  int columnsOn(int width) => isWide ? width ~/ 2 : width;
}

/// Puts a space after every character of [line] but the last, so that a
/// line of double-width characters takes the columns in text that it takes
/// on paper.
String spread(String line) => line.runes.map(String.fromCharCode).join(' ');

final _control = RegExp(r'[\x00-\x09\x0B-\x1F\x7F]');

/// Replaces control characters, except line breaks, with spaces, and puts
/// a letter and the combining mark after it together into one letter where
/// a code page has it (see [compose]).
///
/// Product names and notes are typed by people. Without the first, a name
/// that contains an escape character could send a command to the printer.
/// Without the second, a name typed as `e` and an accent would take two
/// columns and print as `e?`.
String sanitize(String text) =>
    compose(text.replaceAll('\r\n', '\n').replaceAll(_control, ' '));

/// Whether the character with [codeUnit] takes no column of its own on a
/// screen: a combining mark, which is drawn on the character in front of
/// it, or a character without a width, such as a zero-width space, a
/// joiner, a direction mark or a variation selector.
bool _takesNoColumn(int codeUnit) =>
    codeUnit >= 0x0300 && codeUnit <= 0x036F || // combining diacritical marks
    codeUnit >= 0x0483 && codeUnit <= 0x0489 || // Cyrillic combining marks
    codeUnit >= 0x1AB0 && codeUnit <= 0x1AFF || // marks, extended
    codeUnit >= 0x1DC0 && codeUnit <= 0x1DFF || // marks, supplement
    codeUnit >= 0x200B && codeUnit <= 0x200F || // zero width, direction
    codeUnit >= 0x202A && codeUnit <= 0x202E || // direction of a run
    codeUnit >= 0x2060 && codeUnit <= 0x2064 || // word joiner, invisible signs
    codeUnit >= 0x20D0 && codeUnit <= 0x20FF || // marks for symbols
    codeUnit >= 0xFE00 && codeUnit <= 0xFE0F || // variation selectors
    codeUnit >= 0xFE20 && codeUnit <= 0xFE2F; // half marks

/// The one character that [value] is, for a fill or a rule.
///
/// A letter typed as a letter and its combining mark is the one letter, as
/// in text (see [sanitize]), so `e` followed by U+0301 fills a line with
/// `é`. The character that comes back is the one to repeat: repeating
/// [value] itself would put two characters into every column.
///
/// A combining mark without its letter and a character without a width are
/// not visible characters: a line of them is empty on a screen, or sits on
/// the character in front of it, and prints as a line of `?`, because no
/// code page has them.
///
/// Throws an [ArgumentError] under [name] unless [value] is one visible
/// character.
String oneCharacter(String value, String name) {
  final character = sanitize(value);
  if (character.length != 1 ||
      character.trim().isEmpty ||
      _takesNoColumn(character.codeUnitAt(0))) {
    throw ArgumentError.value(value, name, 'Must be one visible character');
  }
  return character;
}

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

/// Places [line] at [align] within [width] like [alignLine] and fills the
/// columns beside it with [fill], one space away from the text:
/// `------ ITEMS ------`.
///
/// A side needs two columns, one for the space and one for a character; a
/// side of one column stays empty. A centred line with an odd number of
/// spare columns has the extra one on the right, as without [fill]. An
/// empty line stays empty, because it has no text to fill up to, and a
/// line that takes the whole width has no column left.
///
/// Throws an [ArgumentError] when [fill] is not one visible character.
String fillLine(String line, int width, ReceiptAlign align, String fill) {
  fill = oneCharacter(fill, 'fill');
  final spare = width - line.length;
  if (line.isEmpty || spare <= 0) return line;
  final before = switch (align) {
    ReceiptAlign.left => 0,
    ReceiptAlign.center => spare ~/ 2,
    ReceiptAlign.right => spare,
  };
  final after = spare - before;
  final lead = before >= 2 ? '${fill * (before - 1)} ' : ' ' * before;
  final trail = after >= 2 ? ' ${fill * (after - 1)}' : '';
  return '$lead$line$trail';
}

/// The columns that are left for text when every line starts [indent]
/// characters in from the left edge of [width] columns.
///
/// Throws a [RangeError] when [indent] is negative, and an [ArgumentError]
/// when it leaves no column.
int indentedWidth(int width, int indent) {
  if (indent < 0) {
    throw RangeError.range(indent, 0, null, 'indent');
  }
  if (indent >= width) {
    throw ArgumentError.value(
      indent,
      'indent',
      'Leaves no column for the text on $width columns',
    );
  }
  return width - indent;
}

/// Moves [lines] to the right by [indent] spaces.
///
/// An empty line stays empty: spaces at the end of a line only cost paper
/// feed time.
List<String> indentLines(List<String> lines, int indent) {
  if (indent == 0) return lines;
  final space = ' ' * indent;
  return [for (final line in lines) line.isEmpty ? line : '$space$line'];
}

/// Lays out [left] and [right] as one row: [right] ends at the right edge of
/// the first line, [left] wraps in the columns that remain.
///
/// With [fill], the columns between the two on the first line are filled
/// with that character, one space away from each text: `Tea ...... 2.50`.
/// The space on each side stays, so the leader needs a gap of three columns
/// or more; a narrower gap stays empty, and so does a row without a left or
/// a right text, which has nothing to lead from or to.
///
/// Throws an [ArgumentError] when [right] leaves no column for [left], or
/// when [fill] is not one visible character.
List<String> layoutRow(String left, String right, int width, {String? fill}) {
  if (fill != null) fill = oneCharacter(fill, 'fill');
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
  final first = lines.first;
  final gap = leftWidth + 1 - first.length;
  final between =
      fill != null && gap >= 3 && first.isNotEmpty && value.isNotEmpty
      ? ' ${fill * (gap - 2)} '
      : ' ' * gap;
  return [(first + between + value).trimRight(), ...lines.skip(1)];
}

/// One cell of a row added with `Receipt.columns`.
final class ReceiptColumn {
  /// Creates a cell with [text].
  ///
  /// With [width], the column is that many characters wide. Without it, the
  /// column takes a share of the columns that the fixed ones leave over.
  const ReceiptColumn(this.text, {this.width, this.align = ReceiptAlign.left});

  /// What the cell shows. It wraps inside the column.
  final String text;

  /// Characters this column is wide, or `null` to share what is left.
  final int? width;

  /// Where the text sits inside the column.
  final ReceiptAlign align;
}

/// The width of every column in [columns] on paper that is [width] wide.
///
/// Fixed widths are kept. The columns that remain after them and the gaps are
/// split evenly between the others; spare columns go to the first of them.
///
/// Throws an [ArgumentError] when [columns] is empty, a fixed width is below
/// one, [gap] is negative, or a column would get no room.
List<int> columnWidths(List<ReceiptColumn> columns, int width, {int gap = 1}) {
  if (columns.isEmpty) {
    throw ArgumentError.value(columns, 'columns', 'Needs at least one column');
  }
  if (gap < 0) {
    throw ArgumentError.value(gap, 'gap', 'Must not be negative');
  }
  var fixed = gap * (columns.length - 1);
  var shared = 0;
  for (final column in columns) {
    final own = column.width;
    if (own == null) {
      shared++;
    } else if (own < 1) {
      throw ArgumentError.value(own, 'width', 'A column needs a character');
    } else {
      fixed += own;
    }
  }
  final rest = width - fixed;
  if (rest < shared || (shared == 0 && rest < 0)) {
    throw ArgumentError.value(
      columns,
      'columns',
      'Need ${fixed + shared} columns with their gaps, the paper has $width',
    );
  }
  var spare = shared == 0 ? 0 : rest % shared;
  return [
    for (final column in columns)
      column.width ?? rest ~/ shared + (spare-- > 0 ? 1 : 0),
  ];
}

/// Lays out [columns] side by side as one table row.
///
/// Every cell wraps inside its own column, so the row is as tall as its
/// tallest cell and shorter cells stay empty below their text. Columns are
/// [gap] spaces apart.
///
/// Throws an [ArgumentError] for the reasons listed at [columnWidths].
List<String> layoutColumns(
  List<ReceiptColumn> columns,
  int width, {
  int gap = 1,
}) {
  final widths = columnWidths(columns, width, gap: gap);
  final cells = [
    for (final (index, column) in columns.indexed)
      wrap(column.text, widths[index]),
  ];
  final height = cells.fold(
    0,
    (max, cell) => cell.length > max ? cell.length : max,
  );
  final separator = ' ' * gap;
  return [
    for (var line = 0; line < height; line++)
      [
        for (final (index, column) in columns.indexed)
          alignLine(
            line < cells[index].length ? cells[index][line] : '',
            widths[index],
            column.align,
          ).padRight(widths[index]),
      ].join(separator).trimRight(),
  ];
}
