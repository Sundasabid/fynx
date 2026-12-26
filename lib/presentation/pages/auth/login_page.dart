import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/forms/server_field_errors.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import 'widgets/auth_prompt.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  /// The field names this form owns, in the spelling the API uses. Anything
  /// the server faults outside this set has no input to sit under, so it is
  /// shown as a general message instead of being swallowed.
  static const _handledFields = {'email', 'password'};

  bool _obscurePassword = true;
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
    // Pre-fill last used email
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final settings = context.read<SettingsService>();
      final lastEmail = await settings.getLastEmail();
      if (lastEmail != null && lastEmail.isNotEmpty && mounted) {
        _emailController.text = lastEmail;
      }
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

  /// Puts a failure where the user can act on it.
  ///
  /// Field messages go under their fields; anything left over — a network
  /// problem, wrong credentials, or a field this form does not show — goes to
  /// a toast, because there is nowhere better for it.
  void _showFailure(AuthState state) {
    final errors = ServerFieldErrors.from(state.failure);

    if (errors.isNotEmpty) {
      setState(() => _serverErrors = errors);
    }

    final leftover = errors.unmatched(_handledFields);
    if (errors.isEmpty || leftover.isNotEmpty) {
      AppToast.error(
        context,
        leftover.isNotEmpty
            ? leftover.first
            : state.errorMessage ?? 'Something went wrong. Try again.',
      );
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
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Stack(
        children: [
          // Background Poly Pattern (Simulated with CustomPainter)
          Positioned.fill(
            child: CustomPaint(painter: _PolyBackgroundPainter()),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const SizedBox(height: 40),

                  // App Icon — logo.png already has its own rounded-square
                  // card, texture, and shadow baked in, so it's shown
                  // directly with just an external ambient glow rather
                  // than wrapped in a second decorative box.
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.neon.withValues(alpha: 0.2),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 100,
                      height: 100,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 40,
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Title
                  Text(
                    "FYNX",
                    style: textTheme.headlineLarge?.copyWith(
                      color: AppColors.neon,
                      letterSpacing: 4,
                      fontSize: 42,
                      fontWeight: FontWeight.w900,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Subtitle
                  Text(
                    "Your personal finance companion.",
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.textOnDarkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 48),

                  // Form Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131A21),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: const Color(0xFF1E272E)),
                    ),
                    child: Form(
                      key: _formKey,
                      // Messages appear as the user moves through the form,
                      // not only after a failed submit.
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Email", context),
                          _inputField(
                            hint: "name@example.com",
                            icon: Icons.email_rounded,
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.username],
                            textInputAction: TextInputAction.next,
                            onSubmitted: () => _passwordFocus.requestFocus(),
                            validator: Validators.email,
                            serverError: _serverErrors['email'],
                            onChanged: () => _clearServerError('email'),
                          ),
                          const SizedBox(height: 24),
                          _label("Password", context),
                          _inputField(
                            hint: "••••••••••••",
                            icon: Icons.lock_rounded,
                            isPassword: true,
                            controller: _passwordController,
                            focusNode: _passwordFocus,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            onSubmitted: _submit,
                            // Only that one was typed. An account made before
                            // today's strength rules must still be able to sign
                            // in, and telling someone their real password is too
                            // weak at this screen helps nobody.
                            validator: Validators.passwordGiven,
                            serverError: _serverErrors['password'],
                            onChanged: () => _clearServerError('password'),
                          ),

                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                context.push(Routes.forgotPassword);
                              },
                              child: const Text(
                                "Forgot Password?",
                                style: TextStyle(
                                  color: AppColors.neon,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Login Button
                          SizedBox(
                            width: double.infinity,
                            height: 60,
                            child: BlocConsumer<AuthBloc, AuthState>(
                              listener: (context, state) {
                                if (state.status == AuthStatus.unverified) {
                                  // Credentials travel in memory, never in a
                                  // path or query string.
                                  context.push(
                                    Routes.verifyEmail,
                                    extra: VerifyEmailArgs(
                                      email:
                                          state.email ??
                                          _emailController.text.trim(),
                                      password: _passwordController.text,
                                    ),
                                  );
                                } else if (state.status == AuthStatus.error) {
                                  _showFailure(state);
                                }
                              },
                              builder: (context, state) {
                                if (state.status == AuthStatus.loading) {
                                  return const Center(
                                    child: CircularProgressIndicator(
                                      color: AppColors.neon,
                                    ),
                                  );
                                }
                                return ElevatedButton(
                                  onPressed: _submit,
                                  child: const Text("Continue"),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 32),

                          // Divider
                          Row(
                            children: [
                              Expanded(
                                child: Divider(
                                  color: Colors.white.withValues(alpha: 0.1),
                                ),
                              ),
                              // Flexible, because at a large system font this
                              // label alone is wider than a small phone's card,
                              // and the Expanded rules on either side cannot
                              // shrink past zero to make room for it.
                              Flexible(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Text(
                                    "Or continue with",
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.textOnDarkMuted,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(
                                  color: Colors.white.withValues(alpha: 0.1),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 24),

                          // Google Login
                          SizedBox(
                            width: double.infinity,
                            height: 60,
                            child: OutlinedButton(
                              onPressed: () {
                                AppToast.info(
                                  context,
                                  'Google Sign-In coming soon!',
                                );
                              },
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.g_mobiledata_rounded,
                                    size: 32,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  // Flexible, because at a large system font
                                  // this label is wider than a small phone's
                                  // button (CLAUDE.md §11).
                                  Flexible(
                                    child: Text(
                                      "Google Account",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleMedium?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),

                  AuthPrompt(
                    question: "Don't have an account?",
                    actionLabel: "Sign Up",
                    onAction: () => context.push(Routes.signup),
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _label(String text, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.textOnDarkMuted,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _inputField({
    required String hint,
    required IconData icon,
    required FormFieldValidator<String> validator,
    required VoidCallback onChanged,

    /// What the server said about this field, shown in place of whatever the
    /// local rule would have said.
    String? serverError,
    bool isPassword = false,
    TextEditingController? controller,
    FocusNode? focusNode,
    TextInputType? keyboardType,
    Iterable<String>? autofillHints,
    TextInputAction? textInputAction,
    VoidCallback? onSubmitted,
  }) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      validator: validator,
      onChanged: (_) => onChanged(),
      onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      obscureText: isPassword ? _obscurePassword : false,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        errorText: serverError,
        prefixIcon: Icon(icon, size: 22),

        suffixIcon: isPassword
            ? IconButton(
                // An icon-only control needs a spoken name, and the name has
                // to say what tapping it does next (CLAUDE.md §11).
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              )
            : null,
      ),
    );
  }
}

class _PolyBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final path = Path();

    // Simple poly line pattern
    for (var i = 0; i < size.width; i += 40) {
      path.moveTo(i.toDouble(), 0);
      path.lineTo(size.width, size.height - i);

      path.moveTo(0, i.toDouble());
      path.lineTo(size.width - i, size.height);
    }

    canvas.drawPath(path, paint);

    // Add a dark overlay gradient
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final gradient = RadialGradient(
      center: const Alignment(0, -0.5),
      radius: 1.2,
      colors: [AppColors.neon.withValues(alpha: 0.05), Colors.transparent],
    );
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
