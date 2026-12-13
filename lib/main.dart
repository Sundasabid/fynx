// lib/main.dart
import 'package:another_telephony/telephony.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'; // For kIsWeb
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'data/repositories/auth_repository_impl.dart';
import 'data/repositories/receipt_repository_impl.dart';
import 'domain/entities/transaction.dart';
import 'domain/repositories/transaction_repository.dart';
import 'domain/repositories/auth_repository.dart';
import 'domain/repositories/receipt_repository.dart';
import 'domain/usecases/transaction/add_transaction.dart';
import 'domain/usecases/transaction/get_transactions.dart';
import 'domain/usecases/transaction/delete_transaction.dart';
import 'domain/usecases/receipt/get_receipts.dart';
import 'domain/usecases/receipt/save_receipt.dart';
import 'domain/usecases/receipt/delete_receipt.dart';
import 'presentation/bloc/receipt/receipt_bloc.dart';
import 'presentation/bloc/receipt/receipt_event.dart';
import 'data/repositories/firestore_transaction_repository.dart';
import 'presentation/bloc/transaction_bloc.dart';
import 'presentation/bloc/transaction_event.dart';
import 'presentation/bloc/auth/auth_bloc.dart';
import 'presentation/bloc/auth/auth_state.dart';
import 'presentation/pages/auth/login_page.dart';
import 'presentation/pages/onboarding/onboarding_page.dart';
import 'presentation/pages/splash/app_splash_screen.dart';
import 'data/repositories/firestore_copilot_repository.dart';
import 'domain/repositories/copilot_repository.dart';
import 'app_shell.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Added for debug check
import 'firebase_options.dart'; // Uncomment if ensuring generated options

// repositories
import 'data/repositories/firestore_budget_repository.dart';
import 'presentation/bloc/budget/budget_bloc.dart';
import 'presentation/bloc/budget/budget_event.dart';

// Theme
import 'config/themes/app_theme.dart';
import 'presentation/bloc/theme/theme_bloc.dart';
import 'presentation/bloc/theme/theme_event.dart';
import 'presentation/bloc/theme/theme_state.dart';

// Category
import 'data/repositories/firestore_category_repository.dart';
import 'presentation/bloc/category/category_bloc.dart';
import 'presentation/bloc/category/category_event.dart';

// Chat
import 'data/repositories/chat_repository_impl.dart';
import 'domain/repositories/chat_repository.dart';
import 'presentation/bloc/chat/chat_bloc.dart';

// Insights
import 'presentation/bloc/insight/insight_bloc.dart';

// Co-Pilot
import 'presentation/bloc/copilot/copilot_bloc.dart';

// Debts
import 'data/repositories/firestore_debt_repository.dart';
import 'domain/repositories/debt_repository.dart';
import 'presentation/bloc/debt/debt_bloc.dart';
import 'presentation/bloc/debt/debt_event.dart';
import 'data/services/gemini_receipt_processor.dart';

// Vaults
import 'data/repositories/firestore_vault_repository.dart';
import 'domain/repositories/vault_repository.dart';
import 'presentation/bloc/vault/vault_bloc.dart';
import 'presentation/bloc/vault/vault_event.dart';

// Credit Score
import 'data/repositories/firestore_credit_score_repository.dart';
import 'domain/repositories/credit_score_repository.dart';
import 'presentation/bloc/credit_score/credit_score_bloc.dart';

// Subscriptions
import 'data/repositories/firestore_subscription_repository.dart';
import 'domain/repositories/subscription_repository.dart';
import 'presentation/bloc/subscription/subscription_bloc.dart';
import 'presentation/bloc/subscription/subscription_event.dart';
import 'core/error/error_reporting.dart';
import 'core/services/notification_service.dart';
import 'core/services/settings_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'data/services/sms_auto_capture_service.dart';
import 'data/services/voice_extraction_service.dart';

// Forwarded SMS (manual)
import 'data/repositories/forwarded_sms_repository_impl.dart';
import 'domain/repositories/forwarded_sms_repository.dart';
import 'domain/usecases/forwarded_sms/get_forwarded_sms.dart';
import 'domain/usecases/forwarded_sms/save_forwarded_sms.dart';
import 'domain/usecases/forwarded_sms/delete_forwarded_sms.dart';
import 'presentation/bloc/forwarded_sms/forwarded_sms_bloc.dart';
import 'presentation/pages/sms/add_sms_transaction_page.dart';

// Global Navigator Key for 'Clean Escape' Logout
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Entry point. All real startup work lives in [_startFynx], which runs
/// inside the guarded zone [ErrorReporting.bootstrap] sets up — see
/// lib/core/error/error_reporting.dart (audit C3). Keeping this function a
/// one-liner is deliberate: anything above the guard is unprotected.
void main() => ErrorReporting.bootstrap(_startFynx);

Future<void> _startFynx() async {
  // The binding is already initialised by bootstrap(), inside this same
  // zone. This call is idempotent and kept only so _startFynx is safe to
  // call directly from a test.
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");

  // Initialize Preferences & Session Storage
  final settingsService = SettingsService();
  await settingsService.init();

  await NotificationService().init();

  // Debug: Print current platform status
  debugPrint("Fynx App Starting...");
  debugPrint("kIsWeb: $kIsWeb");

  try {
    // Check if Firebase is already initialized (Hot Restart handling)
    if (Firebase.apps.isNotEmpty) {
      debugPrint("Firebase already initialized. Using existing app.");
    } else {
      debugPrint("Initializing Firebase for ${kIsWeb ? 'Web' : 'Mobile'}...");
      if (kIsWeb) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      } else {
        await Firebase.initializeApp(); // Reads natively from google-services.json
      }
      debugPrint("Firebase Initialized!");
    }

    // VERIFY: Try to access auth instance immediately
    final auth = FirebaseAuth.instance;
    debugPrint("Auth Verified: App Name = ${auth.app.name}");

    // App Check attests that requests to Firestore/Functions come from this
    // actual app build, not a scripted client replaying its API key/config —
    // defense-in-depth alongside the Firestore rules and the Gemini proxy's
    // own auth check. Debug builds use the debug provider (prints a token to
    // the console on first run — register that token in the Firebase Console
    // under App Check > Apps > Manage debug tokens). Release builds need
    // Play Integrity (Android) enabled in Google Cloud Console and App
    // Attest (iOS) enabled for this app in the Firebase Console before this
    // actually starts enforcing anything — until then it activates but every
    // request is treated as unverified rather than rejected.
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
    } catch (e) {
      // Never block app startup on App Check — it's defense-in-depth, not a
      // hard requirement, and web/desktop dev builds without a reCAPTCHA key
      // configured will land here.
      debugPrint("App Check activation skipped: $e");
    }

    // Make the web session-persistence policy explicit rather than relying
    // on the SDK default. LOCAL keeps a signed-in session across browser
    // restarts (same UX as the default); revisit to SESSION (or a
    // user-facing "remember me" toggle) if this build targets shared/public
    // computers. Native mobile persistence is handled by the OS
    // keychain/keystore and needs no equivalent call.
    if (kIsWeb) {
      await auth.setPersistence(Persistence.LOCAL);
    }
  } catch (e) {
    debugPrint("Firebase Initialization Error: $e");
    runApp(InitializationErrorApp(error: e.toString()));
    return;
  }

  await _initSupabaseIfConfigured();

  final authRepository = AuthRepositoryImpl();

  runApp(
    FynxTestApp(
      authRepository: authRepository,
      settingsService: settingsService,
    ),
  );

  _initShareIntentListener();
  _initSmsAutoCaptureIfEnabled(settingsService);
}

/// Voice-transaction feature backend. Only initializes if SUPABASE_URL/
/// SUPABASE_ANON_KEY are set in .env, so the rest of the app keeps working
/// unchanged for anyone who hasn't set up a Supabase project yet — the Voice
/// entry screen just shows a "not configured" message in that case (see
/// VoiceExtractionService.isConfigured).
Future<void> _initSupabaseIfConfigured() async {
  final url = dotenv.env['SUPABASE_URL'] ?? '';
  final anonKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';
  if (url.isEmpty || anonKey.isEmpty) {
    debugPrint("Supabase not configured — Voice entry will be unavailable.");
    return;
  }
  try {
    await Supabase.initialize(url: url, publishableKey: anonKey);
    VoiceExtractionService.isConfigured = true;
    debugPrint("Supabase Initialized!");
  } catch (e) {
    debugPrint("Supabase Initialization Error (voice feature will be unavailable): $e");
  }
}

/// Listens for text shared from other apps (e.g. "Share" on a bank SMS in
/// the Messages app) and routes it to the manual "Add via SMS" screen.
/// This never touches SMS inbox/permissions directly — the user explicitly
/// shares one message at a time via the OS share sheet.
void _initShareIntentListener() {
  void handleShared(List<SharedMediaFile> files) {
    // Require an authenticated user before routing a shared message into the
    // app — otherwise this screen (and the paid AI parsing call it triggers)
    // is reachable straight from the OS share sheet without ever logging in.
    if (FirebaseAuth.instance.currentUser == null) return;

    String? sharedText;
    for (final file in files) {
      if (file.type == SharedMediaType.text || file.type == SharedMediaType.url) {
        sharedText = file.path;
        break;
      }
    }
    if (sharedText == null || sharedText.isEmpty) return;

    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => AddSmsTransactionPage(prefillText: sharedText),
      ),
    );
  }

  // While the app is already running.
  ReceiveSharingIntent.instance.getMediaStream().listen(
    handleShared,
    onError: (err) => debugPrint("Share intent stream error: $err"),
  );

  // App was launched (cold start) via a share action.
  ReceiveSharingIntent.instance.getInitialMedia().then((files) {
    handleShared(files);
    ReceiveSharingIntent.instance.reset();
  });
}

/// Re-registers the background SMS listener on every cold start if the
/// user previously turned on the Settings toggle — the listener
/// registration itself doesn't survive a process restart, only the user's
/// preference (persisted via SettingsService) does. Also drains any SMS
/// that failed to parse earlier (e.g. no network at the time) now that the
/// app has a fresh connectivity opportunity.
void _initSmsAutoCaptureIfEnabled(SettingsService settingsService) {
  if (!settingsService.isSmsAutoCaptureEnabled()) return;

  Telephony.instance.listenIncomingSms(
    onNewMessage: (message) =>
        SmsAutoCaptureService.handleIncomingSms(message.address, message.body),
    onBackgroundMessage: smsBackgroundMessageHandler,
  );
  SmsAutoCaptureService.drainPendingQueue();
}

class InitializationErrorApp extends StatelessWidget {
  final Object error;
  const InitializationErrorApp({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              "Initialization Error:\n$error",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, color: Colors.red),
            ),
          ),
        ),
      ),
    );
  }
}

/// ------------------------------------------------------------
/// TEST-ONLY In-Memory Transaction Repository
/// (manual + receipt transactions will both be stored here)
/// ------------------------------------------------------------
class InMemoryTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> _store = [];

  @override
  Future<void> addTransaction(TransactionEntity tx) async {
    _store.add(tx);
  }

  @override
  Future<List<TransactionEntity>> getTransactions() async {
    final list = List<TransactionEntity>.from(_store);
    list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return list;
  }

  @override
  Future<void> deleteTransaction(String id) async {
    _store.removeWhere((tx) => tx.id == id);
  }
}

class FynxTestApp extends StatelessWidget {
  final AuthRepository authRepository;
  final SettingsService settingsService;

  const FynxTestApp({
    super.key,
    required this.authRepository,
    required this.settingsService,
  });

  @override
  Widget build(BuildContext context) {
    // Repositories
    final txRepo = FirestoreTransactionRepository();
    final budgetRepo = FirestoreBudgetRepository();
    final aiProcessor = GeminiReceiptProcessor();
    final receiptRepo = ReceiptRepositoryImpl(aiProcessor: aiProcessor);
    final debtRepo = FirestoreDebtRepository();
    final subscriptionRepo = FirestoreSubscriptionRepository();
    final vaultRepo = FirestoreVaultRepository();
    final creditScoreRepo = FirestoreCreditScoreRepository();

    // Transaction usecases
    final addTx = AddTransactionUseCase(txRepo, budgetRepo);
    final getTx = GetTransactionsUseCase(txRepo);
    final deleteTx = DeleteTransactionUseCase(txRepo, budgetRepo);

    // Receipt usecases
    final getReceipts = GetReceipts(receiptRepo);
    final saveReceipt = SaveReceipt(receiptRepo);
    final deleteReceipt = DeleteReceiptUseCase(
      receiptRepository: receiptRepo,
      transactionRepository: txRepo,
      budgetRepository: budgetRepo,
    );

    // Category Repository
    final categoryRepo = FirestoreCategoryRepository();

    // Forwarded SMS (manual) repository + usecases
    final forwardedSmsRepo = ForwardedSmsRepositoryImpl();
    final getForwardedSms = GetForwardedSms(forwardedSmsRepo);
    final saveForwardedSms = SaveForwardedSms(forwardedSmsRepo);
    final deleteForwardedSms = DeleteForwardedSmsUseCase(
      forwardedSmsRepository: forwardedSmsRepo,
      transactionRepository: txRepo,
      budgetRepository: budgetRepo,
    );

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<SettingsService>.value(value: settingsService),
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<ReceiptRepository>.value(value: receiptRepo),
        RepositoryProvider<ChatRepository>(
          create: (_) => ChatRepositoryImpl(
            budgetRepository: budgetRepo,
            authRepository: authRepository,
            addTransactionUseCase: addTx,
            deleteTransactionUseCase: deleteTx,
          ),
        ),
        RepositoryProvider<CopilotRepository>(
          create: (_) => FirestoreCopilotRepository(),
        ),
        RepositoryProvider<DebtRepository>.value(value: debtRepo),
        RepositoryProvider<SubscriptionRepository>.value(
          value: subscriptionRepo,
        ),
        RepositoryProvider<VaultRepository>.value(value: vaultRepo),
        RepositoryProvider<CreditScoreRepository>.value(value: creditScoreRepo),
        RepositoryProvider<ForwardedSmsRepository>.value(
          value: forwardedSmsRepo,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ThemeBloc>(
            create: (context) =>
                ThemeBloc(settingsService: context.read<SettingsService>())
                  ..add(LoadThemeRequested()),
          ),
          BlocProvider<CategoryBloc>(
            create: (_) =>
                CategoryBloc(categoryRepository: categoryRepo)
                  ..add(LoadCategoriesRequested()),
          ),
          BlocProvider<TransactionBloc>(
            create: (_) => TransactionBloc(
              addTransaction: addTx,
              getTransactions: getTx,
              deleteTransaction: deleteTx,
            )..add(const LoadTransactionsRequested()),
          ),
          BlocProvider<BudgetBloc>(
            create: (_) =>
                BudgetBloc(budgetRepository: budgetRepo)
                  ..add(LoadBudgetsRequested()),
          ),
          BlocProvider<ReceiptBloc>(
            create: (_) => ReceiptBloc(
              getReceipts: getReceipts,
              saveReceipt: saveReceipt,
              deleteReceipt: deleteReceipt,
            )..add(GetReceiptsRequested()),
          ),
          BlocProvider<ForwardedSmsBloc>(
            create: (_) => ForwardedSmsBloc(
              getForwardedSms: getForwardedSms,
              saveForwardedSms: saveForwardedSms,
              deleteForwardedSms: deleteForwardedSms,
            ),
          ),
          BlocProvider<AuthBloc>(
            create: (context) => AuthBloc(
              authRepository: authRepository,
              settingsService: context.read<SettingsService>(),
            ),
          ),
          BlocProvider<ChatBloc>(
            create: (context) =>
                ChatBloc(chatRepository: context.read<ChatRepository>()),
          ),
          BlocProvider<InsightBloc>(
            create: (context) => InsightBloc(
              transactionBloc: context.read<TransactionBloc>(),
              chatRepository: context.read<ChatRepository>(),
            ),
          ),
          BlocProvider<CopilotBloc>(
            create: (context) => CopilotBloc(
              transactionBloc: context.read<TransactionBloc>(),
              chatRepository: context.read<ChatRepository>(),
              copilotRepository: context.read<CopilotRepository>(),
              authRepository: context.read<AuthRepository>(),
            ),
          ),
          BlocProvider<DebtBloc>(
            create: (context) =>
                DebtBloc(repository: context.read<DebtRepository>())
                  ..add(LoadDebtsRequested()),
          ),
          BlocProvider<SubscriptionBloc>(
            create: (context) => SubscriptionBloc(
              repository: context.read<SubscriptionRepository>(),
              addTransaction: addTx,
              notificationService: NotificationService(),
            )..add(LoadSubscriptionsRequested()),
          ),
          BlocProvider<VaultBloc>(
            create: (context) =>
                VaultBloc(repository: context.read<VaultRepository>())
                  ..add(LoadVaultsRequested()),
          ),
          BlocProvider<CreditScoreBloc>(
            create: (context) => CreditScoreBloc(
              transactionBloc: context.read<TransactionBloc>(),
              vaultBloc: context.read<VaultBloc>(),
              debtBloc: context.read<DebtBloc>(),
              budgetBloc: context.read<BudgetBloc>(),
              repository: context.read<CreditScoreRepository>(),
            ),
          ),
        ],
        child: const AppView(),
      ),
    );
  }
}

class AppView extends StatefulWidget {
  const AppView({super.key});

  @override
  State<AppView> createState() => _AppViewState();
}

class _AppViewState extends State<AppView> {
  // Keeps the splash sequence (bg1 -> bg2) visible for a guaranteed minimum
  // time on cold start, even if auth resolves almost instantly (e.g. a
  // cached session) — otherwise a fast resolution could swap it away
  // before bg1 has had a chance to actually register on screen.
  bool _minSplashTimeElapsed = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 4200), () {
      if (mounted) setState(() => _minSplashTimeElapsed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, themeState) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          debugShowCheckedModeBanner: false,
          title: 'FYNX',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeState.themeMode,
          home: BlocBuilder<AuthBloc, AuthState>(
            buildWhen: (previous, current) => previous.status != current.status,
            builder: (context, state) {
              if (!_minSplashTimeElapsed) {
                return const AppSplashScreen();
              }
              if (state.status == AuthStatus.authenticated) {
                return const InitTransactionsWrapper(child: AppShell());
              }
              if (state.status == AuthStatus.unknown) {
                return const AppSplashScreen();
              }
              // unauthenticated / loading / error all keep LoginScreen
              // mounted so the user can see the error snackbar and retry.
              final settings = context.read<SettingsService>();
              if (!settings.hasSeenOnboarding()) {
                return const OnboardingPage();
              }
              return const LoginScreen();
            },
          ),
        );
      },
    );
  }
}

class InitTransactionsWrapper extends StatefulWidget {
  final Widget child;
  const InitTransactionsWrapper({super.key, required this.child});

  @override
  State<InitTransactionsWrapper> createState() =>
      _InitTransactionsWrapperState();
}

class _InitTransactionsWrapperState extends State<InitTransactionsWrapper> {
  @override
  void initState() {
    super.initState();
    // Trigger load when this widget is mounted (which happens on Auth Success)
    context.read<TransactionBloc>().add(const LoadTransactionsRequested());
    context.read<CategoryBloc>().add(LoadCategoriesRequested());
    context.read<BudgetBloc>().add(LoadBudgetsRequested());
    context.read<ReceiptBloc>().add(GetReceiptsRequested());
    context.read<VaultBloc>().add(LoadVaultsRequested());
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
