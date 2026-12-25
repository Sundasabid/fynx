import 'dart:async';

import 'package:penny/core/error/result.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/domain/repositories/auth_repository.dart';

/// A base [AuthRepository] fake for bloc tests.
///
/// Every method throws until a test overrides it, so each test writes only
/// the behaviour it actually exercises, and a new repository method needs
/// adding in one place rather than in every test file.
class FakeAuthRepositoryBase implements AuthRepository {
  final _controller = StreamController<UserEntity>.broadcast();

  /// Pushes a user onto the [user] stream, exactly when the test wants it.
  void emitUser(UserEntity u) => _controller.add(u);

  @override
  Stream<UserEntity> get user => _controller.stream;

  @override
  Future<Result<UserEntity>> signUp({
    required String email,
    required String password,
    required String fullName,
  }) => throw UnimplementedError();

  @override
  Future<Result<void>> signIn({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<Result<void>> signOut() => throw UnimplementedError();

  @override
  Future<Result<void>> updateFinancialProfile({
    int? monthlyIncomeMinor,
    String? currency,
  }) => throw UnimplementedError();

  @override
  Future<Result<void>> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? bio,
  }) => throw UnimplementedError();

  @override
  Future<Result<void>> updatePreferences({
    String? currency,
    bool? autoScanReceipts,
    bool? pushNotifications,
    bool? emailReports,
  }) => throw UnimplementedError();

  @override
  Future<Result<void>> awardOnyxPoints({
    required String reason,
    required String challengeId,
  }) => throw UnimplementedError();

  @override
  Future<Result<void>> revokeAllSessions() => throw UnimplementedError();

  @override
  Future<Result<void>> updateEmail({
    required String newEmail,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<Result<void>> sendPasswordResetEmail(String email) =>
      throw UnimplementedError();

  @override
  Future<Result<void>> resendVerificationEmail({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  void dispose() => _controller.close();
}
