import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../core/forms/form_failure.dart';
import '../../../core/forms/server_field_errors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import 'widgets/auth_backdrop.dart';
import 'widgets/auth_card.dart';
import 'widgets/auth_field.dart';
import 'widgets/auth_prompt.dart';
import 'widgets/auth_submit_button.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const _handledFields = {'email'};

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  /// The address the link went to, kept separately from the controller: the
  /// confirmation names it, and the controller is still live behind the
  /// "try again" path.
  String? _sentTo;

  ServerFieldErrors _serverErrors = const ServerFieldErrors();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _sendResetEmail() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    context.read<AuthBloc>().add(
      AuthForgotPasswordRequested(_emailController.text.trim()),
    );
  }

  void _onAuthState(BuildContext context, AuthState state) {
    switch (state.status) {
      case AuthStatus.passwordResetSuccess:
        setState(() => _sentTo = state.email ?? _emailController.text.trim());
      case AuthStatus.error:
        final errors = routeFormFailure(
          context,
          failure: state.failure,
          handledFields: _handledFields,
          fallbackMessage: 'Could not send the reset link.',
        );
        if (errors.isNotEmpty) setState(() => _serverErrors = errors);
      case _:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;

    return BlocListener<AuthBloc, AuthState>(
      listener: _onAuthState,
      child: AuthBackdrop(
        child: Column(
          children: [
            const SizedBox(height: 32),
            const Align(
              alignment: Alignment.centerLeft,
              child: PennyBackButton(),
            ),
            const SizedBox(height: 40),
            _ResetBadge(sent: sentTo != null),
            const SizedBox(height: 28),
            Text(
              sentTo == null ? 'Forgot Password?' : 'Check Your Email',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              sentTo == null
                  ? 'No worries. Enter your registered email address and '
                        "we'll send you a reset link."
                  : "We've sent a password reset link to:\n$sentTo\n\n"
                        'Check your inbox, and your spam folder.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.6),
                height: 1.6,
              ),
            ),
            const SizedBox(height: 40),
            if (sentTo == null)
              AuthCard(
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AuthField(
                        label: 'Email Address',
                        hint: 'name@example.com',
                        icon: Icons.email_rounded,
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.done,
                        onSubmitted: _sendResetEmail,
                        validator: Validators.email,
                        serverError: _serverErrors['email'],
                        onChanged: () {
                          if (_serverErrors['email'] == null) return;
                          setState(
                            () =>
                                _serverErrors = _serverErrors.without('email'),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      AuthSubmitButton(
                        label: 'Send Reset Link',
                        busyLabel: 'Sending the reset link',
                        onPressed: _sendResetEmail,
                      ),
                    ],
                  ),
                ),
              )
            else
              TextButton(
                onPressed: () => setState(() => _sentTo = null),
                child: const Text(
                  "Didn't receive it? Try again",
                  style: TextStyle(
                    color: AppColors.neon,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(height: 32),
            AuthPrompt(
              question: 'Remember your password?',
              actionLabel: 'Log In',
              onAction: () => Navigator.pop(context),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

/// The glowing badge above the title: a padlock before the link is sent, an
/// opened envelope after.
class _ResetBadge extends StatelessWidget {
  const _ResetBadge({required this.sent});

  final bool sent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.neon.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.neon.withValues(alpha: 0.15),
            blurRadius: 30,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Icon(
        sent ? Icons.mark_email_read_rounded : Icons.lock_reset_rounded,
        color: AppColors.neon,
        size: 36,
      ),
    );
  }
}
