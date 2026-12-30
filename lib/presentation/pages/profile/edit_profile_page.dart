import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../core/widgets/penny_primary_button.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../bloc/account/account_actions_cubit.dart';
import '../../bloc/account/account_actions_state.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import 'widgets/change_email_dialog.dart';
import 'widgets/editable_avatar.dart';
import 'widgets/email_change_tile.dart';
import 'widgets/glass_input_field.dart';

class EditProfilePage extends StatelessWidget {
  const EditProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    // Page-scoped, not global: only this screen and Settings ask for these,
    // and nothing else should be holding one open (audit M15).
    return BlocProvider<AccountActionsCubit>(
      create: (_) =>
          AccountActionsCubit(authRepository: context.read<AuthRepository>()),
      child: const EditProfileView(),
    );
  }
}

/// The form itself.
///
/// Public so a widget test can build it with blocs of its own, without a
/// route or a DI container (audit H8).
class EditProfileView extends StatefulWidget {
  const EditProfileView({super.key});

  @override
  State<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends State<EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _bioController;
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
    if (!(_formKey.currentState?.validate() ?? false)) return;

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

  Future<void> _showChangeEmailDialog() async {
    final request = await showDialog<EmailChangeRequest>(
      context: context,
      builder: (_) => const ChangeEmailDialog(),
    );
    // The dialog is a route of its own, so this screen can be gone by the
    // time it answers (CLAUDE.md §9).
    if (request == null || !mounted) return;
    await context.read<AccountActionsCubit>().changeEmail(
      newEmail: request.email,
      password: request.password,
    );
  }

  /// What the change of address came back with.
  void _onAccountAction(BuildContext context, AccountActionsState state) {
    if (state.action != AccountAction.emailChange) return;
    switch (state.status) {
      case AccountActionStatus.done:
        AppToast.success(
          context,
          'Verification link sent to new email! (Check spam folder)',
        );
      case AccountActionStatus.failed:
        // Only the mapped message reaches the user, never exception text
        // (audit H2).
        AppToast.error(context, state.errorMessage!);
      case AccountActionStatus.idle:
      case AccountActionStatus.working:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const PennyBackButton(),
      ),
      body: BlocListener<AccountActionsCubit, AccountActionsState>(
        listener: _onAccountAction,
        child: BlocConsumer<AuthBloc, AuthState>(
          listener: _onAuthState,
          builder: (context, state) {
            final user = state.user;

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      EditableAvatar(
                        photoUrl: user.photoUrl,
                        displayName: user.fullName,
                        // There is no photo picker yet. The badge says so
                        // rather than swallowing the tap.
                        onChangePhoto: () => AppToast.info(
                          context,
                          'Changing your photo is not available yet.',
                        ),
                      ),
                      const SizedBox(height: 40),
                      GlassInputField(
                        controller: _nameController,
                        label: 'Full Name',
                        icon: Icons.person_outline_rounded,
                        textInputAction: TextInputAction.next,
                        // Was `v!.isEmpty`, which accepted a name of spaces.
                        validator: (value) =>
                            Validators.name(value, label: 'Your name'),
                      ),
                      const SizedBox(height: 20),
                      GlassInputField(
                        controller: _phoneController,
                        label: 'Phone Number',
                        icon: Icons.phone_rounded,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 20),
                      GlassInputField(
                        controller: _bioController,
                        label: 'Biogram / Tagline',
                        icon: Icons.auto_awesome_rounded,
                        hint: 'Financial Freedom Hunter...',
                        maxLines: 3,
                        validator: (value) => Validators.maxLength(
                          value,
                          maximum: 160,
                          label: 'A bio',
                        ),
                      ),
                      const SizedBox(height: 20),
                      EmailChangeTile(
                        email: user.email,
                        onTap: _showChangeEmailDialog,
                      ),
                      const SizedBox(height: 48),
                      PennyPrimaryButton(
                        text: 'Update Profile',
                        onPressed: _isLoading ? null : _saveProfile,
                        isLoading: _isLoading,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
