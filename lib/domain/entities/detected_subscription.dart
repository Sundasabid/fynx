import 'package:equatable/equatable.dart';

import 'transaction.dart';

/// A merchant the person seems to pay on a regular footing.
///
/// Detection used to count repeats and nothing else: any merchant with three
/// charges in the window became a subscription, so a corner shop visited
/// three times in ninety days was listed beside Netflix and its average went
/// into the "fixed costs" total the card states (audit H35). A subscription
/// charges about the same each time, so that is now required of it.
class DetectedSubscription extends Equatable {
  const DetectedSubscription({
    required this.merchant,
    required this.avgAmountMinor,
    required this.occurrences,
  });

  /// How many charges make a pattern.
  static const int minimumOccurrences = 3;

  /// How far a charge may sit from the average and still be the same
  /// subscription: a fifth, which covers a price rise or a part month but
  /// not a different purchase altogether.
  static const double amountTolerance = 0.2;

  /// The most that can be listed, longest first by amount.
  static const int maxDetected = 10;

  /// Finds the recurring charges in a window of transactions.
  static List<DetectedSubscription> detect(
    List<TransactionEntity> transactions,
  ) {
    // Grouped on the lower-cased merchant, but the person's own spelling is
    // kept for the screen: capitalising the lower-cased key turned "HBL"
    // into "Hbl".
    final charges = <String, List<int>>{};
    final names = <String, String>{};

    for (final tx in transactions) {
      if (tx.isIncome) continue;
      final key = tx.merchant.toLowerCase().trim();
      if (key.isEmpty || key == 'unknown') continue;
      charges.putIfAbsent(key, () => []).add(tx.amountMinor);
      names.putIfAbsent(key, () => tx.merchant.trim());
    }

    final found = <DetectedSubscription>[];
    for (final entry in charges.entries) {
      final amounts = entry.value;
      if (amounts.length < minimumOccurrences) continue;

      final avgMinor = amounts.reduce((a, b) => a + b) ~/ amounts.length;
      if (avgMinor <= 0) continue;
      if (!_amountsAgree(amounts, avgMinor)) continue;

      found.add(
        DetectedSubscription(
          merchant: names[entry.key]!,
          avgAmountMinor: avgMinor,
          occurrences: amounts.length,
        ),
      );
    }

    found.sort((a, b) => b.avgAmountMinor.compareTo(a.avgAmountMinor));
    return found.take(maxDetected).toList();
  }

  /// Whether every charge sits within [amountTolerance] of the average.
  static bool _amountsAgree(List<int> amountsMinor, int avgMinor) {
    final allowed = (avgMinor * amountTolerance).round();
    for (final amount in amountsMinor) {
      if ((amount - avgMinor).abs() > allowed) return false;
    }
    return true;
  }

  final String merchant;

  /// In minor units (paise). See [Money].
  final int avgAmountMinor;
  final int occurrences;

  @override
  List<Object?> get props => [merchant, avgAmountMinor, occurrences];
}
