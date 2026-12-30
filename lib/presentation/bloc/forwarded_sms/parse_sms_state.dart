import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../domain/entities/parsed_sms.dart';

/// Where reading one forwarded message has got to.
enum ParseSmsStage {
  /// Nothing read yet: the screen offers the text box.
  idle,

  /// The text is with the parser.
  working,

  /// A transaction came back, for the user to correct and confirm.
  review,

  /// The parser failed, or the text was not a transaction at all.
  failed,
}

/// One forwarded SMS, from pasted text to a confirmed set of fields.
class ParseSmsState extends Equatable {
  const ParseSmsState({
    this.stage = ParseSmsStage.idle,
    this.parsed,
    this.failure,
    this.notATransaction = false,
  });

  final ParseSmsStage stage;

  /// What the server read, once it has.
  final ParsedSms? parsed;

  final Failure? failure;

  /// Whether the parser looked at the text and decided it is not a
  /// transaction — an advert, an OTP, a balance alert. A normal outcome, kept
  /// apart from a failure because it is not one and must not be retried.
  final bool notATransaction;

  bool get isWorking => stage == ParseSmsStage.working;

  /// The only error text this screen may show (audit H2).
  String? get errorMessage => notATransaction
      ? "This message doesn't look like a transaction. It may be an OTP or a "
            'marketing message.'
      : failure?.userMessage;

  @override
  List<Object?> get props => [stage, parsed, failure, notATransaction];
}
