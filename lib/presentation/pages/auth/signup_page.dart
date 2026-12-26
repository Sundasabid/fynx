import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/forms/server_field_errors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import '../../bloc/auth/auth_bloc.dart';
import 'widgets/auth_prompt.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  /// The field names this form owns, spelled as the API spells them. A fault
  /// on anything else has no input to sit under and is shown as a general
  /// message rather than dropped.
  static const _handledFields = {'fullName', 'email', 'password'};

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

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

  /// Field messages go under their fields; whatever is left over goes to a
  /// toast, because there is nowhere better for it.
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
            : state.errorMessage ?? 'Could not create your account.',
      );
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
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Stack(
        children: [
          // Background Poly Pattern
          Positioned.fill(
            child: CustomPaint(painter: _PolyBackgroundPainter()),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const SizedBox(height: 30),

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

                  Text(
                    "Join the elite savers.",
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.textOnDarkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 32),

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
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Full Name", context),
                          _inputField(
                            hint: "John Doe",
                            icon: Icons.person_rounded,
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            textInputAction: TextInputAction.next,
                            onSubmitted: () => _emailFocus.requestFocus(),
                            validator: (v) =>
                                Validators.name(v, label: 'Your name'),
                            serverError: _serverErrors['fullName'],
                            onChanged: () => _clearServerError('fullName'),
                          ),
                          const SizedBox(height: 20),
                          _label("Email", context),
                          _inputField(
                            hint: "name@example.com",
                            icon: Icons.email_rounded,
                            controller: _emailController,
                            focusNode: _emailFocus,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.newUsername],
                            textInputAction: TextInputAction.next,
                            onSubmitted: () => _passwordFocus.requestFocus(),
                            validator: Validators.email,
                            serverError: _serverErrors['email'],
                            onChanged: () => _clearServerError('email'),
                          ),
                          const SizedBox(height: 20),
                          _label("Password", context),
                          _inputField(
                            hint: "••••••••••••",
                            icon: Icons.lock_rounded,
                            isPassword: true,
                            controller: _passwordController,
                            focusNode: _passwordFocus,
                            autofillHints: const [AutofillHints.newPassword],
                            textInputAction: TextInputAction.next,
                            onSubmitted: () => _confirmFocus.requestFocus(),
                            validator: Validators.newPassword,
                            serverError: _serverErrors['password'],
                            onChanged: () {
                              _clearServerError('password');
                              // The confirmation's verdict depends on this
                              // value, so it has to be judged again.
                              _formKey.currentState?.validate();
                            },
                          ),
                          const SizedBox(height: 20),
                          _label("Confirm Password", context),
                          _inputField(
                            hint: "••••••••••••",
                            icon: Icons.lock_rounded,
                            isPassword: true,
                            isConfirmPassword: true,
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
                            onChanged: () {},
                          ),

                          const SizedBox(height: 32),

                          // Sign Up Button
                          SizedBox(
                            width: double.infinity,
                            height: 60,
                            child: BlocConsumer<AuthBloc, AuthState>(
                              listener: (context, state) {
                                if (state.status == AuthStatus.error) {
                                  _showFailure(state);
                                } else if (state.status ==
                                    AuthStatus.signupSuccess) {
                                  context.pushReplacement(
                                    Routes.verifyEmail,
                                    extra: VerifyEmailArgs(
                                      email:
                                          state.email ??
                                          _emailController.text.trim(),
                                      password: _passwordController.text,
                                    ),
                                  );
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
                                  child: const Text("Create Account"),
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
                                    "Or sign up with",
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

                          // Google Sign Up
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

                  const SizedBox(height: 32),

                  AuthPrompt(
                    question: "Already have an account?",
                    actionLabel: "Log In",
                    onAction: () => Navigator.pop(context),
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
    bool isConfirmPassword = false,
    TextEditingController? controller,
    FocusNode? focusNode,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    Iterable<String>? autofillHints,
    TextInputAction? textInputAction,
    VoidCallback? onSubmitted,
  }) {
    final bool obscure = isPassword
        ? (isConfirmPassword ? _obscureConfirmPassword : _obscurePassword)
        : false;

    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      validator: validator,
      onChanged: (_) => onChanged(),
      onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        errorText: serverError,
        prefixIcon: Icon(icon, size: 22),
        suffixIcon: isPassword
            ? IconButton(
                // An icon-only control needs a spoken name that says what
                // tapping it will do (CLAUDE.md §11).
                tooltip: obscure ? 'Show password' : 'Hide password',
                icon: Icon(
                  obscure
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 20,
                ),
                onPressed: () {
                  setState(() {
                    if (isConfirmPassword) {
                      _obscureConfirmPassword = !_obscureConfirmPassword;
                    } else {
                      _obscurePassword = !_obscurePassword;
                    }
                  });
                },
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
    for (var i = 0; i < size.width; i += 40) {
      path.moveTo(i.toDouble(), 0);
      path.lineTo(size.width, size.height - i);
      path.moveTo(0, i.toDouble());
      path.lineTo(size.width - i, size.height);
    }
    canvas.drawPath(path, paint);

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

class VerifyEmailScreen extends StatelessWidget {
  final String email;
  final String password;
  const VerifyEmailScreen({
    super.key,
    required this.email,
    required this.password,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _PolyBackgroundPainter()),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1C252E),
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
                  const Text(
                    "Verify Your Email",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    "We've sent a verification link to:\n$email\n\nPlease check your inbox and click the link to activate your account.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 14,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        // Just trigger a login, which will re-evaluate emailVerified
                        context.read<AuthBloc>().add(
                          AuthLoginRequested(email, password),
                        );
                      },
                      child: const Text(
                        "I've Verified",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: OutlinedButton(
                      onPressed: () {
                        context.read<AuthBloc>().add(
                          AuthResendVerificationRequested(email, password),
                        );
                        AppToast.success(context, 'Verification email resent!');
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: AppColors.neon.withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Text(
                        "Resend Email",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neon,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                    child: Text(
                      "Go to Login",
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
