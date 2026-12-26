import '../../domain/entities/category.dart';

/// Maps a free-text category guess from Gemini (e.g. "khana", "food",
/// "dining out") onto one of the user's actual category names, so the
/// review screen can preselect it. Returns null when nothing matches
/// closely enough — the user picks manually rather than getting a
/// confidently-wrong category silently applied.
String? matchVoiceCategory(String? guess, List<CategoryEntity> categories) {
  if (guess == null || guess.trim().isEmpty || categories.isEmpty) return null;
  final normalizedGuess = guess.trim().toLowerCase();

  // 1. Exact (case-insensitive) name match.
  for (final c in categories) {
    if (c.name.toLowerCase() == normalizedGuess) return c.name;
  }

  // 2. Either string contains the other (e.g. guess "dining" vs name "Dining").
  for (final c in categories) {
    final name = c.name.toLowerCase();
    if (name.contains(normalizedGuess) || normalizedGuess.contains(name)) {
      return c.name;
    }
  }

  // 3. Common synonym keywords -> category-name keywords, for when Gemini's
  // free-text guess uses different words than the user's category names
  // (e.g. Gemini says "food" but the category is named "Dining"/"Groceries").
  const synonyms = <String, List<String>>{
    'food': ['dining', 'grocer', 'food', 'restaurant', 'khana'],
    'transport': ['transport', 'travel', 'fuel', 'petrol', 'ride'],
    'bills': ['utilit', 'bill'],
    'shopping': ['shop'],
    'health': ['health', 'medic', 'pharmac'],
    'entertainment': ['entertain', 'fun'],
  };
  for (final entry in synonyms.entries) {
    if (normalizedGuess.contains(entry.key)) {
      for (final c in categories) {
        final name = c.name.toLowerCase();
        if (entry.value.any((kw) => name.contains(kw))) return c.name;
      }
    }
  }

  return null;
}

/// Maps a free-text payment-method guess (e.g. "easypaisa", "jazzcash",
/// "bank transfer") onto one of Fynx's existing options: Cash, Card, Online.
String? matchVoicePaymentMethod(String? guess) {
  if (guess == null || guess.trim().isEmpty) return null;
  final g = guess.trim().toLowerCase();

  // Check wallet/bank keywords first — "jazzcash" contains "cash" as a
  // substring, so a plain cash check first would wrongly match it.
  if (g.contains('easypaisa') ||
      g.contains('jazzcash') ||
      g.contains('bank') ||
      g.contains('transfer') ||
      g.contains('online') ||
      g.contains('wallet')) {
    return 'Online';
  }
  if (g.contains('cash')) return 'Cash';
  if (g.contains('card') || g.contains('credit') || g.contains('debit')) {
    return 'Card';
  }
  return null;
}
