import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/services/oem_autostart_settings.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../data/services/sms_capture_switch.dart';
import '../../../domain/repositories/auth_repository.dart';
import '../../bloc/account/account_actions_cubit.dart';
import '../../bloc/account/account_actions_state.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import 'widgets/confirm_dialogs.dart';
import 'widgets/settings_sections.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Page-scoped, not global: only this screen and Edit Profile ask for
    // these, and nothing else should be holding one open (audit M15).
    return BlocProvider<AccountActionsCubit>(
      create: (_) =>
          AccountActionsCubit(authRepository: context.read<AuthRepository>()),
      child: const SettingsView(),
    );
  }
}

/// The settings list.
///
/// Public so a widget test can build it with blocs and services of its own,
/// without a route or a DI container (audit H8).
class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  // Server-backed switches live on the user and are read from auth state;
  // only the two device-local ones are held here (audit H11).
  bool _smsCaptureEnabled = false;

  /// What a captured message should do once the parser has read it. Only
  /// asked about while capture is on (audit M14).
  SmsCaptureMode _smsCaptureMode = SmsCaptureMode.askFirst;

  /// Set while the SMS permission dialog is up, so a second tap on the
  /// toggle cannot ask for the same permission twice.
  bool _changingSmsCapture = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    _smsCaptureEnabled = settings.isSmsAutoCaptureEnabled();
    _smsCaptureMode = settings.getSmsCaptureMode();
  }

  Future<void> _onCaptureModeChanged(SmsCaptureMode mode) async {
    if (mode == _smsCaptureMode) return;
    setState(() => _smsCaptureMode = mode);
    await context.read<SettingsService>().setSmsCaptureMode(mode);
  }

  Future<void> _onSmsCaptureToggled(bool enable) async {
    if (_changingSmsCapture) return;
    setState(() => _changingSmsCapture = true);

    // The permission request, the platform listener and the battery
    // exemption all live in SmsCaptureSwitch: a runtime permission dialog
    // awaited inside a widget is not this screen's work
    // (CLAUDE.md never-ignore rule 3).
    final smsCapture = context.read<SmsCaptureSwitch>();
    try {
      if (!enable) {
        await smsCapture.turnOff();
        if (mounted) setState(() => _smsCaptureEnabled = false);
        return;
      }

      final outcome = await smsCapture.turnOn();
      if (!mounted) return;

      switch (outcome) {
        case SmsCaptureActivation.enabled:
          setState(() => _smsCaptureEnabled = true);
          AppToast.success(context, 'Automatic SMS capture enabled.');
        case SmsCaptureActivation.smsPermissionRefused:
          AppToast.warning(
            context,
            'SMS permission is needed for automatic capture.',
          );
      }
    } finally {
      if (mounted) setState(() => _changingSmsCapture = false);
    }
  }

  Future<void> _onChangePassword() async {
    final email = context.read<AuthBloc>().state.user.email;
    final confirmed = await SettingsConfirmations.changePassword(
      context,
      email,
    );
    if (confirmed != true || !mounted) return;
    await context.read<AccountActionsCubit>().sendPasswordReset(email);
  }

  Future<void> _onRevokeSessions() async {
    final confirmed = await SettingsConfirmations.revokeAllSessions(context);
    if (confirmed != true || !mounted) return;
    await context.read<AccountActionsCubit>().revokeAllSessions();
  }

  Future<void> _onLogOut() async {
    final confirmed = await SettingsConfirmations.logOut(context);
    if (confirmed != true || !mounted) return;
    // Decided here rather than in the dialog's own button, so the dialog
    // only ever collects a yes (audit H11).
    context.read<AuthBloc>().add(AuthLogoutRequested());
    context.go(Routes.login);
  }

  /// What an account action came back with, said once rather than at each
  /// of the three call sites.
  void _onAccountAction(BuildContext context, AccountActionsState state) {
    switch (state.status) {
      case AccountActionStatus.done:
        switch (state.action) {
          case AccountAction.passwordReset:
            AppToast.success(context, 'Reset link sent! (Check spam folder)');
          case AccountAction.revokeSessions:
            // This device included, so there is nowhere to show a toast:
            // the session is already gone.
            context.read<AuthBloc>().add(AuthLogoutRequested());
            context.go(Routes.login);
          case AccountAction.emailChange:
          case null:
            break;
        }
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
    final theme = Theme.of(context);
    final user = context.select((AuthBloc bloc) => bloc.state.user);

    return BlocListener<AccountActionsCubit, AccountActionsState>(
      listener: _onAccountAction,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          leading: const PennyBackButton(),
          title: Text(
            'Settings',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              AccountSecuritySection(onChangePassword: _onChangePassword),
              const MasterDataSection(),
              ReceiptsExpensesSection(
                autoScanReceipts: user.preferences.autoScanReceipts,
                smsCaptureEnabled: _smsCaptureEnabled,
                smsCaptureMode: _smsCaptureMode,
                onSmsCaptureToggled: _onSmsCaptureToggled,
                onSmsCaptureModeChanged: _onCaptureModeChanged,
                onFixBackgroundPermissions: () =>
                    context.read<OemAutostartSettings>().open(),
              ),
              PreferencesSection(currency: user.currency ?? 'PKR'),
              AboutSection(
                onRevokeSessions: _onRevokeSessions,
                onLogOut: _onLogOut,
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
