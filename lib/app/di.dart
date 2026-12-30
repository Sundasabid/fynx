import 'package:get_it/get_it.dart';

import '../core/network/api_client.dart';
import '../core/network/token_store.dart';
import '../core/services/notification_service.dart';
import '../core/services/oem_autostart_settings.dart';
import '../core/services/settings_service.dart';
import '../data/datasources/auth_remote_data_source.dart';
import '../data/datasources/budget_remote_data_source.dart';
import '../data/datasources/category_remote_data_source.dart';
import '../data/datasources/chat_remote_data_source.dart';
import '../data/datasources/copilot_remote_data_source.dart';
import '../data/datasources/credit_score_remote_data_source.dart';
import '../data/datasources/forwarded_sms_remote_data_source.dart';
import '../data/datasources/receipt_image_cache.dart';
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
import '../data/services/sms_approval_service.dart';
import '../data/datasources/voice_remote_data_source.dart';
import '../data/services/voice_extraction_service.dart';
import '../data/services/sms_capture_switch.dart';
import '../data/repositories/api_receipt_repository.dart';
import '../data/repositories/api_subscription_repository.dart';
import '../data/repositories/api_transaction_repository.dart';
import '../data/repositories/api_vault_repository.dart';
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
import '../domain/usecases/chat/apply_ai_action.dart';
import '../domain/usecases/forwarded_sms/delete_forwarded_sms.dart';
import '../domain/usecases/forwarded_sms/save_forwarded_sms.dart';
import '../domain/usecases/receipt/delete_receipt.dart';
import '../domain/usecases/receipt/save_receipt.dart';

/// The app's service locator.
///
/// Read it as `di<TransactionRepository>()`. Registrations are by the
/// *interface*, never a concrete class. That is what let Firestore be swapped
/// for the REST API without a single change above `lib/data/`, and it is what
/// will let the next one happen the same way.
final GetIt di = GetIt.instance;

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
/// [apiBaseUrl] overrides the compiled-in base URL. Only tests pass it; the
/// app reads `--dart-define=FYNX_API_BASE_URL`, and `main` refuses to start
/// without one rather than running with nowhere to send a request.
void registerDependencies({
  required SettingsService settingsService,
  String? apiBaseUrl,
}) {
  if (di.isRegistered<SettingsService>()) return;

  // ---- Services ---------------------------------------------------------
  di.registerSingleton<SettingsService>(settingsService);
  di.registerLazySingleton<NotificationService>(() => NotificationService());
  di.registerLazySingleton<OemAutostartSettings>(
    () => const OemAutostartSettings(),
  );
  // A singleton because it remembers whether the platform listener has
  // already been registered in this process; `another_telephony` offers no
  // way to remove one, and a second would handle every message twice.
  di.registerLazySingleton<SmsCaptureSwitch>(
    () => SmsCaptureSwitch(settings: di<SettingsService>()),
  );

  // ---- The HTTP client --------------------------------------------------
  // One client for the whole app, not one per repository: each would carry
  // its own connection pool and its own auth interceptor, and refreshing a
  // rotating refresh token exactly once only holds while there is a single
  // interceptor holding it.
  di.registerLazySingleton<TokenStore>(() => TokenStore());
  di.registerLazySingleton<ApiClient>(
    () => ApiClient.create(
      tokens: di<TokenStore>(),
      baseUrl: apiBaseUrl,
      // Resolved when it fires, not now: the auth data source needs the
      // client that needs this callback. By the time a refresh is refused,
      // everything is registered. The interceptor has already cleared the
      // tokens; all this does is move the UI.
      onSessionExpired: () async => di<AuthRemoteDataSource>().markSignedOut(),
    ),
  );

  // ---- Data sources -----------------------------------------------------
  di.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSource(
      client: di<ApiClient>(),
      tokens: di<TokenStore>(),
      // Whichever way the session ends, the photos of what this person
      // bought must not be left in memory for the next account to open on
      // the same phone (CLAUDE.md §4).
      onSignedOut: () => di<ReceiptImageCache>().clear(),
    ),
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
  // One cache for every screen that shows a receipt photo. A singleton
  // because that is the whole point: the gallery fetches a thumbnail and the
  // detail screen reuses it.
  di.registerLazySingleton<ReceiptImageCache>(() => ReceiptImageCache());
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
    () => ApiReceiptRepository(
      di<ReceiptRemoteDataSource>(),
      images: di<ReceiptImageCache>(),
    ),
  );
  di.registerLazySingleton<ForwardedSmsRepository>(
    () => ApiForwardedSmsRepository(di<ForwardedSmsRemoteDataSource>()),
  );
  // Carries out the Approve and Delete answers tapped on a capture
  // notification. The tap itself lands in a background isolate that has no
  // session, so it only queues the answer; this applies it (audit M14).
  // Built here rather than in the voice screen's State, which is where it
  // used to be constructed, API client and all (audit H20, CLAUDE.md §2).
  di.registerLazySingleton<VoiceExtractionService>(
    () => VoiceExtractionService(VoiceRemoteDataSource(di<ApiClient>())),
  );
  di.registerLazySingleton<SmsApprovalService>(
    () => SmsApprovalService(
      smsRepository: di<ForwardedSmsRepository>(),
      transactionRepository: di<TransactionRepository>(),
      notifications: di<NotificationService>(),
    ),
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

  // ---- Use cases --------------------------------------------------------
  // Only the ones that genuinely span two repositories. A use case that
  // would just forward to one repository is not written at all
  // (CLAUDE.md §2C).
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
  // Three repositories: the four changes the assistant can propose touch
  // transactions, budgets and the profile. Deciding which write each one
  // needs is business logic, so it is not the chat bloc's (audit C2).
  di.registerLazySingleton<ApplyAiAction>(
    () => ApplyAiAction(
      transactions: di<TransactionRepository>(),
      budgets: di<BudgetRepository>(),
      auth: di<AuthRepository>(),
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
