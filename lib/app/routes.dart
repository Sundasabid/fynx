/// Every route path in the app, in one place.
///
/// Paths are referred to by these constants rather than written out at each
/// call site, so a rename is a compile error instead of a dead link. Routes
/// that address one record carry its id, never the object itself
/// (CLAUDE.md §8, §11), which is what makes a deep link work.
abstract final class Routes {
  // ---- Unauthenticated -------------------------------------------------
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String forgotPassword = '/forgot-password';
  static const String verifyEmail = '/verify-email';

  // ---- The five bottom-nav tabs ---------------------------------------
  static const String dashboard = '/';
  static const String receipts = '/receipts';
  static const String copilot = '/copilot';
  static const String messages = '/messages';
  static const String profile = '/profile';

  // ---- Pushed screens --------------------------------------------------
  static const String addExpense = '/add-expense';
  static const String addIncome = '/add-income';
  static const String scanReceipt = '/scan-receipt';
  static const String voiceEntry = '/voice-entry';
  static const String addSms = '/add-sms';
  static const String history = '/history';
  static const String analytics = '/analytics';
  static const String export = '/export';
  static const String insights = '/insights';
  static const String balance = '/balance';
  static const String income = '/income';
  static const String budgets = '/budgets';
  static const String vaults = '/vaults';
  static const String createVault = '/vaults/new';
  static const String debts = '/debts';
  static const String addDebt = '/debts/new';
  static const String subscriptions = '/subscriptions';
  static const String addSubscription = '/subscriptions/new';
  static const String chat = '/chat';
  static const String quickActions = '/quick-actions';
  static const String creditScore = '/credit-score';
  static const String challenges = '/challenges';
  static const String onyx = '/onyx';
  static const String settings = '/settings';
  static const String editProfile = '/settings/profile';
  static const String financialProfile = '/settings/financial';
  static const String categories = '/settings/categories';
  static const String currency = '/settings/currency';
  static const String terms = '/settings/terms';
  static const String comingSoon = '/coming-soon';

  // ---- Addressed by id -------------------------------------------------
  /// `/receipts/:id` — the detail screen loads the receipt itself. Declared
  /// as a `:id` child of the receipts tab, so there is no pattern constant.
  static String receipt(String id) => '/receipts/$id';

  /// `/purchases/:id` — the plan screen finds the purchase by id.
  static String purchase(String id) => '/purchases/$id';
  static const String purchasePattern = '/purchases/:id';
}

/// What `/verify-email` needs, passed in memory rather than in the path.
class VerifyEmailArgs {
  const VerifyEmailArgs({required this.email, required this.password});

  final String email;
  final String password;
}

/// What `/coming-soon` shows.
class ComingSoonArgs {
  const ComingSoonArgs({required this.title, this.subtitle});

  final String title;
  final String? subtitle;
}
