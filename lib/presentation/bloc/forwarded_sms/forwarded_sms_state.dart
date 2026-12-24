import '../../../core/error/failures.dart';

/// State for [ForwardedSmsBloc], which owns forwarded-SMS *writes* only.
///
/// The history screen's rows come from a
/// `PaginatedListCubit<ForwardedSmsEntity>` rather than from here (audit C1).
abstract class ForwardedSmsState {}

class ForwardedSmsInitial extends ForwardedSmsState {}

/// A save or delete is in progress.
class ForwardedSmsSaving extends ForwardedSmsState {}

/// A save or delete finished; the history screen reloads its first page.
class ForwardedSmsSaved extends ForwardedSmsState {}

class ForwardedSmsFailure extends ForwardedSmsState {
  ForwardedSmsFailure(this.failure);

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String get message => failure.userMessage;
}
