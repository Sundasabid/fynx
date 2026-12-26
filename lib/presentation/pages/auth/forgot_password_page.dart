import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/forms/server_field_errors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_icon_button.dart';
import 'widgets/auth_prompt.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const _handledFields = {'email'};

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _emailSent = false;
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
            : state.errorMessage ?? 'Could not send the reset link.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.error) {
          _showFailure(state);
        } else if (state.status == AuthStatus.passwordResetSuccess) {
          setState(() {
            _emailSent = true;
          });
        }
      },
      builder: (context, state) {
        final isLoading = state.status == AuthStatus.loading;
        return Scaffold(
          backgroundColor: AppColors.darkBg,
          body: Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _ForgotBgPainter())),
              SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: 32),

                      // Back button
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PennyBackButton(),
                      ),

                      const SizedBox(height: 40),

                      // Icon
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1C252E),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.neon.withValues(alpha: 0.3),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.neon.withValues(alpha: 0.15),
                              blurRadius: 30,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          _emailSent
                              ? Icons.mark_email_read_rounded
                              : Icons.lock_reset_rounded,
                          color: AppColors.neon,
                          size: 36,
                        ),
                      ),

                      const SizedBox(height: 28),

                      // Title
                      Text(
                        _emailSent ? "Check Your Email" : "Forgot Password?",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Subtitle
                      Text(
                        _emailSent
                            ? "We've sent a password reset link to:\n${_emailController.text.trim()}\n\nCheck your inbox (and spam folder)."
                            : "No worries! Enter your registered email address and we'll send you a reset link.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 14,
                          height: 1.6,
                        ),
                      ),

                      const SizedBox(height: 40),

                      if (!_emailSent) ...[
                        // Card
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131A21),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8, left: 4),
                                child: Text(
                                  "Email Address",
                                  style: TextStyle(
                                    color: AppColors.textOnDarkMuted,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Form(
                                key: _formKey,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                child: TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.username],
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) =>
                                      isLoading ? null : _sendResetEmail(),
                                  validator: Validators.email,
                                  onChanged: (_) {
                                    if (_serverErrors['email'] == null) return;
                                    setState(
                                      () => _serverErrors = _serverErrors
                                          .without('email'),
                                    );
                                  },
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: "name@example.com",
                                    errorText: _serverErrors['email'],
                                    prefixIcon: const Icon(
                                      Icons.email_rounded,
                                      size: 22,
                                    ),
                                    hintStyle: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Send Button
                              SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: ElevatedButton(
                                  onPressed: isLoading ? null : _sendResetEmail,
                                  child: isLoading
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            color: Colors.black,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : const Text(
                                          "Send Reset Link",
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.black,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        // Success State — resend option
                        TextButton(
                          onPressed: () => setState(() => _emailSent = false),
                          child: Text(
                            "Didn't receive it? Try again",
                            style: TextStyle(
                              color: AppColors.neon,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 32),

                      AuthPrompt(
                        question: "Remember your password?",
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
      },
    );
  }
}

class _ForgotBgPainter extends CustomPainter {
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
