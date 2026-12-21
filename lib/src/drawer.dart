/// The connector pin a cash drawer listens on.
///
/// A drawer is plugged into the printer and opens when the printer sends a
/// pulse down one of two pins. Most drawers are wired to pin 2; a second
/// drawer on the same printer, or a differently wired cable, uses pin 5.
enum ReceiptDrawerPin {
  /// Pin 2 of the drawer connector, the usual one.
  pin2,

  /// Pin 5 of the drawer connector.
  pin5,
}

/// The longest pulse or pause the command can carry: 255 steps of 2 ms.
const maxDrawerTime = Duration(milliseconds: 510);

/// `ESC p m t1 t2`: a pulse on [pin] that lasts [on], followed by a pause
/// of [off]. Both times travel as a number of 2 ms steps.
///
/// Throws a [RangeError] when a time is outside 2 to 510 milliseconds.
List<int> drawerCommand(ReceiptDrawerPin pin, Duration on, Duration off) => [
  0x1B,
  0x70,
  pin == ReceiptDrawerPin.pin2 ? 0 : 1,
  _steps(on, 'on'),
  _steps(off, 'off'),
];

int _steps(Duration time, String name) {
  final milliseconds = time.inMilliseconds;
  RangeError.checkValueInInterval(
    milliseconds,
    2,
    maxDrawerTime.inMilliseconds,
    name,
    'Must be between 2 and 510 milliseconds',
  );
  // Half a step rounds up, so 5 ms is sent as three steps (6 ms).
  return (milliseconds + 1) ~/ 2;
}
