import 'package:flutter/material.dart';

/// The colour a vault, category or chart series was stored with.
///
/// Three copies of this lived in the vault screens, each with its own idea of
/// what to do with a malformed value (CLAUDE.md §10, DRY). Accepts `RRGGBB`,
/// `#RRGGBB`, `AARRGGBB` and `0xAARRGGBB`, and falls back rather than
/// throwing: a colour nobody can read is not worth a crash on a screen about
/// someone's savings.
Color colorFromHex(String hex, {Color fallback = Colors.blue}) {
  final cleaned = hex.replaceFirst('#', '').replaceFirst('0x', '').trim();
  if (cleaned.isEmpty) return fallback;

  // Six digits means no alpha was stored, so it is fully opaque.
  final digits = cleaned.length == 6 ? 'ff$cleaned' : cleaned;
  if (digits.length != 8) return fallback;

  final value = int.tryParse(digits, radix: 16);
  return value == null ? fallback : Color(value);
}
