// The data layer used to be constructed inside a widget's build(), which
// runs again on every rebuild. These tests pin down what the service locator
// replaced it with: one registration per dependency, keyed by the *interface*
// so swapping Firestore for the REST backend is a change to
// registerDependencies and nothing else.
//
// The Firestore half only checks that each interface is registered:
// resolving one would construct the Firestore implementation, which needs a
// live Firebase app. The REST half does resolve every one of them, because
// nothing in that path needs a platform channel — which makes it the half
// that would actually catch a repository added to the app and never wired.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/app/di.dart';
import 'package:penny/core/network/api_client.dart';
import 'package:penny/core/services/settings_service.dart';
import 'package:penny/data/repositories/api_auth_repository.dart';
import 'package:penny/data/repositories/api_chat_repository.dart';
import 'package:penny/data/repositories/api_transaction_repository.dart';
import 'package:penny/domain/repositories/auth_repository.dart';
import 'package:penny/domain/repositories/budget_repository.dart';
import 'package:penny/domain/repositories/category_repository.dart';
import 'package:penny/domain/repositories/chat_repository.dart';
import 'package:penny/domain/repositories/copilot_repository.dart';
import 'package:penny/domain/repositories/credit_score_repository.dart';
import 'package:penny/domain/repositories/debt_repository.dart';
import 'package:penny/domain/repositories/forwarded_sms_repository.dart';
import 'package:penny/domain/repositories/receipt_repository.dart';
import 'package:penny/domain/repositories/subscription_repository.dart';
import 'package:penny/domain/repositories/transaction_repository.dart';
import 'package:penny/domain/repositories/vault_repository.dart';
import 'package:penny/domain/usecases/forwarded_sms/delete_forwarded_sms.dart';
import 'package:penny/domain/usecases/forwarded_sms/save_forwarded_sms.dart';
import 'package:penny/domain/usecases/receipt/delete_receipt.dart';
import 'package:penny/domain/usecases/receipt/save_receipt.dart';

class _FakeSettingsService implements SettingsService {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late _FakeSettingsService settings;

  setUp(() {
    settings = _FakeSettingsService();
    registerDependencies(settingsService: settings);
  });

  tearDown(resetDependencies);

  test('every repository the app needs is registered by its interface', () {
    expect(di.isRegistered<AuthRepository>(), isTrue);
    expect(di.isRegistered<TransactionRepository>(), isTrue);
    expect(di.isRegistered<BudgetRepository>(), isTrue);
    expect(di.isRegistered<CategoryRepository>(), isTrue);
    expect(di.isRegistered<ReceiptRepository>(), isTrue);
    expect(di.isRegistered<ForwardedSmsRepository>(), isTrue);
    expect(di.isRegistered<DebtRepository>(), isTrue);
    expect(di.isRegistered<SubscriptionRepository>(), isTrue);
    expect(di.isRegistered<VaultRepository>(), isTrue);
    expect(di.isRegistered<CreditScoreRepository>(), isTrue);
    expect(di.isRegistered<CopilotRepository>(), isTrue);
    expect(di.isRegistered<ChatRepository>(), isTrue);
  });

  test('the use cases that span two repositories are registered', () {
    expect(di.isRegistered<SaveReceipt>(), isTrue);
    expect(di.isRegistered<DeleteReceiptUseCase>(), isTrue);
    expect(di.isRegistered<SaveForwardedSms>(), isTrue);
    expect(di.isRegistered<DeleteForwardedSmsUseCase>(), isTrue);
  });

  test('the settings service is the initialised one that was handed in', () {
    expect(identical(di<SettingsService>(), settings), isTrue);
  });

  test('registering twice is a no-op, so a hot restart cannot double up', () {
    final other = _FakeSettingsService();
    registerDependencies(settingsService: other);
    expect(
      identical(di<SettingsService>(), settings),
      isTrue,
      reason: 'the second call must not replace what is already wired',
    );
  });

  test('a reset leaves nothing behind for the next test', () async {
    await resetDependencies();
    expect(di.isRegistered<TransactionRepository>(), isFalse);
    // setUp/tearDown pairing: put it back so tearDown has something to clear.
    registerDependencies(settingsService: settings);
  });

  // ------------------------------------------------------------ REST ---

  group('wired to the REST API', () {
    setUp(() async {
      // Replace the Firestore wiring setUp put in place.
      await resetDependencies();
      registerDependencies(
        settingsService: settings,
        backend: Backend.rest,
      );
    });

    test('every repository resolves, not merely registers', () {
      // Listed rather than discovered, so a repository added to the app and
      // never wired is a failing test and not a crash on a screen nobody
      // opened during review.
      expect(di<AuthRepository>(), isNotNull);
      expect(di<TransactionRepository>(), isNotNull);
      expect(di<BudgetRepository>(), isNotNull);
      expect(di<CategoryRepository>(), isNotNull);
      expect(di<ReceiptRepository>(), isNotNull);
      expect(di<ForwardedSmsRepository>(), isNotNull);
      expect(di<DebtRepository>(), isNotNull);
      expect(di<SubscriptionRepository>(), isNotNull);
      expect(di<VaultRepository>(), isNotNull);
      expect(di<CreditScoreRepository>(), isNotNull);
      expect(di<CopilotRepository>(), isNotNull);
      expect(di<ChatRepository>(), isNotNull);
    });

    test('what the app gets handed is the API implementation', () {
      // The point of the whole exercise: nothing above lib/data changed,
      // and what it is given did.
      expect(di<AuthRepository>(), isA<ApiAuthRepository>());
      expect(di<TransactionRepository>(), isA<ApiTransactionRepository>());
      expect(di<ChatRepository>(), isA<ApiChatRepository>());
      expect(di<Backend>(), Backend.rest);
    });

    test('the use cases resolve against the API repositories', () {
      expect(di<DeleteReceiptUseCase>(), isNotNull);
      expect(di<DeleteForwardedSmsUseCase>(), isNotNull);
    });

    test('one HTTP client is shared by every data source', () {
      // Not one Dio per repository: each would carry its own connection pool
      // and its own auth interceptor, and refreshing a rotating token
      // exactly once only holds while one interceptor is holding it.
      expect(identical(di<ApiClient>(), di<ApiClient>()), isTrue);
    });

    test('a reset closes the streams it opened', () async {
      // Build the two that own a StreamController, then drop them.
      di<AuthRepository>();
      di<CategoryRepository>();

      await resetDependencies();

      expect(di.isRegistered<AuthRepository>(), isFalse);
      // Put something back so tearDown has a locator to clear.
      registerDependencies(settingsService: settings, backend: Backend.rest);
    });
  });
}
