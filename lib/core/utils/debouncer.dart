import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../config/constants/app_constants.dart';

/// Runs an action only once the user stops doing something for a moment.
///
/// Used for search fields, where reacting to every keystroke would mean one
/// backend query per character (CLAUDE.md §1, audit H7).
///
/// The owner must call [dispose]; a pending timer that fires after its
/// screen is gone would call back into a disposed state.
class Debouncer {
  Debouncer({this.duration = AppConstants.searchDebounce});

  final Duration duration;
  Timer? _timer;

  /// Whether an action is waiting to run.
  bool get isPending => _timer?.isActive ?? false;

  /// Schedules [action], replacing anything already waiting.
  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(duration, action);
  }

  /// Runs whatever is waiting right now, if anything. For the cases where
  /// the user has clearly finished — submitting the field, say.
  void flush(VoidCallback action) {
    _timer?.cancel();
    _timer = null;
    action();
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => cancel();
}
