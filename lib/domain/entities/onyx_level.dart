import 'package:equatable/equatable.dart';

/// What an Onyx point total means: the level it reaches and how far along it
/// is.
///
/// The rule lived inside the Onyx screen as three lines of arithmetic, while
/// the Challenge Hub card that links to that screen printed a hardcoded
/// `GOLD TIER` — a rank the app has no notion of, shown to every account at
/// any total, and contradicting the screen one tap away (audit H16). The rule
/// is one thing, so it is one class with tests, and the screens read it.
class OnyxLevel extends Equatable {
  const OnyxLevel(int points) : points = points < 0 ? 0 : points;

  /// Points per level. The progress bar and the level number share it, so it
  /// is stated once.
  static const int pointsPerLevel = 500;

  /// Never negative: a total below zero is not something the app can show,
  /// and reading one must not produce a level of 0 or a negative bar.
  final int points;

  /// Counted from 1: a new account with no points is on level 1.
  int get number => points ~/ pointsPerLevel + 1;

  /// The rank shown next to the total.
  String get name => switch (number) {
    >= 10 => 'FINANCIAL LEGEND',
    >= 5 => 'VISIONARY',
    _ => 'STRATEGIST',
  };

  /// Points earned since this level began.
  int get pointsIntoLevel => points % pointsPerLevel;

  /// Points still needed for the next level.
  int get pointsToNextLevel => pointsPerLevel - pointsIntoLevel;

  /// How full the level's bar is, 0 to 1.
  double get progress => pointsIntoLevel / pointsPerLevel;

  @override
  List<Object?> get props => [points];
}
