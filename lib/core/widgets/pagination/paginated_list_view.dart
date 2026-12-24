import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../pagination/paginated_list_cubit.dart';

/// The one paginated list widget in the app.
///
/// Drives a [PaginatedListCubit] and covers every state §6 asks for: a
/// first-page loader, an empty state, a first-page error with Retry, a small
/// loader at the bottom while the next page arrives, a bottom error row with
/// its own Retry that keeps the rows already loaded, and pull-to-refresh back
/// to page one. The next page is requested a few rows before the end rather
/// than at the very last pixel.
///
/// Rows are keyed by [idOf], never by index, so a row that moves or is
/// removed keeps its identity (CLAUDE.md §8). Pass [gridDelegate] to lay the
/// same rows out as a grid instead of a list.
///
/// [header] stays on screen in every state, so search fields and filters
/// above the list do not vanish — and lose their focus — while a page loads.
class PaginatedListView<T> extends StatelessWidget {
  const PaginatedListView({
    super.key,
    required this.cubit,
    required this.itemBuilder,
    required this.idOf,
    this.emptyBuilder,
    this.firstPageLoadingBuilder,
    this.header,
    this.padding,
    this.itemExtent,
    this.gridDelegate,
    this.prefetchBefore = 4,
    this.scrollController,
  });

  final PaginatedListCubit<T> cubit;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  /// The row's stable identity, used as its [ValueKey].
  final String Function(T item) idOf;

  final WidgetBuilder? emptyBuilder;
  final WidgetBuilder? firstPageLoadingBuilder;

  /// Scrolled above the rows.
  final Widget? header;

  /// Padding around the rows, not the header or footer.
  final EdgeInsets? padding;

  /// Set when every row is the same height: it lets Flutter skip measuring.
  /// Ignored when [gridDelegate] is set.
  final double? itemExtent;

  /// Lays the rows out as a grid.
  final SliverGridDelegate? gridDelegate;

  /// How many rows before the end to ask for the next page.
  final int prefetchBefore;

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PaginatedListCubit<T>, PaginatedListState<T>>(
      bloc: cubit,
      builder: (context, state) {
        return RefreshIndicator(
          color: AppColors.neon,
          onRefresh: cubit.refresh,
          child: CustomScrollView(
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (header != null) SliverToBoxAdapter(child: header),
              ..._body(context, state),
            ],
          ),
        );
      },
    );
  }

  /// What sits under the header: a loader, a first-page error, the empty
  /// state, or the rows plus their bottom loader/error row.
  List<Widget> _body(BuildContext context, PaginatedListState<T> state) {
    switch (state.status) {
      case PaginatedStatus.initial:
      case PaginatedStatus.loadingFirstPage:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child:
                firstPageLoadingBuilder?.call(context) ??
                const Center(
                  child: CircularProgressIndicator(color: AppColors.neon),
                ),
          ),
        ];

      case PaginatedStatus.error:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: _FullPageError(
              message: state.errorMessage ?? 'Something went wrong.',
              onRetry: cubit.loadFirstPage,
            ),
          ),
        ];

      case PaginatedStatus.ready:
        return [
          if (state.items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child:
                  emptyBuilder?.call(context) ??
                  const Center(child: Text('Nothing here yet.')),
            )
          else
            _rows(state),
          if (state.isLoadingMore || state.nextPageFailure != null)
            SliverToBoxAdapter(child: _Footer<T>(state: state, cubit: cubit)),
        ];
    }
  }

  Widget _rows(PaginatedListState<T> state) {
    final delegate = SliverChildBuilderDelegate((context, index) {
      // Ask for the next page a few rows early, so the list is already
      // longer by the time the user reaches the bottom.
      if (state.hasNextPage && index >= state.items.length - prefetchBefore) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          cubit.loadNextPage();
        });
      }

      final item = state.items[index];
      return KeyedSubtree(
        key: ValueKey<String>(idOf(item)),
        child: itemBuilder(context, item, index),
      );
    }, childCount: state.items.length);

    final Widget sliver;
    if (gridDelegate != null) {
      sliver = SliverGrid(gridDelegate: gridDelegate!, delegate: delegate);
    } else if (itemExtent != null) {
      sliver = SliverFixedExtentList(delegate: delegate, itemExtent: itemExtent!);
    } else {
      sliver = SliverList(delegate: delegate);
    }

    if (padding == null) return sliver;
    return SliverPadding(padding: padding!, sliver: sliver);
  }
}

class _Footer<T> extends StatelessWidget {
  const _Footer({required this.state, required this.cubit});

  final PaginatedListState<T> state;
  final PaginatedListCubit<T> cubit;

  @override
  Widget build(BuildContext context) {
    final message = state.nextPageErrorMessage;

    if (message != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.lg,
          horizontal: AppSpacing.lg,
        ),
        child: Column(
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: cubit.retryNextPage,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Center(
        child: SizedBox(
          height: 22,
          width: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.neon,
          ),
        ),
      ),
    );
  }
}

class _FullPageError extends StatelessWidget {
  const _FullPageError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.lg),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
