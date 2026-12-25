// Audit reference: AUDIT_REPORT.md — dependency injection.
//
// The data layer used to be constructed inside a widget's build(), which
// runs again on every rebuild. These tests pin down what the service locator
// replaced it with: one registration per dependency, keyed by the
// *interface*. That indirection is what let Firestore be swapped for the
// REST API without a change above lib/data, and these tests are what would
// notice a repository added to the app and never wired — a missing
// registration fails here rather than crashing on a screen nobody opened
// during review.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/app/di.dart';
import 'package:penny/core/network/api_client.dart';
import 'package:penny/core/network/token_store.dart';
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
    registerDependencies(
      settingsService: settings,
      // Given explicitly so the test does not depend on how the test runner
      // was invoked. In the app it comes from --dart-define, and `main`
      // refuses to start without one.
      apiBaseUrl: 'https://api.test/api/v1',
    );
  });

  tearDown(resetDependencies);

  test('every repository the app needs resolves, not merely registers', () {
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

  test('what the app is handed is the API implementation', () {
    expect(di<AuthRepository>(), isA<ApiAuthRepository>());
    expect(di<TransactionRepository>(), isA<ApiTransactionRepository>());
    expect(di<ChatRepository>(), isA<ApiChatRepository>());
  });

  test('the use cases that span two repositories resolve', () {
    expect(di<SaveReceipt>(), isNotNull);
    expect(di<DeleteReceiptUseCase>(), isNotNull);
    expect(di<SaveForwardedSms>(), isNotNull);
    expect(di<DeleteForwardedSmsUseCase>(), isNotNull);
  });

  test('one HTTP client and one token store serve the whole app', () {
    // Not one Dio per repository: each would carry its own connection pool
    // and its own auth interceptor, and refreshing a rotating refresh token
    // exactly once only holds while there is a single interceptor holding
    // it. The token store is shared for the same reason — two would each
    // cache their own idea of the current access token.
    expect(identical(di<ApiClient>(), di<ApiClient>()), isTrue);
    expect(identical(di<TokenStore>(), di<TokenStore>()), isTrue);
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

  test('a reset closes the streams and leaves nothing behind', () async {
    // Build the two data sources that own a StreamController.
    di<AuthRepository>();
    di<CategoryRepository>();

    await resetDependencies();

    expect(di.isRegistered<TransactionRepository>(), isFalse);
    // setUp/tearDown pairing: put it back so tearDown has something to clear.
    registerDependencies(
      settingsService: settings,
      apiBaseUrl: 'https://api.test/api/v1',
    );
  });
}
