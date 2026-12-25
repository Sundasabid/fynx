/// What came back from scanning a receipt photo.
///
/// Both halves of the scan in one value: where the photo now lives, and what
/// the server read off it. They travel together because the review screen
/// needs both — the fields to show, and the reference to save on the receipt
/// once the person confirms them.
///
/// Every field here has already been validated on the server against this
/// user's own categories and a plausible amount and date, so the screen can
/// show them without re-checking (audit H4). Nothing is written anywhere
/// until the person presses confirm.
class ScannedReceipt {
  const ScannedReceipt({
    required this.imageReference,
    required this.merchant,
    required this.category,
    required this.amountMinor,
    required this.dateTime,
  });

  /// Where the photo is stored on the server, e.g.
  /// `receipts/images/550e8400-….jpg`.
  ///
  /// This, not the camera's path on the phone, is what goes on the receipt.
  /// A device path survives neither a reinstall nor a new phone, which left
  /// every saved receipt showing a broken image (audit H10).
  final String imageReference;

  final String merchant;

  /// One of the user's own category names: the server refuses a receipt whose
  /// category it cannot match, rather than inventing one.
  final String category;

  /// Paise, as a whole number, like every other amount in the app.
  final int amountMinor;

  final DateTime dateTime;
}
