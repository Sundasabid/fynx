// Audit C5: a transaction and its budget's `spent` used to be two separate
// writes issued one after the other from a use case. If the second one
// failed — offline, rules, a dropped connection — the ledger and the budget
// disagreed, and nothing in the app ever reconciled them. They are now one
// atomic Firestore batch inside the repository; these tests pin that down.
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/money/money.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/data/repositories/firestore_transaction_repository.dart';
import 'package:penny/domain/entities/transaction.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

void main() {
  const uid = 'user_1';
  late FakeFirebaseFirestore firestore;
  late _MockFirebaseAuth auth;
  late FirestoreTransactionRepository repo;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    auth = _MockFirebaseAuth();
    final user = _MockUser();
    when(() => user.uid).thenReturn(uid);
    when(() => auth.currentUser).thenReturn(user);
    repo = FirestoreTransactionRepository(
      firestore: firestore,
      firebaseAuth: auth,
    );
  });

  /// [spent] and the limit are written in major units, as a figure from
  /// the UI would be; the repository stores and increments minor ones.
  Future<void> giveBudget({
    String category = 'Groceries',
    num spent = 0,
  }) => firestore
      .collection('users')
      .doc(uid)
      .collection('budgets')
      .doc('budget_1')
      .set({
        'category': category,
        'limitMinor': Money.fromMajor(10000),
        'spentMinor': Money.fromMajor(spent),
        'period': 'Monthly',
      });

  Future<int> spentNowMinor() async {
    final doc = await firestore
        .collection('users')
        .doc(uid)
        .collection('budgets')
        .doc('budget_1')
        .get();
    return Money.fromJson(doc.data()!['spentMinor']);
  }

  Future<bool> transactionExists(String id) async {
    final doc = await firestore
        .collection('users')
        .doc(uid)
        .collection('transactions')
        .doc(id)
        .get();
    return doc.exists;
  }

  final expense = TransactionEntity.manualExpense(
    id: 'tx_1',
    merchant: 'Corner Store',
    amountMinor: Money.fromMajor(500),
    category: 'Groceries',
    dateTime: DateTime(2026, 12, 1),
    paymentMethod: 'Cash',
  );

  test('an expense writes the transaction and the budget together', () async {
    await giveBudget(spent: 1500);

    expect(await repo.addTransaction(expense), isA<Ok<void>>());

    expect(await transactionExists('tx_1'), isTrue);
    expect(await spentNowMinor(), Money.fromMajor(2000));
  });

  test('deleting it gives the amount back to the same budget', () async {
    await giveBudget(spent: 1500);
    await repo.addTransaction(expense);

    expect(
      await repo.deleteTransaction(
        transactionId: expense.id,
        category: expense.category,
        budgetImpactMinor: expense.budgetImpactMinor,
      ),
      isA<Ok<void>>(),
    );

    expect(await transactionExists('tx_1'), isFalse);
    expect(await spentNowMinor(), Money.fromMajor(1500));
  });

  test('income is recorded but never counted against a budget', () async {
    await giveBudget(category: 'Salary', spent: 0);

    final income = TransactionEntity.manualIncome(
      id: 'tx_income',
      merchant: 'Employer',
      amountMinor: Money.fromMajor(90000),
      category: 'Salary',
      dateTime: DateTime(2026, 12, 1),
      paymentMethod: 'Bank',
    );
    expect(income.budgetImpactMinor, 0);

    expect(await repo.addTransaction(income), isA<Ok<void>>());

    expect(await transactionExists('tx_income'), isTrue);
    expect(await spentNowMinor(), 0);
  });

  test('a category with no budget still records the transaction', () async {
    // No budget document at all: a normal case, not an error.
    expect(await repo.addTransaction(expense), isA<Ok<void>>());
    expect(await transactionExists('tx_1'), isTrue);
  });

  test('a signed-out user writes nothing at all (audit M6)', () async {
    when(() => auth.currentUser).thenReturn(null);
    await giveBudget(spent: 1500);

    final result = await repo.addTransaction(expense);

    expect(result, isA<Err<void>>());
    expect((result as Err<void>).failure, isA<UnauthorizedFailure>());
    expect(await transactionExists('tx_1'), isFalse);
    expect(await spentNowMinor(), Money.fromMajor(1500));
  });
}
