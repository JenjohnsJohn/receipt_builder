import 'package:receipt_builder/receipt_builder.dart';

void main() {
  final receipt = Receipt(width: 32)
    ..text('CORNER CAFE', align: ReceiptAlign.center, bold: true)
    ..text('Open daily 8-18', align: ReceiptAlign.center)
    ..rule()
    ..row('2 x Flat white', '7.00')
    ..row('1 x Cheese toastie with pickles and mustard', '6.50')
    ..rule()
    ..row('TOTAL EUR', '13.50', bold: true)
    ..feed()
    ..text('Thank you!', align: ReceiptAlign.center)
    ..feed(3)
    ..cut();

  // What the paper will show.
  print(receipt.toText());

  // What goes to the printer, over whatever connection the app has
  // (Bluetooth, USB, a socket on port 9100).
  final bytes = receipt.toEscPos(codePage: 16);
  print('${bytes.length} bytes for the printer');
}
