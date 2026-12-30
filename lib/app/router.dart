import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app_shell.dart';
import '../core/services/settings_service.dart';
import '../core/widgets/coming_soon_page.dart';
import '../data/models/voice/extracted_transaction.dart';
import '../presentation/bloc/auth/auth_bloc.dart';
import '../presentation/bloc/auth/auth_state.dart';
import '../presentation/pages/Dashboard/dashboard.dart';
import '../presentation/pages/add_expense.dart';
import '../presentation/pages/analytics/analytics_page.dart';
import '../presentation/pages/auth/forgot_password_page.dart';
import '../presentation/pages/auth/login_page.dart';
import '../presentation/pages/auth/signup_page.dart';
import '../presentation/pages/auth/verify_email_page.dart';
import '../presentation/pages/balance/balance_page.dart';
import '../presentation/pages/budget/budget_planner_page.dart';
import '../presentation/pages/chat/chat_page.dart';
import '../presentation/pages/copilot/challenge_analytics_page.dart';
import '../presentation/pages/copilot/copilot_page.dart';
import '../presentation/pages/copilot/onyx_insights_page.dart';
import '../presentation/pages/copilot/purchase_plan_page.dart';
import '../presentation/pages/credit_score/credit_score_page.dart';
import '../presentation/pages/debt/add_debt_page.dart';
import '../presentation/pages/debt/debt_overview_page.dart';
import '../presentation/pages/export/export_page.dart';
import '../presentation/pages/income/add_income_page.dart';
import '../presentation/pages/income/income_overview_page.dart';
import '../presentation/pages/insights/insights_page.dart';
import '../presentation/pages/onboarding/onboarding_page.dart';
import '../presentation/pages/profile/edit_profile_page.dart';
import '../presentation/pages/profile/profile_page.dart';
import '../presentation/pages/quick_actions/quick_actions_page.dart';
import '../presentation/pages/receipts/receipt_detail_page.dart';
import '../presentation/pages/receipts/receipts_gallery_page.dart';
import '../presentation/pages/receipts/scan_receipt_page.dart';
import '../presentation/pages/settings/category_tabs_page.dart';
import '../presentation/pages/settings/currency_settings_page.dart';
import '../presentation/pages/settings/financial_profile_page.dart';
import '../presentation/pages/settings/settings_page.dart';
import '../presentation/pages/settings/terms_privacy_page.dart';
import '../presentation/pages/sms/add_sms_transaction_page.dart';
import '../presentation/pages/sms/sms_history_page.dart';
import '../presentation/pages/splash/app_splash_screen.dart';
import '../presentation/pages/subscriptions/add_subscription_page.dart';
import '../presentation/pages/subscriptions/subscription_radar_page.dart';
import '../presentation/pages/history/transaction_history_page.dart';
import '../presentation/pages/vault/create_vault_page.dart';
import '../presentation/pages/vault/vaults_overview_page.dart';
import '../presentation/pages/voice/review_extracted_transaction_screen.dart';
import '../presentation/pages/voice/voice_transaction_screen.dart';
import 'routes.dart';

/// The app's one route table (audit M3).
///
/// Every destination is declared here instead of being built inline at a
/// `Navigator.push` call, so the set of screens is readable in one place and
/// a path can be opened from anywhere — including a deep link, which the old
/// hand-built routes could not support at all.
///
/// Who may see what is decided by [_redirect], one guard rather than a check
/// repeated on each screen (CLAUDE.md §11).
GoRouter buildRouter({
  required GlobalKey<NavigatorState> navigatorKey,
  required AuthBloc authBloc,
  required SettingsService settingsService,
}) {
  final shellKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: Routes.splash,
    // Re-runs the guard whenever sign-in state changes, so a sign-out moves
    // the user off a protected screen immediately.
    refreshListenable: _AuthRefresh(authBloc.stream),
    redirect: (context, state) =>
        _redirect(state, authBloc.state, settingsService),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const AppSplashScreen()),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) => const OnboardingPage(),
      ),
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.signup, builder: (_, _) => const SignupScreen()),
      GoRoute(
        path: Routes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: Routes.verifyEmail,
        builder: (_, state) {
          // Credentials for the "resend" call, handed over in memory only:
          // they must never appear in a path or a query string.
          final args = state.extra as VerifyEmailArgs?;
          return VerifyEmailScreen(
            email: args?.email ?? '',
            password: args?.password ?? '',
          );
        },
      ),

      // ---- The five tabs -------------------------------------------------
      // indexedStack keeps each tab's state, and only builds a branch once
      // it has been visited, so an unopened tab costs nothing (audit M15).
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) => AppShell(shell: navigationShell),
        branches: [
          StatefulShellBranch(
            navigatorKey: shellKey,
            routes: [
              GoRoute(
                path: Routes.dashboard,
                builder: (_, _) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.receipts,
                builder: (_, _) => const ReceiptsGalleryPage(),
                routes: [
                  GoRoute(
                    path: ':id',
                    // Pushed over the tab, so the nav bar stays put.
                    parentNavigatorKey: navigatorKey,
                    builder: (_, state) => ReceiptDetailPage(
                      receiptId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.copilot,
                builder: (_, _) => const CopilotPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.messages,
                builder: (_, _) => const SmsHistoryPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.profile,
                builder: (_, _) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),

      // ---- Pushed over everything ----------------------------------------
      GoRoute(
        path: Routes.addExpense,
        builder: (_, _) => const AddExpensePage(),
      ),
      GoRoute(path: Routes.addIncome, builder: (_, _) => const AddIncomePage()),
      GoRoute(
        path: Routes.scanReceipt,
        builder: (_, _) => const ScanReceiptPage(),
      ),
      GoRoute(
        path: Routes.voiceEntry,
        builder: (_, _) => const VoiceTransactionScreen(),
      ),
      GoRoute(
        path: Routes.addSms,
        builder: (_, state) =>
            AddSmsTransactionPage(prefillText: state.extra as String?),
      ),
      GoRoute(
        path: Routes.history,
        builder: (_, _) => const TransactionHistoryPage(),
      ),
      GoRoute(path: Routes.analytics, builder: (_, _) => const AnalyticsPage()),
      GoRoute(
        path: Routes.export,
        builder: (_, state) => ExportPage(
          initialDataset:
              state.extra as ExportDataset? ?? ExportDataset.history,
        ),
      ),
      GoRoute(path: Routes.insights, builder: (_, _) => const InsightsPage()),
      GoRoute(path: Routes.balance, builder: (_, _) => const BalancePage()),
      GoRoute(
        path: Routes.income,
        builder: (_, _) => const IncomeOverviewPage(),
      ),
      GoRoute(
        path: Routes.budgets,
        builder: (_, _) => const BudgetPlannerPage(),
      ),
      GoRoute(
        path: Routes.vaults,
        builder: (_, _) => const VaultsOverviewPage(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const CreateVaultPage()),
        ],
      ),
      GoRoute(
        path: Routes.debts,
        builder: (_, _) => const DebtOverviewPage(),
        routes: [GoRoute(path: 'new', builder: (_, _) => const AddDebtPage())],
      ),
      GoRoute(
        path: Routes.subscriptions,
        builder: (_, _) => const SubscriptionRadarPage(),
        routes: [
          GoRoute(path: 'new', builder: (_, _) => const AddSubscriptionPage()),
        ],
      ),
      GoRoute(path: Routes.chat, builder: (_, _) => const ChatPage()),
      GoRoute(
        path: Routes.quickActions,
        builder: (_, _) => const QuickActionsPage(),
      ),
      GoRoute(
        path: Routes.creditScore,
        builder: (_, _) => const CreditScorePage(),
      ),
      GoRoute(
        path: Routes.challenges,
        builder: (_, _) => const ChallengeAnalyticsPage(),
      ),
      GoRoute(path: Routes.onyx, builder: (_, _) => const OnyxInsightsPage()),
      GoRoute(
        path: Routes.purchasePattern,
        builder: (_, state) =>
            PurchasePlanPage(purchaseId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (_, _) => const SettingsPage(),
        routes: [
          GoRoute(path: 'profile', builder: (_, _) => const EditProfilePage()),
          GoRoute(
            path: 'financial',
            builder: (_, _) => const FinancialProfilePage(),
          ),
          GoRoute(
            path: 'categories',
            builder: (_, _) => const CategoryTabsPage(),
          ),
          GoRoute(
            path: 'currency',
            builder: (_, _) => const CurrencySettingsPage(),
          ),
          GoRoute(
            path: 'terms',
            builder: (_, _) => const TermsAndPrivacyPage(),
          ),
        ],
      ),
      GoRoute(
        path: Routes.comingSoon,
        builder: (_, state) {
          final args = state.extra as ComingSoonArgs?;
          return ComingSoonPage(
            title: args?.title ?? 'Coming soon',
            subtitle: args?.subtitle,
          );
        },
      ),
      GoRoute(
        path: '/voice-review',
        builder: (_, state) => ReviewExtractedTransactionScreen(
          extracted: state.extra! as ExtractedTransaction,
        ),
      ),
    ],
  );
}

/// The one place that decides whether the user may see a screen.
///
/// Returns the path to go to instead, or null to allow the request.
String? _redirect(
  GoRouterState state,
  AuthState auth,
  SettingsService settings,
) => redirectFor(
  location: state.matchedLocation,
  status: auth.status,
  hasSeenOnboarding: settings.hasSeenOnboarding(),
);

/// The guard itself, as a pure function so it can be tested without a widget
/// tree. Returns the path to send the user to, or null to let them through.
@visibleForTesting
String? redirectFor({
  required String location,
  required AuthStatus status,
  required bool hasSeenOnboarding,
}) {
  final onSplash = location == Routes.splash;

  // Still resolving a cached session: hold the splash rather than flashing
  // the login screen at someone who is in fact signed in.
  if (status == AuthStatus.unknown) {
    return onSplash ? null : Routes.splash;
  }

  const publicRoutes = {
    Routes.login,
    Routes.signup,
    Routes.forgotPassword,
    Routes.verifyEmail,
    Routes.onboarding,
  };

  if (status == AuthStatus.authenticated) {
    // Signed in: the splash and the sign-in screens have nothing left to say.
    if (onSplash || location == Routes.login || location == Routes.signup) {
      return Routes.dashboard;
    }
    return null;
  }

  // Not signed in. Everything except the public routes is off limits.
  if (publicRoutes.contains(location)) return null;
  if (!hasSeenOnboarding) return Routes.onboarding;
  return Routes.login;
}

/// Bridges the auth bloc's stream to the router, which wants a Listenable.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<AuthState> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
