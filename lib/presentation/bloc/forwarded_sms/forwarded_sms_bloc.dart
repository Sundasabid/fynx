import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import 'forwarded_sms_event.dart';
import 'forwarded_sms_state.dart';

import '../../../domain/usecases/forwarded_sms/get_forwarded_sms.dart';
import '../../../domain/usecases/forwarded_sms/save_forwarded_sms.dart';
import '../../../domain/usecases/forwarded_sms/delete_forwarded_sms.dart';

class ForwardedSmsBloc extends Bloc<ForwardedSmsEvent, ForwardedSmsState> {
  final GetForwardedSms getForwardedSms;
  final SaveForwardedSms saveForwardedSms;
  final DeleteForwardedSmsUseCase deleteForwardedSms;

  ForwardedSmsBloc({
    required this.getForwardedSms,
    required this.saveForwardedSms,
    required this.deleteForwardedSms,
  }) : super(ForwardedSmsInitial()) {
    on<GetForwardedSmsRequested>(_onGetForwardedSms);
    on<SaveForwardedSmsRequested>(_onSaveForwardedSms);
    on<DeleteForwardedSmsRequested>(_onDeleteForwardedSms);
  }

  Future<void> _onGetForwardedSms(
    GetForwardedSmsRequested event,
    Emitter<ForwardedSmsState> emit,
  ) async {
    emit(ForwardedSmsLoading());
    await _emitHistory(emit);
  }

  Future<void> _onSaveForwardedSms(
    SaveForwardedSmsRequested event,
    Emitter<ForwardedSmsState> emit,
  ) async {
    emit(ForwardedSmsLoading());

    if (await saveForwardedSms(event.record) case Err(:final failure)) {
      emit(ForwardedSmsFailure(failure));
      return;
    }
    await _emitHistory(emit);
  }

  Future<void> _onDeleteForwardedSms(
    DeleteForwardedSmsRequested event,
    Emitter<ForwardedSmsState> emit,
  ) async {
    emit(ForwardedSmsLoading());

    if (await deleteForwardedSms(event.record) case Err(:final failure)) {
      emit(ForwardedSmsFailure(failure));
      return;
    }
    await _emitHistory(emit);
  }

  /// Re-reads the history after any change.
  ///
  /// The repository already turns timeouts and backend errors into a
  /// `Failure`, so there is nothing to catch here and nothing to stringify:
  /// this used to emit `e.toString()` straight to the screen (audit H2).
  Future<void> _emitHistory(Emitter<ForwardedSmsState> emit) async {
    switch (await getForwardedSms()) {
      case Ok(:final value):
        emit(ForwardedSmsLoaded(value));
      case Err(:final failure):
        emit(ForwardedSmsFailure(failure));
    }
  }
}
