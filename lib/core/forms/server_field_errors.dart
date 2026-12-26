import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../error/failures.dart';

/// The server's per-field messages, held next to a form so a 422 lands under
/// the field it belongs to instead of in a toast (CLAUDE.md §9).
///
/// The envelope already carries them — `errors: {"email": ["Email is taken."]}`
/// becomes [ValidationFailure.fieldErrors] on the way up. This is the last
/// step: turning that map into something a [TextFormField] can show.
///
/// A server message must not outlive the value that caused it. Once the user
/// edits a field, its message is wrong by definition — they have not asked the
/// server again — so [without] drops it, and callers wire that to `onChanged`.
@immutable
class ServerFieldErrors {
  const ServerFieldErrors([this._errors = const {}]);

  /// The messages carried by [failure], or none when it is not a validation
  /// failure. A network or server failure says nothing about any one field.
  factory ServerFieldErrors.from(Failure? failure) => switch (failure) {
    ValidationFailure(:final fieldErrors) => ServerFieldErrors(fieldErrors),
    _ => const ServerFieldErrors(),
  };

  final Map<String, List<String>> _errors;

  bool get isEmpty => _errors.isEmpty;

  bool get isNotEmpty => _errors.isNotEmpty;

  /// The first message for [field], or null when it has none.
  ///
  /// One message, not all of them: a field shows a single line, and the server
  /// orders them with the most specific first.
  String? operator [](String field) {
    final messages = _errors[field];
    return (messages == null || messages.isEmpty) ? null : messages.first;
  }

  /// The messages for fields this form has no input for.
  ///
  /// The server may reject something the form does not show — a field renamed
  /// on one side only, or a rule about the record as a whole. Those messages
  /// would be swallowed silently, so a form shows them where it shows its
  /// general error. Pass the field names the form does handle.
  List<String> unmatched(Set<String> handledFields) => [
    for (final entry in _errors.entries)
      if (!handledFields.contains(entry.key)) ...entry.value,
  ];

  /// This set without [field], for when the user edits that input.
  ServerFieldErrors without(String field) {
    if (!_errors.containsKey(field)) return this;
    return ServerFieldErrors({..._errors}..remove(field));
  }

  /// A validator that shows the server's message for [field] until the user
  /// edits it, and otherwise defers to the local rule.
  ///
  /// The server's message wins while it stands: it knows things the device
  /// cannot, such as whether an email is already taken.
  FormFieldValidator<String> guard(
    String field, [
    FormFieldValidator<String>? local,
  ]) {
    return (value) => this[field] ?? local?.call(value);
  }

  // Compared by value, so a bloc rebuilding with the same failure does not
  // read as a change. The values are lists, which mapEquals would compare by
  // identity, so each one is compared in turn.
  @override
  bool operator ==(Object other) {
    if (other is! ServerFieldErrors) return false;
    if (_errors.length != other._errors.length) return false;
    for (final entry in _errors.entries) {
      if (!listEquals(entry.value, other._errors[entry.key])) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(_errors.keys);
}
