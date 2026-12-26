import 'package:flutter/widgets.dart';

/// Which build this is: who it talks to, and whether anyone real is using it
/// (audit M11, CLAUDE.md §13).
enum AppFlavor {
  /// A developer's machine, against a backend on localhost or the LAN.
  dev('Fynx Dev', 'DEV'),

  /// The shared pre-release backend, used by testers.
  staging('Fynx Staging', 'STAGING'),

  /// What is on the stores. The only one with real people's money in it.
  prod('Fynx', null);

  const AppFlavor(this.appName, this.banner);

  /// The name shown to the user, so three builds on one phone are telling
  /// apart at a glance.
  final String appName;

  /// The corner ribbon, or null for production, which carries no ribbon
  /// because there is nothing to warn anyone about.
  final String? banner;
}

/// Reads the flavor the build was made with.
///
/// ```
/// flutter run --dart-define-from-file=config/dev.json
/// flutter build appbundle --release --dart-define-from-file=config/prod.json
/// ```
///
/// The files hold the flavor and the API base URL together, because the two
/// must never disagree: a build tagged `prod` pointing at staging would send
/// real users' data to a database nobody backs up.
abstract final class Flavor {
  static const String _raw = String.fromEnvironment(
    'FYNX_FLAVOR',
    // Not `prod`. A build that forgot the define should fail in the loud,
    // harmless direction: a dev build carries a ribbon and gets its own
    // Sentry environment, so the mistake announces itself. Defaulting to
    // production would hide it, and the first sign would be test data in the
    // real crash feed.
    defaultValue: 'dev',
  );

  static final AppFlavor current = switch (_raw) {
    'prod' || 'production' => AppFlavor.prod,
    'staging' => AppFlavor.staging,
    _ => AppFlavor.dev,
  };

  static bool get isProduction => current == AppFlavor.prod;

  /// What Sentry files a crash under.
  ///
  /// This was hardcoded to `production`, so a crash from a tester's staging
  /// build arrived looking like a crash in front of real users.
  static String get sentryEnvironment => current.name;

  /// Whether [baseUrl] is one this flavor is allowed to talk to.
  ///
  /// Production over plain HTTP would put every token and every figure on
  /// the wire in clear (CLAUDE.md §4). Dev needs `http://10.0.2.2` to reach
  /// a backend on the developer's own machine, so the rule applies to the
  /// one flavor real people use.
  static bool allowsBaseUrl(String baseUrl) =>
      !isProduction || baseUrl.startsWith('https://');
}

/// Puts a corner ribbon on anything but a production build.
///
/// Flutter's own `debugShowCheckedModeBanner` only appears in debug, and the
/// build that most needs marking is a *release* staging build handed to a
/// tester: it looks exactly like the real app, signs in against a different
/// database, and is the one someone will file a bug about having "lost" their
/// data from.
class FlavorBanner extends StatelessWidget {
  const FlavorBanner({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final label = Flavor.current.banner;
    if (label == null) return child;

    return Banner(
      message: label,
      location: BannerLocation.topEnd,
      child: child,
    );
  }
}
