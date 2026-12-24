import 'package:get_it/get_it.dart';

import '../core/services/notification_service.dart';
import '../core/services/settings_service.dart';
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
/// *interface*, never the Firestore class, so replacing Firestore with the
/// REST backend is a change to [registerDependencies] and nothing else.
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
void registerDependencies({required SettingsService settingsService}) {
  if (di.isRegistered<SettingsService>()) return;

  // ---- Services ---------------------------------------------------------
  di.registerSingleton<SettingsService>(settingsService);
  di.registerLazySingleton<NotificationService>(() => NotificationService());
  di.registerLazySingleton<GeminiReceiptProcessor>(
    () => GeminiReceiptProcessor(),
  );

  // ---- Repositories -----------------------------------------------------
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
}

/// Drops every registration. For tests, so one test's fakes cannot leak
/// into the next.
Future<void> resetDependencies() => di.reset();
