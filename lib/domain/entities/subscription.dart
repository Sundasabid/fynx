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
