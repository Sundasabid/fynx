import 'package:flutter/widgets.dart';

import '../error/failures.dart';
import '../widgets/feedback/app_toast.dart';
import 'server_field_errors.dart';

/// Puts a [Failure] where the user can act on it, and hands back the part the
/// form itself has to hold.
///
/// Every form faces the same split. Some of what the server said is about a
/// particular field and belongs under that field; the rest — a network
/// problem, wrong credentials, or a fault on a field this form does not show
/// — has nowhere to sit, so it goes to a toast. Getting that split wrong in
/// either direction loses the message: show only the field errors and a 500
/// vanishes, show only a toast and the user has to work out which input it
/// meant.
///
/// Login, Sign Up and Forgot Password each wrote the same seventeen lines for
/// this, differing only in [fallbackMessage].
///
/// Returns the per-field messages for the caller to store and pass to its
/// fields; the caller does that in a `setState`, because only it knows what
/// has to be rebuilt.
ServerFieldErrors routeFormFailure(
  BuildContext context, {
  required Failure? failure,

  /// The field names this form shows, spelled as the API spells them. A fault
  /// on anything else has no input to sit under, so it is shown as a general
  /// message rather than dropped.
  required Set<String> handledFields,

  /// Shown when the failure carries nothing more specific.
  required String fallbackMessage,
}) {
  final errors = ServerFieldErrors.from(failure);
  final leftover = errors.unmatched(handledFields);

  if (errors.isEmpty || leftover.isNotEmpty) {
    AppToast.error(
      context,
      leftover.isNotEmpty
          ? leftover.first
          : failure?.userMessage ?? fallbackMessage,
    );
  }

  return errors;
}
