import 'package:get_it/get_it.dart';

import '../core/network/api_client.dart';
import '../core/network/api_config.dart';
import '../core/network/token_store.dart';
import '../core/services/notification_service.dart';
import '../core/services/settings_service.dart';
import '../core/utils/app_logger.dart';
import '../data/datasources/auth_remote_data_source.dart';
import '../data/datasources/budget_remote_data_source.dart';
import '../data/datasources/category_remote_data_source.dart';
import '../data/datasources/chat_remote_data_source.dart';
import '../data/datasources/copilot_remote_data_source.dart';
import '../data/datasources/credit_score_remote_data_source.dart';
import '../data/datasources/forwarded_sms_remote_data_source.dart';
import '../data/datasources/receipt_remote_data_source.dart';
import '../data/datasources/transaction_remote_data_source.dart';
import '../data/repositories/api_auth_repository.dart';
import '../data/repositories/api_budget_repository.dart';
import '../data/repositories/api_category_repository.dart';
import '../data/repositories/api_chat_repository.dart';
import '../data/repositories/api_copilot_repository.dart';
import '../data/repositories/api_credit_score_repository.dart';
import '../data/repositories/api_debt_repository.dart';
import '../data/repositories/api_forwarded_sms_repository.dart';
import '../data/repositories/api_receipt_repository.dart';
import '../data/repositories/api_subscription_repository.dart';
import '../data/repositories/api_transaction_repository.dart';
import '../data/repositories/api_vault_repository.dart';
import '../data/repositories/auth_repository_impl.dart';
import '../data/repositories/chat_repository_impl.dart';
import '../data/repositories/firestore_budget_repository.dart';
import '../data/repositories/firestore_category_repository.dart';
import '../data/repositories/firestore_copilot_repository.dart';
import '../data/repositories/firestore_credit_score_repository.dart';
import '../data/repositories/firestore_debt_repository.dart';
import '../data/repositories/firestore_subscription_repository.dart';
import '../data/repositories/firestore_transaction_repository.dart';
import '../data/repositories/firestore_vault_repository.dart';
import '../data/repositories/forwarded_sms_repository_impl.dart';
import '../data/repositories/receipt_repository_impl.dart';
import '../data/services/gemini_receipt_processor.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/budget_repository.dart';
import '../domain/repositories/category_repository.dart';
import '../domain/repositories/chat_repository.dart';
import '../domain/repositories/copilot_repository.dart';
import '../domain/repositories/credit_score_repository.dart';
import '../domain/repositories/debt_repository.dart';
import '../domain/repositories/forwarded_sms_repository.dart';
import '../domain/repositories/receipt_repository.dart';
import '../domain/repositories/subscription_repository.dart';
import '../domain/repositories/transaction_repository.dart';
import '../domain/repositories/vault_repository.dart';
import '../domain/usecases/forwarded_sms/delete_forwarded_sms.dart';
import '../domain/usecases/forwarded_sms/save_forwarded_sms.dart';
import '../domain/usecases/receipt/delete_receipt.dart';
import '../domain/usecases/receipt/save_receipt.dart';

/// The app's service locator.
///
/// Read it as `di<TransactionRepository>()`. Registrations are by the
/// *interface*, never a concrete class, which is what makes the two backends
/// below interchangeable: nothing above `lib/data/` can tell which one it is
/// talking to, and nothing above it had to change when the second arrived.
final GetIt di = GetIt.instance;

/// Which backend the app is wired to.
enum Backend {
  /// Firebase Auth plus Firestore. The original, on its way out.
  firestore,

  /// The NestJS REST API described in BACKEND_CONTRACT.md.
  rest,
}

/// Wires every repository, service and use case, once, at startup.
///
/// They used to be constructed inside a widget's `build()`, which runs again
/// on every rebuild and gave the widget tree the job of knowing how the data
/// layer is assembled (CLAUDE.md §2). `registerLazySingleton` also means an
/// object is only built if something actually asks for it.
///
/// [settingsService] is passed in because it must be initialised (it reads
/// shared preferences) before the app starts.
///
/// [backend] defaults to whichever one the build is configured for: a build
/// given `--dart-define=FYNX_API_BASE_URL=…` talks to the REST API, and one
/// without it stays on Firestore. Defaulting on the presence of the URL,
/// rather than on a separate flag, removes the state where the app is set to
/// REST with nowhere to send a request.
void registerDependencies({
  required SettingsService settingsService,
  Backend? backend,
}) {
  if (di.isRegistered<SettingsService>()) return;

  final target =
      backend ?? (ApiConfig.isConfigured ? Backend.rest : Backend.firestore);

  // ---- Services ---------------------------------------------------------
  di.registerSingleton<SettingsService>(settingsService);
  di.registerSingleton<Backend>(target);
  di.registerLazySingleton<NotificationService>(() => NotificationService());

  switch (target) {
    case Backend.rest:
      _registerRestBackend();
    case Backend.firestore:
      _registerFirestoreBackend();
  }

  _registerUseCases();

  AppLogger.debug('di', 'backend: ${target.name}');
}

/// The REST API.
void _registerRestBackend() {
  di.registerLazySingleton<TokenStore>(() => TokenStore());

  di.registerLazySingleton<ApiClient>(
    () => ApiClient.create(
      tokens: di<TokenStore>(),
      // Looked up when it fires, not now: the auth data source needs the
      // client that needs this callback. By the time a refresh is refused,
      // everything is registered. The interceptor has already cleared the
      // tokens; all this does is move the UI.
      onSessionExpired: () async => di<AuthRemoteDataSource>().markSignedOut(),
    ),
  );

  // ---- Data sources -----------------------------------------------------
  di.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSource(client: di<ApiClient>(), tokens: di<TokenStore>()),
  );
  di.registerLazySingleton<TransactionRemoteDataSource>(
    () => TransactionRemoteDataSource(di<ApiClient>()),
  );
  di.registerLazySingleton<BudgetRemoteDataSource>(
    () => BudgetRemoteDataSource(di<ApiClient>()),
  );
  di.registerLazySingleton<CategoryRemoteDataSource>(
    () => CategoryRemoteDataSource(di<ApiClient>()),
  );
  di.registerLazySingleton<ReceiptRemoteDataSource>(
    () => ReceiptRemoteDataSource(di<ApiClient>()),
  );
  di.registerLazySingleton<ForwardedSmsRemoteDataSource>(
    () => ForwardedSmsRemoteDataSource(di<ApiClient>()),
  );
  di.registerLazySingleton<CopilotRemoteDataSource>(
    () => CopilotRemoteDataSource(di<ApiClient>()),
  );
  di.registerLazySingleton<CreditScoreRemoteDataSource>(
    () => CreditScoreRemoteDataSource(di<ApiClient>()),
  );
  di.registerLazySingleton<ChatRemoteDataSource>(
    () => ChatRemoteDataSource(di<ApiClient>()),
  );

  // ---- Repositories -----------------------------------------------------
  di.registerLazySingleton<AuthRepository>(
    () => ApiAuthRepository(di<AuthRemoteDataSource>()),
  );
  di.registerLazySingleton<TransactionRepository>(
    () => ApiTransactionRepository(di<TransactionRemoteDataSource>()),
  );
  di.registerLazySingleton<BudgetRepository>(
    () => ApiBudgetRepository(di<BudgetRemoteDataSource>()),
  );
  di.registerLazySingleton<CategoryRepository>(
    () => ApiCategoryRepository(di<CategoryRemoteDataSource>()),
  );
  di.registerLazySingleton<ReceiptRepository>(
    () => ApiReceiptRepository(di<ReceiptRemoteDataSource>()),
  );
  di.registerLazySingleton<ForwardedSmsRepository>(
    () => ApiForwardedSmsRepository(di<ForwardedSmsRemoteDataSource>()),
  );
  di.registerLazySingleton<DebtRepository>(
    () => ApiDebtRepository(di<ApiClient>()),
  );
  di.registerLazySingleton<SubscriptionRepository>(
    () => ApiSubscriptionRepository(di<ApiClient>()),
  );
  di.registerLazySingleton<VaultRepository>(
    () => ApiVaultRepository(di<ApiClient>()),
  );
  di.registerLazySingleton<CreditScoreRepository>(
    () => ApiCreditScoreRepository(di<CreditScoreRemoteDataSource>()),
  );
  di.registerLazySingleton<CopilotRepository>(
    () => ApiCopilotRepository(di<CopilotRemoteDataSource>()),
  );
  di.registerLazySingleton<ChatRepository>(
    // No other repositories injected: the server builds the AI's financial
    // context itself, so this one does not read the ledger to write a
    // prompt (audit H12).
    () => ApiChatRepository(di<ChatRemoteDataSource>()),
  );
}

/// Firebase Auth and Firestore. Goes when the REST backend is live.
void _registerFirestoreBackend() {
  di.registerLazySingleton<GeminiReceiptProcessor>(
    () => GeminiReceiptProcessor(),
  );

  di.registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl());
  di.registerLazySingleton<TransactionRepository>(
    () => FirestoreTransactionRepository(),
  );
  di.registerLazySingleton<BudgetRepository>(() => FirestoreBudgetRepository());
  di.registerLazySingleton<CategoryRepository>(
    () => FirestoreCategoryRepository(),
  );
  di.registerLazySingleton<ReceiptRepository>(
    () => ReceiptRepositoryImpl(aiProcessor: di<GeminiReceiptProcessor>()),
  );
  di.registerLazySingleton<ForwardedSmsRepository>(
    () => ForwardedSmsRepositoryImpl(),
  );
  di.registerLazySingleton<DebtRepository>(() => FirestoreDebtRepository());
  di.registerLazySingleton<SubscriptionRepository>(
    () => FirestoreSubscriptionRepository(),
  );
  di.registerLazySingleton<VaultRepository>(() => FirestoreVaultRepository());
  di.registerLazySingleton<CreditScoreRepository>(
    () => FirestoreCreditScoreRepository(),
  );
  di.registerLazySingleton<CopilotRepository>(
    () => FirestoreCopilotRepository(),
  );
  di.registerLazySingleton<ChatRepository>(
    () => ChatRepositoryImpl(
      budgetRepository: di<BudgetRepository>(),
      authRepository: di<AuthRepository>(),
      transactionRepository: di<TransactionRepository>(),
    ),
  );
}

/// Only the use cases that genuinely span two repositories. One that would
/// just forward to a single repository is not written at all (CLAUDE.md §2C).
void _registerUseCases() {
  di.registerLazySingleton<SaveReceipt>(
    () => SaveReceipt(di<ReceiptRepository>()),
  );
  di.registerLazySingleton<DeleteReceiptUseCase>(
    () => DeleteReceiptUseCase(
      receiptRepository: di<ReceiptRepository>(),
      transactionRepository: di<TransactionRepository>(),
    ),
  );
  di.registerLazySingleton<SaveForwardedSms>(
    () => SaveForwardedSms(di<ForwardedSmsRepository>()),
  );
  di.registerLazySingleton<DeleteForwardedSmsUseCase>(
    () => DeleteForwardedSmsUseCase(
      forwardedSmsRepository: di<ForwardedSmsRepository>(),
      transactionRepository: di<TransactionRepository>(),
    ),
  );
}

/// Drops every registration. For tests, so one test's fakes cannot leak
/// into the next.
///
/// The two data sources that own a stream are closed first: `di.reset()`
/// would drop the references and leave their controllers open, which is a
/// leak per test and, in the app, a controller outliving the app
/// (never-ignore rule 12).
Future<void> resetDependencies() async {
  if (di.isRegistered<AuthRemoteDataSource>()) {
    await di<AuthRemoteDataSource>().dispose();
  }
  if (di.isRegistered<CategoryRemoteDataSource>()) {
    await di<CategoryRemoteDataSource>().dispose();
  }
  await di.reset();
}
