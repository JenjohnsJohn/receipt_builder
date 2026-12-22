# Security

## Supported versions

Fixes go into the newest release on [pub.dev](https://pub.dev/packages/receipt_builder). Older
versions do not get patches; the package is below 1.0 and has no dependencies, so moving to the
newest version is the fix.

## What counts

The package turns text into bytes that a printer runs as commands. These are security problems here:

- text passed to `text`, `row`, `columns`, a QR code or a barcode that ends up as a printer command
  in `toEscPos()` (for example a control character that is not taken out), so that data from a
  customer or an order could cut the paper, open the cash drawer or change the code page;
- input that makes layout or encoding run without end or use memory out of proportion to its length.

A receipt that looks wrong on paper, a missing character in a code page or a barcode that does not
scan is a bug, not a security problem. Please use the issue templates for those.

Sending the bytes to a printer is the app's job, so the transport (Bluetooth, USB, network) is out
of scope.

## Reporting

Please do not put the details in a public issue.

1. If the repository shows **Report a vulnerability** under the *Security* tab, use it. The report
   is private.
2. Otherwise open an issue titled "Security report" with no details. You get an answer there with a
   private way to send them.

Please include the calls that build the receipt, the width, and the bytes of `toEscPos()` around
the place that is wrong. You can expect a first answer within a week. A confirmed problem is fixed
in a new release, and the changelog entry names the reporter if they want that.
