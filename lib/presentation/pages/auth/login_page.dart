import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

import '../../../config/themes/app_colors.dart';
import '../../../core/forms/form_failure.dart';
import '../../../core/forms/server_field_errors.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/utils/validators.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import 'widgets/auth_backdrop.dart';
import 'widgets/auth_card.dart';
import 'widgets/auth_divider.dart';
import 'widgets/auth_field.dart';
import 'widgets/auth_masthead.dart';
import 'widgets/auth_prompt.dart';
import 'widgets/auth_submit_button.dart';
import 'widgets/google_auth_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  /// The field names this form owns, in the spelling the API uses.
  static const _handledFields = {'email', 'password'};

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  /// What the server said about particular fields, cleared per field as the
  /// user edits it.
  ServerFieldErrors _serverErrors = const ServerFieldErrors();

  @override
  void initState() {
    super.initState();
    // Pre-fill the address used last time, so the usual case is one field and
    // a tap. It is a saved preference, not a credential: the password is
    // never remembered.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final lastEmail = await context.read<SettingsService>().getLastEmail();
      if (!mounted || lastEmail == null || lastEmail.isEmpty) return;
      _emailController.text = lastEmail;
      // The one field still to fill takes the cursor.
      _passwordFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// Drops the server's message for [field] once its value changes, because a
  /// message about the old value is no longer an answer about this one.
  void _clearServerError(String field) {
    if (_serverErrors[field] == null) return;
    setState(() => _serverErrors = _serverErrors.without(field));
  }

  void _onAuthState(BuildContext context, AuthState state) {
    switch (state.status) {
      case AuthStatus.unverified:
        // Credentials travel in memory, never in a path or query string.
        context.push(
          Routes.verifyEmail,
          extra: VerifyEmailArgs(
            email: state.email ?? _emailController.text.trim(),
            password: _passwordController.text,
          ),
        );
      case AuthStatus.error:
        final errors = routeFormFailure(
          context,
          failure: state.failure,
          handledFields: _handledFields,
          fallbackMessage: 'Something went wrong. Try again.',
        );
        if (errors.isNotEmpty) setState(() => _serverErrors = errors);
      case _:
        break;
    }
  }

  void _submit() {
    // The form validates first, so a blank or malformed value never costs a
    // round trip, and the message lands under the field rather than in a
    // toast the user has to read and then look away from.
    if (!(_formKey.currentState?.validate() ?? false)) return;

    context.read<AuthBloc>().add(
      AuthLoginRequested(
        _emailController.text.trim(),
        _passwordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // No listenWhen: bloc already drops a repeat of the same state, and two
    // different failures in a row must each be reported.
    return BlocListener<AuthBloc, AuthState>(
      listener: _onAuthState,
      child: AuthBackdrop(
        child: Column(
          children: [
            const SizedBox(height: 40),
            const AuthMasthead(tagline: 'Your personal finance companion.'),
            const SizedBox(height: 48),
            AuthCard(
              child: Form(
                key: _formKey,
                // Messages appear as the user moves through the form, not
                // only after a failed submit.
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AuthField(
                      label: 'Email',
                      hint: 'name@example.com',
                      icon: Icons.email_rounded,
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      onSubmitted: _passwordFocus.requestFocus,
                      validator: Validators.email,
                      serverError: _serverErrors['email'],
                      onChanged: () => _clearServerError('email'),
                    ),
                    const SizedBox(height: 24),
                    AuthField(
                      label: 'Password',
                      hint: '\u2022' * 12,
                      icon: Icons.lock_rounded,
                      obscurable: true,
                      controller: _passwordController,
                      focusNode: _passwordFocus,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onSubmitted: _submit,
                      // Only that one was typed. An account made before
                      // today's strength rules must still be able to sign in,
                      // and telling someone their real password is too weak
                      // at this screen helps nobody.
                      validator: Validators.passwordGiven,
                      serverError: _serverErrors['password'],
                      onChanged: () => _clearServerError('password'),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => context.push(Routes.forgotPassword),
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(
                            color: AppColors.neon,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AuthSubmitButton(
                      label: 'Continue',
                      busyLabel: 'Signing in',
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 32),
                    const AuthDivider(label: 'Or continue with'),
                    const SizedBox(height: 24),
                    const GoogleAuthButton(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 40),
            AuthPrompt(
              question: "Don't have an account?",
              actionLabel: 'Sign Up',
              onAction: () => context.push(Routes.signup),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
