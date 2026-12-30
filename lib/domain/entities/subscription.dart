import 'package:equatable/equatable.dart';
import 'package:penny/core/money/money.dart';

enum BillingCycle { weekly, monthly, yearly }

class SubscriptionEntity extends Equatable {
  final String id;
  final String name;

  /// What it bills each cycle, in minor units (paise). See [Money].
  final int amountMinor;
  final DateTime nextDueDate;
  final BillingCycle cycle;
  final String category;

  const SubscriptionEntity({
    required this.id,
    required this.name,
    required this.amountMinor,
    required this.nextDueDate,
    required this.cycle,
    required this.category,
  });

  /// What this bill costs in an average month, in minor units.
  ///
  /// The radar states a MONTHLY FIXED COSTS total, so a yearly bill is
  /// divided and a weekly one multiplied. A year holds 52 weeks, not 48:
  /// counting a weekly bill as four payments a month leaves one week in
  /// every quarter unpaid for and states the total 8% under what the
  /// person actually pays. Integer division drops the odd paisa, which is
  /// the right side to err on for a figure read as "about this much".
  int get monthlyEquivalentMinor => switch (cycle) {
    BillingCycle.monthly => amountMinor,
    BillingCycle.yearly => amountMinor ~/ 12,
    BillingCycle.weekly => amountMinor * 52 ~/ 12,
  };

  /// Whole days from today until this bill falls due.
  ///
  /// Dates only: a bill due later today reads as 0 rather than as a
  /// fraction of a day, whatever o'clock either stamp carries. Negative
  /// once the date has passed.
  int daysUntilDue({DateTime? now}) {
    final today = now?.toLocal() ?? DateTime.now();
    final midnight = DateTime(today.year, today.month, today.day);
    final local = nextDueDate.toLocal();
    final due = DateTime(local.year, local.month, local.day);
    return due.difference(midnight).inDays;
  }

  /// When it falls due again once this payment is made.
  ///
  /// The day is held to the length of the month it lands in. `DateTime`
  /// rolls an out-of-range day forward instead of refusing it, so a bill
  /// due on the 31st of January used to come back as the 3rd of March —
  /// February skipped altogether — and a yearly bill dated 29 February
  /// landed on the 1st of March in every other year.
  DateTime get nextCycleDueDate {
    final due = nextDueDate;
    return switch (cycle) {
      BillingCycle.weekly => due.add(const Duration(days: 7)),
      BillingCycle.monthly => _onDay(due.year, due.month + 1, due.day),
      BillingCycle.yearly => _onDay(due.year + 1, due.month, due.day),
    };
  }

  static DateTime _onDay(int year, int month, int day) {
    // Day 0 of the month after is the last day of the month asked for.
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day < lastDay ? day : lastDay);
  }

  /// What a whole list of bills costs in an average month.
  static int totalMonthlyMinor(Iterable<SubscriptionEntity> subscriptions) {
    var total = 0;
    for (final subscription in subscriptions) {
      total += subscription.monthlyEquivalentMinor;
    }
    return total;
  }

  SubscriptionEntity copyWith({
    String? id,
    String? name,
    int? amountMinor,
    DateTime? nextDueDate,
    BillingCycle? cycle,
    String? category,
  }) {
    return SubscriptionEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      amountMinor: amountMinor ?? this.amountMinor,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      cycle: cycle ?? this.cycle,
      category: category ?? this.category,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amountMinor': amountMinor,
      'nextDueDate': nextDueDate.toIso8601String(),
      'cycle': cycle.name,
      'category': category,
    };
  }

  factory SubscriptionEntity.fromMap(Map<String, dynamic> map, String id) {
    BillingCycle parseCycle(String cycleString) {
      switch (cycleString) {
        case 'weekly':
          return BillingCycle.weekly;
        case 'yearly':
          return BillingCycle.yearly;
        case 'monthly':
        default:
          return BillingCycle.monthly;
      }
    }

    return SubscriptionEntity(
      id: id,
      name: map['name'] ?? 'Unknown',
      amountMinor: map['amountMinor'] != null
          ? Money.fromJson(map['amountMinor'])
          : Money.fromLegacyMajor(map['amount']),
      nextDueDate: map['nextDueDate'] != null
          ? (DateTime.tryParse(map['nextDueDate'].toString()) ?? DateTime.now())
          : DateTime.now(),
      cycle: parseCycle(map['cycle'] ?? 'monthly'),
      category: map['category'] ?? 'Others',
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    amountMinor,
    nextDueDate,
    cycle,
    category,
  ];
}
