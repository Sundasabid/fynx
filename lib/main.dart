// lib/main.dart
import 'package:another_telephony/telephony.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'; // For kIsWeb
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'domain/repositories/auth_repository.dart';
import 'domain/repositories/receipt_repository.dart';
import 'domain/repositories/transaction_repository.dart';
import 'presentation/bloc/receipt/receipt_bloc.dart';
import 'presentation/bloc/transaction_bloc.dart';
import 'presentation/bloc/transaction_event.dart';
import 'presentation/bloc/auth/auth_bloc.dart';
import 'presentation/bloc/auth/auth_state.dart';
import 'presentation/pages/auth/login_page.dart';
import 'presentation/pages/onboarding/onboarding_page.dart';
import 'presentation/pages/splash/app_splash_screen.dart';
import 'app_shell.dart';
import 'package:firebase_auth/firebase_auth.dart'; // Added for debug check
import 'firebase_options.dart'; // Uncomment if ensuring generated options

// repositories
import 'presentation/bloc/budget/budget_bloc.dart';
import 'presentation/bloc/budget/budget_event.dart';

// Theme
import 'config/themes/app_theme.dart';
import 'presentation/bloc/theme/theme_bloc.dart';
import 'presentation/bloc/theme/theme_event.dart';
import 'presentation/bloc/theme/theme_state.dart';

// Category
import 'presentation/bloc/category/category_bloc.dart';
import 'presentation/bloc/category/category_event.dart';

// Chat
import 'domain/repositories/chat_repository.dart';
import 'presentation/bloc/chat/chat_bloc.dart';

// Insights
import 'presentation/bloc/insight/insight_bloc.dart';

// Co-Pilot

// Debts
import 'domain/repositories/debt_repository.dart';
import 'presentation/bloc/debt/debt_bloc.dart';
import 'presentation/bloc/debt/debt_event.dart';

// Vaults
import 'domain/repositories/vault_repository.dart';
import 'presentation/bloc/vault/vault_bloc.dart';
import 'presentation/bloc/vault/vault_event.dart';

// Credit Score

// Subscriptions
import 'domain/repositories/subscription_repository.dart';
import 'presentation/bloc/subscription/subscription_bloc.dart';
import 'presentation/bloc/subscription/subscription_event.dart';
import 'app/di.dart';
import 'core/error/error_reporting.dart';
import 'core/utils/app_logger.dart';
import 'core/services/notification_service.dart';
import 'core/services/settings_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'data/services/sms_auto_capture_service.dart';
import 'data/services/voice_extraction_service.dart';

// Forwarded SMS (manual)
import 'domain/repositories/forwarded_sms_repository.dart';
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
    // The detail goes to the log and to crash reporting; the screen gets a
    // sentence a user can act on (audit H2).
    AppLogger.error('startup', 'Firebase initialization failed', e);
    ErrorReporting.recordError(e, StackTrace.current);
    runApp(const InitializationErrorApp());
    return;
  }

  await _initSupabaseIfConfigured();

  // Every repository, service and use case is built here, once, rather
  // than inside a widget's build() (audit: dependency injection).
  registerDependencies(settingsService: settingsService);

  runApp(const FynxApp());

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
  const InitializationErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Text(
              "Fynx couldn't start up.\n\n"
              "Check your internet connection and open the app again.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app itself.
///
/// It holds no dependencies of its own: everything comes from the service
/// locator, which `main()` filled in before `runApp`. Nothing here is
/// constructed in `build()`, so a rebuild costs nothing (CLAUDE.md §2).
class FynxApp extends StatelessWidget {
  const FynxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      // Still provided to the tree so widgets can `context.read` them, which
      // keeps them overridable in a widget test; the instances themselves
      // come from `di`.
      providers: [
        RepositoryProvider<SettingsService>.value(value: di<SettingsService>()),
        RepositoryProvider<AuthRepository>.value(value: di<AuthRepository>()),
        RepositoryProvider<ReceiptRepository>.value(
          value: di<ReceiptRepository>(),
        ),
        RepositoryProvider<TransactionRepository>.value(
          value: di<TransactionRepository>(),
        ),
        RepositoryProvider<ChatRepository>.value(value: di<ChatRepository>()),
        RepositoryProvider<DebtRepository>.value(value: di<DebtRepository>()),
        RepositoryProvider<SubscriptionRepository>.value(
          value: di<SubscriptionRepository>(),
        ),
        RepositoryProvider<VaultRepository>.value(value: di<VaultRepository>()),
        RepositoryProvider<ForwardedSmsRepository>.value(
          value: di<ForwardedSmsRepository>(),
        ),
      ],
      child: MultiBlocProvider(
        // Only what the whole app needs. CopilotBloc and CreditScoreBloc
        // used to sit here too, running AI calls and score maths for every
        // user whether or not they ever opened those screens; they are now
        // created by the Co-Pilot tab and closed with it (audit M15).
        providers: [
          BlocProvider<ThemeBloc>(
            create: (context) =>
                ThemeBloc(settingsService: context.read<SettingsService>())
                  ..add(LoadThemeRequested()),
          ),
          BlocProvider<CategoryBloc>(
            create: (_) => CategoryBloc(categoryRepository: di())
              ..add(LoadCategoriesRequested()),
          ),
          BlocProvider<TransactionBloc>(
            create: (_) => TransactionBloc(repository: di())
              ..add(const LoadTransactionsRequested()),
          ),
          BlocProvider<BudgetBloc>(
            create: (_) =>
                BudgetBloc(budgetRepository: di())..add(LoadBudgetsRequested()),
          ),
          BlocProvider<ReceiptBloc>(
            create: (_) =>
                ReceiptBloc(saveReceipt: di(), deleteReceipt: di()),
          ),
          BlocProvider<ForwardedSmsBloc>(
            create: (_) => ForwardedSmsBloc(
              saveForwardedSms: di(),
              deleteForwardedSms: di(),
            ),
          ),
          BlocProvider<AuthBloc>(
            create: (_) =>
                AuthBloc(authRepository: di(), settingsService: di()),
          ),
          BlocProvider<ChatBloc>(
            create: (_) => ChatBloc(chatRepository: di()),
          ),
          BlocProvider<InsightBloc>(
            create: (context) => InsightBloc(
              transactionBloc: context.read<TransactionBloc>(),
              chatRepository: di(),
            ),
          ),
          BlocProvider<DebtBloc>(
            create: (_) => DebtBloc(repository: di())..add(LoadDebtsRequested()),
          ),
          BlocProvider<SubscriptionBloc>(
            create: (_) => SubscriptionBloc(
              repository: di(),
              transactionRepository: di(),
              notificationService: di(),
            )..add(LoadSubscriptionsRequested()),
          ),
          BlocProvider<VaultBloc>(
            create: (_) =>
                VaultBloc(repository: di())..add(LoadVaultsRequested()),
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
    context.read<VaultBloc>().add(LoadVaultsRequested());
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
