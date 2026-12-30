// lib/presentation/pages/settings/currency_settings_page.dart
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/auth/auth_event.dart';
import '../../bloc/auth/auth_state.dart';
import 'widgets/confirm_dialogs.dart';
import 'widgets/currency_option_card.dart';
import 'widgets/currency_search_field.dart';

/// Picks the currency every amount in the app is shown in.
///
/// The screen used to dispatch the change and pop on the next line, so a
/// refused save looked exactly like an accepted one on the setting that
/// relabels every figure in Fynx. It now waits for the write, says so if it
/// fails, and asks first — because the change relabels past amounts without
/// converting them (audit H30).
class CurrencySettingsPage extends StatefulWidget {
  const CurrencySettingsPage({super.key});

  @override
  State<CurrencySettingsPage> createState() => _CurrencySettingsPageState();
}

class _CurrencySettingsPageState extends State<CurrencySettingsPage> {
  final TextEditingController _searchCtrl = TextEditingController();

  /// The visible list, recomputed when the query changes rather than on every
  /// rebuild: `build()` is not the place to filter (CLAUDE.md §1).
  List<String> _matches = CurrencyHelper.getSupportedCurrencies();

  /// The code being written, from the tap until the save answers. Also the
  /// guard that stops a second row being tapped meanwhile.
  String? _saving;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _search(String raw) {
    final query = raw.trim().toLowerCase();
    final all = CurrencyHelper.getSupportedCurrencies();

    setState(() {
      _matches = query.isEmpty
          ? all
          : [
              for (final code in all)
                if (code.toLowerCase().contains(query) ||
                    CurrencyHelper.getName(code).toLowerCase().contains(query))
                  code,
            ];
    });
  }

  Future<void> _choose(String code, String current) async {
    if (_saving != null) return;
    if (code == current) {
      Navigator.pop(context);
      return;
    }

    final confirmed = await SettingsConfirmations.switchCurrency(
      context,
      code: code,
      name: CurrencyHelper.getName(code),
      symbol: CurrencyHelper.getSymbol(code),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = code);
    context.read<AuthBloc>().add(AuthFinancialProfileUpdated(currency: code));
  }

  void _onAuthState(BuildContext context, AuthState state) {
    final pending = _saving;
    if (pending == null) return;

    if (state.status == AuthStatus.error) {
      setState(() => _saving = null);
      AppToast.error(
        context,
        state.errorMessage ?? 'That currency could not be saved.',
      );
      return;
    }

    // The bloc re-emits the profile the moment the write lands; only then is
    // the screen done with.
    if (state.user.currency == pending) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userCurrency = context.select(
      (AuthBloc bloc) => bloc.state.user.currency ?? 'PKR',
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: BlocListener<AuthBloc, AuthState>(
        listener: _onAuthState,
        child: Stack(
          children: [
            const _AmbientGlow(),
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                const _CurrencyAppBar(),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl,
                      vertical: AppSpacing.sm,
                    ),
                    child: CurrencySearchField(
                      controller: _searchCtrl,
                      onChanged: _search,
                    ),
                  ),
                ),
                if (_matches.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: true,
                    child: AppEmptyView(
                      icon: Icons.search_off_rounded,
                      title: 'No currency matches that',
                      message: 'Try the three-letter code, such as PKR or USD.',
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.sm,
                      AppSpacing.xl,
                      50,
                    ),
                    sliver: SliverList.separated(
                      itemCount: _matches.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final code = _matches[index];
                        return CurrencyOptionCard(
                          key: ValueKey<String>(code),
                          code: code,
                          selected: code == userCurrency,
                          saving: code == _saving,
                          onTap: () => _choose(code, userCurrency),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The pinned header. Its blur is the only one left on the screen, because
/// the list really does scroll under it; a RepaintBoundary keeps the rest of
/// the screen from being re-rasterised with it on every keystroke.
class _CurrencyAppBar extends StatelessWidget {
  const _CurrencyAppBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SliverAppBar(
      expandedHeight: 120,
      floating: true,
      pinned: true,
      backgroundColor: theme.scaffoldBackgroundColor.withValues(alpha: 0.7),
      elevation: 0,
      flexibleSpace: RepaintBoundary(
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: FlexibleSpaceBar(
              centerTitle: true,
              title: Text(
                'CURRENCY',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ),
      leading: IconButton(
        tooltip: 'Close',
        icon: const Icon(Icons.close_rounded),
        onPressed: () => Navigator.pop(context),
      ),
    );
  }
}

/// The faint neon wash behind the top-right corner.
class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: -100,
      right: -50,
      child: RepaintBoundary(
        child: Container(
          width: 300,
          height: 300,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.neon.withValues(alpha: 0.04),
          ),
        ),
      ),
    );
  }
}
