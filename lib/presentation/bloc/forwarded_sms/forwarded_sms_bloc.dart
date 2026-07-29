import 'package:flutter_bloc/flutter_bloc.dart';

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
    try {
      final records = await getForwardedSms();
      emit(ForwardedSmsLoaded(records));
    } catch (e) {
      emit(ForwardedSmsFailure(e.toString()));
    }
  }

  Future<void> _onSaveForwardedSms(
    SaveForwardedSmsRequested event,
    Emitter<ForwardedSmsState> emit,
  ) async {
    emit(ForwardedSmsLoading());
    try {
      await saveForwardedSms(event.record);
      final records = await getForwardedSms();
      emit(ForwardedSmsLoaded(records));
    } catch (e) {
      emit(ForwardedSmsFailure(e.toString()));
    }
  }

  Future<void> _onDeleteForwardedSms(
    DeleteForwardedSmsRequested event,
    Emitter<ForwardedSmsState> emit,
  ) async {
    emit(ForwardedSmsLoading());
    try {
      await deleteForwardedSms(event.record);
      final records = await getForwardedSms();
      emit(ForwardedSmsLoaded(records));
    } catch (e) {
      emit(ForwardedSmsFailure(e.toString()));
    }
  }
}
