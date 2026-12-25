/// Money, as a whole number of minor units.
///
/// Every amount in Fynx — a transaction, a budget's limit, a vault's target —
/// is an `int` count of the currency's smallest unit: paise for PKR, cents for
/// USD. `1250` is 12.50. Fields holding one are named `…Minor`, and the suffix
/// is not decoration: it is what stops `1250` from being read as twelve
/// hundred and fifty rupees.
///
/// Why not `double`: `0.1 + 0.2` is `0.30000000000000004` in IEEE-754, and a
/// ledger that adds thousands of such figures drifts away from the truth. An
/// `int` sum is exact, however long the list.
///
/// The only place a money value becomes fractional is when it is shown to
/// someone. That is what [format] and [toMajorDouble] are for, and both say so.
library;

/// Helpers for reading, writing and showing minor units.
abstract final class Money {
  const Money._();

  /// How many minor units make one major unit.
  ///
  /// Two for every currency Fynx supports. Currencies with no minor unit at
  /// all (JPY, KRW) or three of them (KWD, BHD) exist, so this is named rather
  /// than written as a bare `100` at each call site — when one of those is
  /// supported, this is the single thing to make currency-aware.
  static const int minorUnitsPerMajor = 100;

  /// The largest amount the app will accept, matching the API's own cap.
  static const int maxMinor = 100000000000; // 1,000,000,000.00

  // ------------------------------------------------------------ parsing ---

  /// Reads what someone typed into a money field.
  ///
  /// Accepts `12`, `12.5`, `12.50`, `1,250.75` and a leading `+`/`-`. Returns
  /// null for anything else, including more than two decimal places — `12.345`
  /// is a typo or a different currency's convention, and rounding it would
  /// silently change the figure the user is looking at.
  static int? tryParse(String? input) {
    if (input == null) return null;

    final cleaned = input.replaceAll(',', '').replaceAll(' ', '').trim();
    if (cleaned.isEmpty) return null;

    final match = RegExp(r'^([+-]?)(\d+)(?:\.(\d{1,2}))?$').firstMatch(cleaned);
    if (match == null) return null;

    final sign = match.group(1) == '-' ? -1 : 1;
    final whole = int.tryParse(match.group(2)!);
    if (whole == null) return null;

    // '12.5' means 50 minor units, not 5: the group is padded, not parsed as
    // written.
    final fractionText = (match.group(3) ?? '').padRight(2, '0');
    final fraction = int.parse(fractionText);

    final total = whole * minorUnitsPerMajor + fraction;
    if (total > maxMinor) return null;

    return sign * total;
  }

  /// Reads a money value that is already in minor units.
  ///
  /// The field's name says the unit, not the value's shape: a JSON number
  /// arrives as `1250` or `1250.0` for the same amount, and both mean 12.50.
  /// Anything fractional is rounded, because a tenth of a paisa is not a
  /// figure anyone can be shown.
  static int fromJson(Object? value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is double) return value.isFinite ? value.round() : fallback;
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  /// Reads a value that is allowed to be absent.
  static int? fromJsonOrNull(Object? value) =>
      value == null ? null : fromJson(value);

  /// Reads a figure written by a build from before minor units, where the
  /// stored number was in major units: `1250.75` meant 1,250.75, not 12.5075.
  ///
  /// Only for the old field name. A reader that guessed from the value
  /// instead would read a whole `1250.0` as 12.50 and be wrong by a hundred
  /// on every round number — which is most of them.
  static int fromLegacyMajor(Object? value, {int fallback = 0}) {
    if (value is num) return value.isFinite ? fromMajor(value) : fallback;
    if (value is String) return tryParse(value) ?? fallback;
    return fallback;
  }

  /// [fromLegacyMajor] for a field that is allowed to be absent.
  static int? fromLegacyMajorOrNull(Object? value) =>
      value == null ? null : fromLegacyMajor(value);

  // ---------------------------------------------------------- formatting ---

  /// Formats [minor] for display: `1250` becomes `12.50`.
  ///
  /// [symbol] is prefixed when given. [compact] shortens large figures for a
  /// chart label or a tile — `1,250,000.00` becomes `1.25M`.
  static String format(
    int minor, {
    String? symbol,
    bool compact = false,
    bool showDecimals = true,
  }) {
    final negative = minor < 0;
    final absolute = negative ? -minor : minor;
    final prefix = '${negative ? '-' : ''}${symbol ?? ''}';

    if (compact) {
      return '$prefix${_compact(absolute)}';
    }

    final whole = absolute ~/ minorUnitsPerMajor;
    final fraction = absolute % minorUnitsPerMajor;

    final grouped = _group(whole);
    if (!showDecimals) return '$prefix$grouped';

    return '$prefix$grouped.${fraction.toString().padLeft(2, '0')}';
  }

  /// The figure alone, with no symbol and no grouping: `1250` to `'12.50'`.
  ///
  /// For prefilling an input the user will edit, where a thousands separator
  /// would have to be stripped again.
  static String toInput(int minor) {
    final negative = minor < 0;
    final absolute = negative ? -minor : minor;

    return '${negative ? '-' : ''}${absolute ~/ minorUnitsPerMajor}'
        '.${(absolute % minorUnitsPerMajor).toString().padLeft(2, '0')}';
  }

  /// Major units as a `double`, **for drawing and nothing else**.
  ///
  /// A chart axis and a progress bar need a fraction. Never add, subtract or
  /// compare the results of this: do the arithmetic on the minor units and
  /// convert once, at the end, for the pixel that needs it.
  static double toMajorDouble(int minor) => minor / minorUnitsPerMajor;

  /// Builds a value from major units — for a figure written in code, such as
  /// a default or a test fixture.
  static int fromMajor(num major) =>
      (major * minorUnitsPerMajor).round();

  static String _group(int whole) {
    final digits = whole.toString();
    if (digits.length <= 3) return digits;

    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String _compact(int absoluteMinor) {
    final major = absoluteMinor / minorUnitsPerMajor;

    if (major >= 10000000) return '${(major / 10000000).toStringAsFixed(2)}Cr';
    if (major >= 100000) return '${(major / 100000).toStringAsFixed(2)}L';
    if (major >= 1000) return '${(major / 1000).toStringAsFixed(1)}K';

    return major.toStringAsFixed(major == major.roundToDouble() ? 0 : 2);
  }
}

/// Reads better at a call site than `Money.format(x, symbol: s)`.
extension MoneyFormatting on int {
  /// This many minor units, formatted for display.
  String asMoney({String? symbol, bool compact = false}) =>
      Money.format(this, symbol: symbol, compact: compact);

  /// Major units as a double, for drawing only. See [Money.toMajorDouble].
  double get asMajorDouble => Money.toMajorDouble(this);
}
