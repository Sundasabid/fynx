import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/usecases/forwarded_sms/delete_forwarded_sms.dart';
import '../../../domain/usecases/forwarded_sms/save_forwarded_sms.dart';
import 'forwarded_sms_event.dart';
import 'forwarded_sms_state.dart';

/// Saves and deletes forwarded-SMS records.
///
/// It does not hold the history list: that is paged by a
/// `PaginatedListCubit<ForwardedSmsEntity>` on the history screen, which
/// reloads whenever this emits [ForwardedSmsSaved] (audit C1).
class ForwardedSmsBloc extends Bloc<ForwardedSmsEvent, ForwardedSmsState> {
  ForwardedSmsBloc({
    required this.saveForwardedSms,
    required this.deleteForwardedSms,
  }) : super(ForwardedSmsInitial()) {
    on<SaveForwardedSmsRequested>(_onSaveForwardedSms);
    on<DeleteForwardedSmsRequested>(_onDeleteForwardedSms);
  }

  final SaveForwardedSms saveForwardedSms;
  final DeleteForwardedSmsUseCase deleteForwardedSms;

  Future<void> _onSaveForwardedSms(
    SaveForwardedSmsRequested event,
    Emitter<ForwardedSmsState> emit,
  ) async {
    emit(ForwardedSmsSaving());

    switch (await saveForwardedSms(event.record)) {
      case Ok():
        emit(ForwardedSmsSaved());
      case Err(:final failure):
        emit(ForwardedSmsFailure(failure));
    }
  }

  Future<void> _onDeleteForwardedSms(
    DeleteForwardedSmsRequested event,
    Emitter<ForwardedSmsState> emit,
  ) async {
    emit(ForwardedSmsSaving());

    switch (await deleteForwardedSms(event.record)) {
      case Ok():
        emit(ForwardedSmsSaved());
      case Err(:final failure):
        emit(ForwardedSmsFailure(failure));
    }
  }
}
