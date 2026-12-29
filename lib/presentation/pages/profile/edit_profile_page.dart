import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/auth/auth_event.dart';
import 'package:penny/presentation/bloc/auth/auth_state.dart';
import 'package:penny/domain/repositories/auth_repository.dart';
import '../../../config/themes/app_colors.dart';
import '../../../config/themes/theme_surfaces.dart';
import '../../../core/error/result.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../core/widgets/penny_primary_button.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _bioController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Name, phone and bio all come from auth state: this screen used to
    // fetch the user document itself (audit H11).
    final user = context.read<AuthBloc>().state.user;
    _nameController = TextEditingController(text: user.fullName);
    _phoneController = TextEditingController(text: user.phoneNumber);
    _bioController = TextEditingController(text: user.bio ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  /// Hands the change to the bloc, which goes through the repository. The
  /// name is saved as `fullName`; this screen used to write `displayName`,
  /// which the read never looked at, so the new name never came back
  /// (audit H3, H11).
  void _saveProfile() {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    context.read<AuthBloc>().add(
      AuthProfileUpdated(
        fullName: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        bio: _bioController.text.trim(),
      ),
    );
  }

  /// Closes the screen once the save lands, or shows what went wrong.
  void _onAuthState(BuildContext context, AuthState state) {
    if (!_isLoading) return;

    if (state.status == AuthStatus.authenticated) {
      setState(() => _isLoading = false);
      AppToast.success(context, 'Profile updated successfully!');
      Navigator.pop(context);
    } else if (state.errorMessage != null) {
      setState(() => _isLoading = false);
      AppToast.error(context, state.errorMessage!);
    }
  }

  void _showChangeEmailDialog(String currentEmail) {
    final newEmailController = TextEditingController();
    final passwordController = TextEditingController();
    final dFormKey = GlobalKey<FormState>();
    bool dLoading = false;

    showDialog(
      context: context,
      barrierDismissible: !dLoading,
      builder: (_) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: Theme.of(dialogContext).cardTheme.color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Change Email',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          content: Form(
            key: dFormKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enter your new email and current password to verify your identity.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 20),
                _GlassInputField(
                  controller: newEmailController,
                  label: 'New Email',
                  icon: Icons.email_rounded,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v!.isEmpty ? 'Enter new email' : null,
                ),
                const SizedBox(height: 16),
                _GlassInputField(
                  controller: passwordController,
                  label: 'Current Password',
                  icon: Icons.lock_outline_rounded,
                  isPassword: true,
                  validator: (v) => v!.isEmpty ? 'Password required' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: dLoading ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            GestureDetector(
              onTap: dLoading
                  ? null
                  : () async {
                      if (!dFormKey.currentState!.validate()) return;
                      setDialogState(() => dLoading = true);
                      final authRepo = dialogContext.read<AuthRepository>();
                      final result = await authRepo.updateEmail(
                        newEmail: newEmailController.text.trim(),
                        password: passwordController.text,
                      );

                      // The dialog can be dismissed while the request is in
                      // flight, so it is the dialog's own context that has
                      // to still be mounted, not this State's (audit M10).
                      if (!dialogContext.mounted) return;
                      setDialogState(() => dLoading = false);

                      // Only the mapped message reaches the user, never
                      // exception text (audit H2).
                      if (result case Err(:final failure)) {
                        AppToast.error(dialogContext, failure.userMessage);
                        return;
                      }

                      Navigator.pop(dialogContext);
                      // The dialog's context is defunct once it is popped;
                      // the toast belongs to the screen underneath.
                      if (!mounted) return;
                      AppToast.success(
                        context,
                        'Verification link sent to new email! (Check spam folder)',
                      );
                    },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.neon,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.neon.withValues(alpha: 0.35),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: dLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Verify & Send',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
      // Both controllers outlive the dialog's widgets, so they are disposed
      // when the route closes rather than leaking (audit M2).
    ).whenComplete(() {
      newEmailController.dispose();
      passwordController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const PennyBackButton(),
      ),
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: _onAuthState,
        builder: (context, state) {
          final user = state.user;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  // ELITE AVATAR EDIT
                  _EditableAvatar(
                    photoUrl: user.photoUrl,
                    displayName: user.fullName,
                  ),

                  const SizedBox(height: 40),

                  // IDENTITY CARDS
                  _GlassInputField(
                    controller: _nameController,
                    label: 'Full Name',
                    icon: Icons.person_outline_rounded,
                    validator: (v) =>
                        v!.isEmpty ? 'Name cannot be empty' : null,
                  ),

                  const SizedBox(height: 20),

                  _GlassInputField(
                    controller: _phoneController,
                    label: 'Phone Number',
                    icon: Icons.phone_rounded,
                    keyboardType: TextInputType.phone,
                  ),

                  const SizedBox(height: 20),

                  _GlassInputField(
                    controller: _bioController,
                    label: 'Biogram / Tagline',
                    icon: Icons.auto_awesome_rounded,
                    hint: 'Financial Freedom Hunter...',
                    maxLines: 3,
                  ),

                  const SizedBox(height: 20),

                  // EMAIL CHANGE TILE
                  _EmailChangeTile(
                    email: user.email,
                    onTap: () => _showChangeEmailDialog(user.email),
                  ),

                  const SizedBox(height: 48),

                  // SAVE BUTTON
                  PennyPrimaryButton(
                    text: 'Update Profile',
                    onPressed: _isLoading ? null : _saveProfile,
                    isLoading: _isLoading,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EditableAvatar extends StatefulWidget {
  final String? photoUrl;
  final String? displayName;

  const _EditableAvatar({this.photoUrl, this.displayName});

  @override
  State<_EditableAvatar> createState() => _EditableAvatarState();
}

class _EditableAvatarState extends State<_EditableAvatar>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  String _getInitials(String? name) {
    if (name == null || name.trim().isEmpty) return 'U';
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Stack(
      alignment: Alignment.center,
      children: [
        // Pulsing Shadow Ring
        AnimatedBuilder(
          animation: _glowController,
          builder: (context, child) {
            return Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.neon.withValues(
                      alpha: 0.2 + (_glowController.value * 0.2),
                    ),
                    blurRadius: 20 + (_glowController.value * 20),
                    spreadRadius: 2 + (_glowController.value * 4),
                  ),
                ],
              ),
            );
          },
        ),

        // Avatar Background
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.neon.withValues(alpha: 0.3),
              width: 2,
            ),
          ),
          child: CircleAvatar(
            radius: 60,
            backgroundColor: isDark ? AppColors.darkCard : Colors.grey[200],
            backgroundImage: widget.photoUrl != null
                ? NetworkImage(widget.photoUrl!)
                : null,
            child: widget.photoUrl == null
                ? Text(
                    _getInitials(widget.displayName),
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      color: AppColors.neon,
                    ),
                  )
                : null,
          ),
        ),

        // Camera Icon Overlay
        Positioned(
          bottom: 5,
          right: 5,
          child: GestureDetector(
            onTap: () {
              // TODO: Implement Image Picker
            },
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.neon,
                shape: BoxShape.circle,
                border: Border.all(color: theme.cardSurface, width: 3),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlassInputField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? hint;
  final int maxLines;
  final TextInputType keyboardType;
  final bool isPassword;
  final String? Function(String?)? validator;

  const _GlassInputField({
    required this.controller,
    required this.label,
    required this.icon,
    this.hint,
    this.maxLines = 1,
    this.keyboardType = TextInputType.text,
    this.isPassword = false,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDark
                  ? AppColors.textOnDarkMuted
                  : AppColors.textOnLightMuted,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: (isDark ? Colors.white : Colors.black).withValues(
              alpha: isDark ? 0.03 : 0.02,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: (isDark ? Colors.white : Colors.black).withValues(
                alpha: 0.08,
              ),
            ),
          ),
          child: TextFormField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            obscureText: isPassword,
            validator: validator,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                color: (isDark ? Colors.white : Colors.black).withValues(
                  alpha: 0.3,
                ),
                fontWeight: FontWeight.w500,
              ),
              prefixIcon: Icon(icon, color: AppColors.neon, size: 22),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmailChangeTile extends StatelessWidget {
  final String email;
  final VoidCallback onTap;

  const _EmailChangeTile({required this.email, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Email Address',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDark
                  ? AppColors.textOnDarkMuted
                  : AppColors.textOnLightMuted,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (isDark ? Colors.white : Colors.black).withValues(
              alpha: isDark ? 0.03 : 0.02,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: (isDark ? Colors.white : Colors.black).withValues(
                alpha: 0.08,
              ),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.email_rounded, color: AppColors.neon, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  email,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: (isDark ? Colors.white : Colors.black87).withValues(
                      alpha: 0.5,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: onTap,
                child: const Text(
                  'Change',
                  style: TextStyle(
                    color: AppColors.neon,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
