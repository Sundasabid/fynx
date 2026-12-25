import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/forwarded_sms.dart';
import '../../domain/repositories/forwarded_sms_repository.dart';
import '../datasources/forwarded_sms_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/forwarded_sms_dto.dart';

/// [ForwardedSmsRepository] over the REST API.
class ApiForwardedSmsRepository implements ForwardedSmsRepository {
  const ApiForwardedSmsRepository(this._remote);

  final ForwardedSmsRemoteDataSource _remote;

  @override
  Future<Result<PageResult<ForwardedSmsEntity>>> getForwardedSmsPage(
    PageRequest request,
  ) {
    return DioErrorMapper.guard(() async {
      final page = await _remote.page(request);
      return PageResult<ForwardedSmsEntity>(
        items: [for (final dto in page.items) dto.toEntity()],
        nextCursor: page.nextCursor,
      );
    });
  }

  @override
  Future<Result<void>> saveForwardedSms(ForwardedSmsEntity record) {
    return DioErrorMapper.guard(
      () => _remote.save(ForwardedSmsDto.fromEntity(record)),
    );
  }

  @override
  Future<Result<void>> deleteForwardedSms(String id) =>
      DioErrorMapper.guard(() => _remote.remove(id));

  @override
  Future<Result<Map<String, dynamic>?>> parseWithAI(
    String rawText,
    List<String> availableCategories,
  ) {
    // `availableCategories` is ignored on purpose. It used to be the app's
    // own guard against the model inventing a category; the server now reads
    // this user's categories itself and clamps to them, which is both more
    // correct and not something a client can widen (audit H4). The parameter
    // stays until the Firestore implementation goes.
    return DioErrorMapper.guard(() async {
      final outcome = await _remote.parse(rawText);

      return switch (outcome) {
        SmsExtracted(:final record) => record,
        // A normal outcome, not a failure: most forwarded texts are adverts.
        SmsNotATransaction() => null,
        // The server read the message but refused what the model made of it.
        // The reasons go to the log; the user gets the app's own wording
        // (never-ignore rule 11).
        SmsRejected(:final problems) => throw ValidationFailure(
          message: "Fynx couldn't read an amount from that message.",
          debugDetail: 'parse rejected: ${problems.join('; ')}',
        ),
      };
    });
  }
}
