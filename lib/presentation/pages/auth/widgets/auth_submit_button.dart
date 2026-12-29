import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../bloc/auth/auth_bloc.dart';
import '../../../bloc/auth/auth_state.dart';

/// The primary action on an auth form: a button, or a spinner while the
/// request it started is in flight.
///
/// It reads the one thing it needs — whether [AuthBloc] is busy — through
/// `context.select`, so it rebuilds when that flips and not on every other
/// change to the session state. Login and Sign Up each used to wrap this in a
/// `BlocConsumer`, which rebuilt the button for any emission at all.
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    required this.label,
    required this.busyLabel,
    required this.onPressed,
    super.key,
  });

  final String label;

  /// What a screen reader says while the request runs, such as "Signing in".
  final String busyLabel;

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isBusy = context.select(
      (AuthBloc bloc) => bloc.state.status == AuthStatus.loading,
    );

    return SizedBox(
      width: double.infinity,
      height: 60,
      child: isBusy
          ? Center(
              child: CircularProgressIndicator(
                color: AppColors.neon,
                semanticsLabel: busyLabel,
              ),
            )
          : ElevatedButton(onPressed: onPressed, child: Text(label)),
    );
  }
}
