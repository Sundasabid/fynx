import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import 'widgets/auth_backdrop.dart';

/// What this screen last asked the session for.
///
/// It has to remember, because both answers look the same. "I've verified"
/// runs a sign-in, which comes back as `AuthState.unverified` when the address
/// still is not verified; "Resend" comes back as `AuthState.unverified` too,
/// on success. Same state, opposite news — so the screen keeps the question
/// and reads the answer against it.
enum _VerifyAction { none, recheck, resend }

/// The screen a new account lands on until its address is verified.
///
/// It used to live at the foot of signup_page.dart with two faults. "Resend
/// Email" showed a success toast the instant it was tapped, before the request
/// had been made, so it said the mail had been sent even when sending failed
/// and the real error never appeared. And "I've Verified" fired a sign-in with
/// nothing to show for it: a still-unverified address re-emits the same state
/// the screen is already in, so tapping it looked like a dead button. Both
/// stayed enabled while a request was in flight, so a few impatient taps sent
/// a few emails.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    required this.email,
    required this.password,
    super.key,
  });

  final String email;

  /// Held in memory only, to re-attempt the sign-in and to authorise a resend.
  /// It is never written anywhere or put in a route.
  final String password;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  _VerifyAction _asked = _VerifyAction.none;

  void _recheck() {
    setState(() => _asked = _VerifyAction.recheck);
    context.read<AuthBloc>().add(
      AuthLoginRequested(widget.email, widget.password),
    );
  }

  void _resend() {
    setState(() => _asked = _VerifyAction.resend);
    context.read<AuthBloc>().add(
      AuthResendVerificationRequested(widget.email, widget.password),
    );
  }

  void _onAuthState(BuildContext context, AuthState state) {
    if (state.status == AuthStatus.loading) return;

    final asked = _asked;
    setState(() => _asked = _VerifyAction.none);

    // A verified address signs in, and the router's redirect takes the user
    // on from here; there is nothing for this screen to say about it.
    if (state.status == AuthStatus.authenticated) return;

    if (state.status == AuthStatus.error) {
      AppToast.error(
        context,
        state.errorMessage ?? 'Could not reach the server. Try again.',
      );
      return;
    }

    switch (asked) {
      case _VerifyAction.recheck:
        AppToast.info(
          context,
          'That address is still unverified. Open the link in the email '
          'first, then try again.',
        );
      case _VerifyAction.resend:
        AppToast.success(context, 'Verification email sent.');
      case _VerifyAction.none:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = context.select(
      (AuthBloc bloc) => bloc.state.status == AuthStatus.loading,
    );
    final textTheme = Theme.of(context).textTheme;

    return BlocListener<AuthBloc, AuthState>(
      listener: _onAuthState,
      child: AuthBackdrop(
        centerVertically: true,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 24),
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.darkCard,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppColors.neon.withValues(alpha: 0.3),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.neon.withValues(alpha: 0.2),
                    blurRadius: 40,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: const Icon(
                Icons.mark_email_unread_rounded,
                color: AppColors.neon,
                size: 48,
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Verify Your Email',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "We've sent a verification link to:\n${widget.email}\n\n"
              'Open it to activate your account, then come back and tap '
              "I've Verified.",
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.6),
                height: 1.7,
              ),
            ),
            const SizedBox(height: 32),
            _VerifyButton(
              label: "I've Verified",
              busyLabel: 'Checking',
              isBusy: isBusy && _asked == _VerifyAction.recheck,
              // Disabled whichever request is running, so a second tap cannot
              // start another one.
              onPressed: isBusy ? null : _recheck,
            ),
            const SizedBox(height: 16),
            _VerifyButton(
              label: 'Resend Email',
              busyLabel: 'Sending',
              isBusy: isBusy && _asked == _VerifyAction.resend,
              outlined: true,
              onPressed: isBusy ? null : _resend,
            ),
            const SizedBox(height: 24),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: Text(
                'Go to Login',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

/// One of the two full-width actions, showing a spinner in place of its label
/// while its own request is in flight.
class _VerifyButton extends StatelessWidget {
  const _VerifyButton({
    required this.label,
    required this.busyLabel,
    required this.isBusy,
    required this.onPressed,
    this.outlined = false,
  });

  final String label;
  final String busyLabel;
  final bool isBusy;
  final bool outlined;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final child = isBusy
        ? SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: outlined ? AppColors.neon : Colors.black,
              semanticsLabel: busyLabel,
            ),
          )
        : Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: outlined ? AppColors.neon : Colors.black,
            ),
          );

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: outlined
          ? OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.neon.withValues(alpha: 0.5)),
              ),
              child: child,
            )
          : ElevatedButton(onPressed: onPressed, child: child),
    );
  }
}
