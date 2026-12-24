import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import '../error/failures.dart';
import '../error/result.dart';
import 'paginated.dart';

/// Fetches one page. Supplied by whoever owns the data (a use case or a
/// repository method), so this cubit never knows where rows come from.
typedef PageFetcher<T> = Future<Result<PageResult<T>>> Function(
  PageRequest request,
);

/// Where a paginated list currently stands.
enum PaginatedStatus {
  /// Nothing requested yet.
  initial,

  /// The first page is on its way: show a full-screen loader or skeleton.
  loadingFirstPage,

  /// At least one page has arrived.
  ready,

  /// The first page failed, so there is nothing to show at all.
  error,
}

class PaginatedListState<T> extends Equatable {
  const PaginatedListState({
    this.items = const [],
    this.status = PaginatedStatus.initial,
    this.failure,
    this.nextPageFailure,
    this.nextCursor,
    this.isLoadingMore = false,
    this.isRefreshing = false,
  });

  final List<T> items;
  final PaginatedStatus status;

  /// Why the first page failed. The screen shows [Failure.userMessage] and a
  /// Retry button.
  final Failure? failure;

  /// Why the *next* page failed. Shown as a small error row at the bottom of
  /// the list, so the pages already loaded stay on screen (§6).
  final Failure? nextPageFailure;

  final String? nextCursor;
  final bool isLoadingMore;
  final bool isRefreshing;

  bool get hasNextPage => nextCursor != null;
  bool get isEmpty => items.isEmpty && status == PaginatedStatus.ready;

  /// The only error text the UI may show for the first page.
  String? get errorMessage => failure?.userMessage;

  /// The only error text the UI may show at the bottom of the list.
  String? get nextPageErrorMessage => nextPageFailure?.userMessage;

  PaginatedListState<T> copyWith({
    List<T>? items,
    PaginatedStatus? status,
    Object? failure = _undefined,
    Object? nextPageFailure = _undefined,
    Object? nextCursor = _undefined,
    bool? isLoadingMore,
    bool? isRefreshing,
  }) {
    return PaginatedListState<T>(
      items: items ?? this.items,
      status: status ?? this.status,
      failure: failure == _undefined ? this.failure : (failure as Failure?),
      nextPageFailure: nextPageFailure == _undefined
          ? this.nextPageFailure
          : (nextPageFailure as Failure?),
      nextCursor: nextCursor == _undefined
          ? this.nextCursor
          : (nextCursor as String?),
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isRefreshing: isRefreshing ?? this.isRefreshing,
    );
  }

  static const _undefined = Object();

  @override
  List<Object?> get props => [
    items,
    status,
    failure,
    nextPageFailure,
    nextCursor,
    isLoadingMore,
    isRefreshing,
  ];
}

/// The one paginated-list controller in the app.
///
/// Every list screen drives this instead of writing its own paging: first
/// page, next page, last page, an error that keeps the rows already loaded,
/// retry, and pull-to-refresh back to page one (audit C1, CLAUDE.md §6).
///
/// Only one request is ever in flight, so scrolling fast cannot fire two
/// page loads for the same cursor.
class PaginatedListCubit<T> extends Cubit<PaginatedListState<T>> {
  PaginatedListCubit({
    required PageFetcher<T> fetch,
    int pageSize = PageRequest.defaultPageSize,
  }) : _fetch = fetch,
       _pageSize = pageSize,
       super(PaginatedListState<T>());

  final PageFetcher<T> _fetch;
  final int _pageSize;

  bool _inFlight = false;

  /// Loads page one. Safe to call again; it does nothing while a request is
  /// already running.
  Future<void> loadFirstPage() async {
    if (_inFlight) return;
    emit(
      state.copyWith(
        status: PaginatedStatus.loadingFirstPage,
        failure: null,
        nextPageFailure: null,
      ),
    );
    await _loadPage(PageRequest(limit: _pageSize), replace: true);
  }

  /// Pull-to-refresh: back to page one, keeping the current rows on screen
  /// until the new ones arrive.
  Future<void> refresh() async {
    if (_inFlight) return;
    emit(state.copyWith(isRefreshing: true, nextPageFailure: null));
    await _loadPage(PageRequest(limit: _pageSize), replace: true);
  }

  /// Appends the next page. Does nothing when there is none, when one is
  /// already loading, or when the previous attempt failed — the bottom Retry
  /// button calls [retryNextPage] for that.
  Future<void> loadNextPage() async {
    if (_inFlight) return;
    if (!state.hasNextPage) return;
    if (state.nextPageFailure != null) return;
    await _appendNextPage();
  }

  /// Retries a failed next page, from the bottom error row.
  Future<void> retryNextPage() async {
    if (_inFlight) return;
    if (!state.hasNextPage) return;
    await _appendNextPage();
  }

  Future<void> _appendNextPage() async {
    emit(state.copyWith(isLoadingMore: true, nextPageFailure: null));
    await _loadPage(
      PageRequest(cursor: state.nextCursor, limit: _pageSize),
      replace: false,
    );
  }

  Future<void> _loadPage(PageRequest request, {required bool replace}) async {
    _inFlight = true;
    try {
      switch (await _fetch(request)) {
        case Ok(:final value):
          final items = replace
              ? value.items
              : [...state.items, ...value.items];
          emit(
            state.copyWith(
              items: items,
              status: PaginatedStatus.ready,
              nextCursor: value.nextCursor,
              failure: null,
              nextPageFailure: null,
              isLoadingMore: false,
              isRefreshing: false,
            ),
          );

          // A filtered page can come back empty while later pages still hold
          // matches. Showing "nothing found" then would be wrong, so keep
          // going until there is something to show or the pages run out.
          if (items.isEmpty && value.hasNextPage) {
            _inFlight = false;
            await _appendNextPage();
            return;
          }
        case Err(:final failure):
          if (replace) {
            // Nothing to show, so the whole screen becomes the error state.
            emit(
              state.copyWith(
                status: state.items.isEmpty && !state.isRefreshing
                    ? PaginatedStatus.error
                    : PaginatedStatus.ready,
                failure: failure,
                isLoadingMore: false,
                isRefreshing: false,
              ),
            );
          } else {
            // Keep the rows already loaded and put the error at the bottom.
            emit(
              state.copyWith(
                nextPageFailure: failure,
                isLoadingMore: false,
              ),
            );
          }
      }
    } finally {
      _inFlight = false;
    }
  }
}
