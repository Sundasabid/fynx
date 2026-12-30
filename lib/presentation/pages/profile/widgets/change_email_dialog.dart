import 'package:flutter/material.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/validators.dart';
import 'glass_input_field.dart';

/// What [ChangeEmailDialog] hands back when it is filled in.
typedef EmailChangeRequest = ({String email, String password});

/// Collects a new address and the current password, and hands them back.
///
/// It performs nothing: what it replaced awaited `updateEmail` straight from
/// its own onPressed, with `context.read<AuthRepository>()` inside a widget
/// (never-ignore rules 3 and 4). It also built two TextEditingControllers in
/// a function and disposed them from the route's whenComplete; owning them
/// is simpler and does not depend on the route completing.
class ChangeEmailDialog extends StatefulWidget {
  const ChangeEmailDialog({super.key});

  @override
  State<ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<ChangeEmailDialog> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop<EmailChangeRequest>(context, (
      email: _emailController.text.trim(),
      password: _passwordController.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      backgroundColor: theme.cardTheme.color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text(
        'Change Email',
        style: TextStyle(fontWeight: FontWeight.w900),
      ),
      // Scrollable: with the keyboard up and a large system font, two fields
      // and a paragraph do not fit the dialog's own height.
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Enter your new email and current password to verify your '
                'identity.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              GlassInputField(
                controller: _emailController,
                label: 'New Email',
                icon: Icons.email_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                // Was `v!.isEmpty`, which let "not an address" through to the
                // server and came back as a failure the user had to read.
                validator: Validators.email,
              ),
              const SizedBox(height: AppSpacing.lg),
              GlassInputField(
                controller: _passwordController,
                label: 'Current Password',
                icon: Icons.lock_outline_rounded,
                isPassword: true,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                validator: Validators.passwordGiven,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        // A real button, not a GestureDetector around a Container: a screen
        // reader announced the old one as an image (CLAUDE.md §11).
        FilledButton(
          onPressed: _submit,
          child: const Text(
            'Verify & Send',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}
