import 'package:bloc_test/bloc_test.dart';
import 'package:penny/domain/entities/user.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';

/// A stand-in [AuthBloc] for a screen that only reads the signed-in user.
class FakeAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

/// An [AuthBloc] holding a signed-in account.
///
/// Every widget that shows an amount reads the account's currency from here
/// (audit H18), so a screen with money on it needs one of these above it —
/// which is how the app is built: `main.dart` provides [AuthBloc] above
/// `MaterialApp`.
FakeAuthBloc signedInAccount({
  String currency = 'PKR',
  int onyxPoints = 0,
  String? fullName,
}) {
  final bloc = FakeAuthBloc();
  whenListen(
    bloc,
    const Stream<AuthState>.empty(),
    initialState: AuthState.authenticated(
      UserEntity(
        id: 'u1',
        email: 'someone@example.com',
        fullName: fullName,
        currency: currency,
        onyxPoints: onyxPoints,
      ),
    ),
  );
  return bloc;
}
