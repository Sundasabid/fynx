import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/money/money.dart';
import '../../core/utils/currency_helper.dart';
import '../bloc/auth/auth_bloc.dart';

/// The currency the account keeps its money in, for the widgets that show an
/// amount.
///
/// Settings offers thirty currencies and saves the choice to the server, and
/// seven screens read it — while twenty-nine other places wrote `PKR` (or
/// `Rs.`) straight into the string. An account set to dirhams saw `د.إ` on
/// the dashboard and `PKR` on the same figure in receipts, analytics, the
/// planner and the forecast (audit H18).
///
/// There is no conversion anywhere in the app and a transaction carries no
/// currency of its own, so the only reading that holds together is the one
/// those seven screens already took: every amount is in the account's own
/// currency. This is how the rest of them say so.
extension AccountCurrency on BuildContext {
  /// The chosen code, or `PKR` for an account that has never set one.
  ///
  /// Uses `select`, so a widget reading this rebuilds when the currency
  /// changes and not when anything else about the user does.
  String get currencyCode =>
      select<AuthBloc, String>((bloc) => bloc.state.user.currency ?? 'PKR');

  /// The chosen code, read once, for a callback.
  ///
  /// `select` may only be called while a widget builds, so a button's
  /// handler needs this instead. It registers no dependency, which is right
  /// for a one-off read.
  String get currencyCodeOnce => read<AuthBloc>().state.user.currency ?? 'PKR';

  /// Its symbol: `₨`, `$`, `د.إ`.
  String get currencySymbol => CurrencyHelper.getSymbol(currencyCode);

  /// [minor] written out in that currency: `₨1,250.50`.
  String money(int minor, {bool compact = false, bool showDecimals = true}) =>
      Money.format(
        minor,
        symbol: currencySymbol,
        compact: compact,
        showDecimals: showDecimals,
      );
}
