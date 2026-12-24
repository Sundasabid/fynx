import '../../../core/error/failures.dart';

/// State for [ReceiptBloc], which owns receipt *writes* only.
///
/// The gallery's rows come from a `PaginatedListCubit<ReceiptEntity>`, not
/// from here: holding every receipt in bloc state is what audit C1 is about.
abstract class ReceiptState {}

class ReceiptInitial extends ReceiptState {}

/// A save or delete is in progress.
class ReceiptSaving extends ReceiptState {}

/// A save or delete finished; the gallery reloads its first page.
class ReceiptSaved extends ReceiptState {}

class ReceiptFailure extends ReceiptState {
  ReceiptFailure(this.failure);

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String get message => failure.userMessage;
}
