import 'package:receipt_builder/receipt_builder.dart';
import 'package:test/test.dart';

/// The bytes after the reset every job starts with.
List<int> body(Receipt receipt) => receipt.toEscPos().sublist(2);

Duration ms(int milliseconds) => Duration(milliseconds: milliseconds);

void main() {
  group('openDrawer', () {
    test('sends a 50 ms pulse and a 500 ms pause on pin 2 by default', () {
      expect(body(Receipt()..openDrawer()), [0x1B, 0x70, 0, 25, 250]);
    });

    test('uses pin 5 when asked', () {
      final receipt = Receipt()..openDrawer(pin: ReceiptDrawerPin.pin5);
      expect(body(receipt), [0x1B, 0x70, 1, 25, 250]);
    });

    test('sends the times in steps of two milliseconds', () {
      final receipt = Receipt()..openDrawer(on: ms(120), off: ms(240));
      expect(body(receipt), [0x1B, 0x70, 0, 60, 120]);
    });

    test('rounds half a step up', () {
      final receipt = Receipt()..openDrawer(on: ms(5), off: ms(101));
      expect(body(receipt).sublist(3), [3, 51]);
    });

    test('takes the shortest and the longest time of the command', () {
      final receipt = Receipt()..openDrawer(on: ms(2), off: ms(510));
      expect(body(receipt).sublist(3), [1, 255]);
    });

    test('ignores what is below a millisecond', () {
      final receipt = Receipt()
        ..openDrawer(on: const Duration(microseconds: 50999));
      expect(body(receipt)[3], 25);
    });

    test('throws for a time the command cannot carry', () {
      final receipt = Receipt();
      expect(() => receipt.openDrawer(on: Duration.zero), throwsRangeError);
      expect(() => receipt.openDrawer(on: ms(1)), throwsRangeError);
      expect(() => receipt.openDrawer(on: ms(511)), throwsRangeError);
      expect(() => receipt.openDrawer(off: ms(1)), throwsRangeError);
      expect(() => receipt.openDrawer(off: ms(512)), throwsRangeError);
      expect(() => receipt.openDrawer(on: ms(-50)), throwsRangeError);
      expect(receipt.toEscPos(), [0x1B, 0x40], reason: 'nothing was added');
    });

    test('names the argument that is out of range', () {
      expect(
        () => Receipt().openDrawer(off: ms(600)),
        throwsA(isA<RangeError>().having((e) => e.name, 'name', 'off')),
      );
    });

    test('is sent where it was added', () {
      final first = Receipt()
        ..openDrawer()
        ..text('A');
      expect(body(first), [0x1B, 0x70, 0, 25, 250, 0x41, 0x0A]);

      final last = Receipt()
        ..text('A')
        ..cut()
        ..openDrawer();
      expect(body(last), [
        0x41, 0x0A, //
        0x1D, 0x56, 65, 0, //
        0x1B, 0x70, 0, 25, 250, //
      ]);
    });

    test('leaves no trace in text output', () {
      final receipt = Receipt(width: 8)
        ..openDrawer()
        ..text('A')
        ..openDrawer(pin: ReceiptDrawerPin.pin5);
      expect(receipt.toLines(), ['A']);
      expect(receipt.toText(), 'A\n');
    });

    test('comes after the reset and the code page', () {
      final bytes = (Receipt()..openDrawer()).toEscPos(codePage: 16);
      expect(bytes, [0x1B, 0x40, 0x1B, 0x74, 16, 0x1B, 0x70, 0, 25, 250]);
    });
  });
}
