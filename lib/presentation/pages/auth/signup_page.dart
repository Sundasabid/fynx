import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

import '../../../core/forms/form_failure.dart';
import '../../../core/forms/server_field_errors.dart';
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

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  /// The field names this form owns, spelled as the API spells them.
  static const _handledFields = {'fullName', 'email', 'password'};

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  ServerFieldErrors _serverErrors = const ServerFieldErrors();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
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
      case AuthStatus.signupSuccess:
        context.pushReplacement(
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
          fallbackMessage: 'Could not create your account.',
        );
        if (errors.isNotEmpty) setState(() => _serverErrors = errors);
      case _:
        break;
    }
  }

  void _submit() {
    // Nothing leaves the device until the form is sound: the messages belong
    // under the fields, and a round trip for a blank field is wasted.
    if (!(_formKey.currentState?.validate() ?? false)) return;

    context.read<AuthBloc>().add(
      AuthSignupRequested(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        fullName: _nameController.text.trim(),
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
            const SizedBox(height: 30),
            const AuthMasthead(tagline: 'Join the elite savers.'),
            const SizedBox(height: 32),
            AuthCard(
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AuthField(
                      label: 'Full Name',
                      hint: 'John Doe',
                      icon: Icons.person_rounded,
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.next,
                      onSubmitted: _emailFocus.requestFocus,
                      validator: (v) => Validators.name(v, label: 'Your name'),
                      serverError: _serverErrors['fullName'],
                      onChanged: () => _clearServerError('fullName'),
                    ),
                    const SizedBox(height: 20),
                    AuthField(
                      label: 'Email',
                      hint: 'name@example.com',
                      icon: Icons.email_rounded,
                      controller: _emailController,
                      focusNode: _emailFocus,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.newUsername],
                      textInputAction: TextInputAction.next,
                      onSubmitted: _passwordFocus.requestFocus,
                      validator: Validators.email,
                      serverError: _serverErrors['email'],
                      onChanged: () => _clearServerError('email'),
                    ),
                    const SizedBox(height: 20),
                    AuthField(
                      label: 'Password',
                      hint: '\u2022' * 12,
                      icon: Icons.lock_rounded,
                      obscurable: true,
                      controller: _passwordController,
                      focusNode: _passwordFocus,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      onSubmitted: _confirmFocus.requestFocus,
                      validator: Validators.newPassword,
                      serverError: _serverErrors['password'],
                      onChanged: () {
                        _clearServerError('password');
                        // The confirmation's verdict depends on this value,
                        // so it has to be judged again.
                        _formKey.currentState?.validate();
                      },
                    ),
                    const SizedBox(height: 20),
                    AuthField(
                      label: 'Confirm Password',
                      hint: '\u2022' * 12,
                      icon: Icons.lock_rounded,
                      obscurable: true,
                      controller: _confirmPasswordController,
                      focusNode: _confirmFocus,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.done,
                      onSubmitted: _submit,
                      // Local only: the server never sees this field, so
                      // there is no server message to guard against.
                      validator: (v) => Validators.matchesPassword(
                        v,
                        _passwordController.text,
                      ),
                    ),
                    const SizedBox(height: 32),
                    AuthSubmitButton(
                      label: 'Create Account',
                      busyLabel: 'Creating your account',
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 32),
                    const AuthDivider(label: 'Or sign up with'),
                    const SizedBox(height: 24),
                    const GoogleAuthButton(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            AuthPrompt(
              question: 'Already have an account?',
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
