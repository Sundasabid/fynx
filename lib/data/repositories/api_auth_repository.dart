import 'package:uuid/uuid.dart';

import '../../core/error/result.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../error/dio_error_mapper.dart';

/// [AuthRepository] over the REST API.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._remote, {Uuid uuid = const Uuid()})
    : _uuid = uuid;

  final AuthRemoteDataSource _remote;
  final Uuid _uuid;

  @override
  Stream<UserEntity> get user {
    // Signed out is `UserEntity.empty`, not an absent event: the router and
    // the dashboard both switch on it, and a stream that simply goes quiet
    // would leave them on whatever they last showed.
    return _remote
        .watch()
        .map((dto) => dto?.toEntity() ?? UserEntity.empty)
        .handleError(
          (Object error, StackTrace stackTrace) =>
              Error.throwWithStackTrace(DioErrorMapper.map(error), stackTrace),
        );
  }

  @override
  Future<Result<UserEntity>> signUp({
    required String email,
    required String password,
    required String fullName,
  }) {
    return DioErrorMapper.guard(() async {
      final dto = await _remote.signUp(
        // The app generates the id, as it does for every record it creates,
        // so the account and anything made against it agree from the start
        // (BACKEND_CONTRACT.md §1.4).
        id: _uuid.v4(),
        email: email.trim(),
        password: password,
        fullName: fullName.trim(),
      );
      return dto.toEntity();
    });
  }

  @override
  Future<Result<void>> signIn({
    required String email,
    required String password,
  }) {
    // An unverified account comes back as a 403 with `email_not_verified`,
    // which DioErrorMapper turns into EmailNotVerifiedFailure — that is what
    // the login screen keys its "resend" state off.
    return DioErrorMapper.guard(
      () => _remote.signIn(email: email.trim(), password: password),
    );
  }

  @override
  Future<Result<void>> signOut() => DioErrorMapper.guard(_remote.signOut);

  @override
  Future<Result<void>> revokeAllSessions() =>
      DioErrorMapper.guard(_remote.revokeAllSessions);

  @override
  Future<Result<void>> updateFinancialProfile({
    int? monthlyIncomeMinor,
    String? currency,
  }) {
    if (monthlyIncomeMinor == null && currency == null) {
      return _nothingToDo();
    }
    return DioErrorMapper.guard(
      () => _remote.patch('/me/financial-profile', {
        'monthlyIncomeMinor': monthlyIncomeMinor,
        'currency': currency,
      }),
    );
  }

  @override
  Future<Result<void>> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? bio,
  }) {
    if (fullName == null && phoneNumber == null && bio == null) {
      return _nothingToDo();
    }
    return DioErrorMapper.guard(
      () => _remote.patch('/me', {
        // One name for one thing: `fullName`, never `displayName`. The
        // profile screen used to write one and the read looked for the
        // other, so a saved name never came back (audit H3).
        'fullName': fullName?.trim(),
        'phoneNumber': phoneNumber?.trim(),
        'bio': bio?.trim(),
      }),
    );
  }

  @override
  Future<Result<void>> updatePreferences({
    String? currency,
    bool? autoScanReceipts,
    bool? pushNotifications,
    bool? emailReports,
  }) {
    if (currency == null &&
        autoScanReceipts == null &&
        pushNotifications == null &&
        emailReports == null) {
      return _nothingToDo();
    }
    return DioErrorMapper.guard(
      () => _remote.patch('/me/preferences', {
        'currency': currency,
        'autoScanReceipts': autoScanReceipts,
        'pushNotifications': pushNotifications,
        'emailReports': emailReports,
      }),
    );
  }

  @override
  Future<Result<void>> awardOnyxPoints({
    required String reason,
    required String challengeId,
  }) {
    return DioErrorMapper.guard(
      () => _remote.awardOnyxPoints(reason: reason, challengeId: challengeId),
    );
  }

  @override
  Future<Result<void>> updateEmail({
    required String newEmail,
    required String password,
  }) {
    return DioErrorMapper.guard(
      () => _remote.updateEmail(newEmail: newEmail.trim(), password: password),
    );
  }

  @override
  Future<Result<void>> sendPasswordResetEmail(String email) {
    // Succeeds for any well-formed address whether or not an account exists,
    // so the response cannot be used to enumerate registered emails.
    return DioErrorMapper.guard(
      () => _remote.sendPasswordResetEmail(email.trim()),
    );
  }

  @override
  Future<Result<void>> resendVerificationEmail({
    required String email,
    required String password,
  }) {
    return DioErrorMapper.guard(
      () => _remote.resendVerificationEmail(
        email: email.trim(),
        password: password,
      ),
    );
  }

  /// No fields given: nothing to send, and nothing went wrong.
  ///
  /// `Ok`, not an error. The only way to reach this is a Save pressed on a
  /// form nobody edited, and the right answer to that is silence, not a
  /// message saying the save failed. It also saves a round trip whose body
  /// would have been `{}`.
  Future<Result<void>> _nothingToDo() async => const Ok(null);
}
