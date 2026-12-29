import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';

/// A labelled text field on an auth form.
///
/// This replaces a `Widget _inputField({...})` helper that Login and Sign Up
/// each kept a copy of, plus a `_label` helper above it that every caller had
/// to remember to write. Folding the label in means one call per field and no
/// way to forget it.
///
/// A real widget rather than a method for two reasons. Flutter can rebuild it
/// on its own, so a keystroke in the email field no longer rebuilds the
/// password field beside it; and the show/hide toggle becomes this widget's
/// own state. Sign Up used to carry two booleans for that, one per password
/// field, and had to be told through [bool] parameters which of the two a
/// given call meant — a page-wide setState for something only the field cares
/// about.
class AuthField extends StatefulWidget {
  const AuthField({
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    required this.validator,
    this.onChanged,
    this.serverError,
    this.obscurable = false,
    this.focusNode,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    super.key,
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final FormFieldValidator<String> validator;

  /// Called on every keystroke, for the page to drop a stale [serverError].
  final VoidCallback? onChanged;

  /// What the server said about this field, shown in place of whatever the
  /// local rule would have said.
  final String? serverError;

  /// Whether the value is hidden behind dots, with a toggle to reveal it.
  final bool obscurable;

  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final VoidCallback? onSubmitted;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final obscure = widget.obscurable && _hidden;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(
            widget.label,
            style: const TextStyle(
              color: AppColors.textOnDarkMuted,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
        TextFormField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          validator: widget.validator,
          onChanged: (_) => widget.onChanged?.call(),
          onFieldSubmitted: widget.onSubmitted == null
              ? null
              : (_) => widget.onSubmitted!(),
          keyboardType: widget.keyboardType,
          textCapitalization: widget.textCapitalization,
          autofillHints: widget.autofillHints,
          textInputAction: widget.textInputAction,
          obscureText: obscure,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          decoration: InputDecoration(
            hintText: widget.hint,
            errorText: widget.serverError,
            prefixIcon: Icon(widget.icon, size: 22),
            suffixIcon: widget.obscurable
                ? IconButton(
                    // An icon-only control needs a spoken name, and the name
                    // has to say what tapping it does next (CLAUDE.md §11).
                    tooltip: obscure
                        ? 'Show ${widget.label.toLowerCase()}'
                        : 'Hide ${widget.label.toLowerCase()}',
                    icon: Icon(
                      obscure
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
