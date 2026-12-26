// Audit reference: AUDIT_REPORT.md — C1 (no pagination anywhere).
//
// This cubit is the one paging implementation every list screen uses, so the
// cases CLAUDE.md §6 lists are pinned here rather than per screen: first
// page, next page, last page, an error that keeps the rows already loaded,
// retry, pull-to-refresh, and never two requests at once.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/core/pagination/paginated.dart';
import 'package:penny/core/pagination/paginated_list_cubit.dart';

/// Serves [total] numbered rows a page at a time, and counts the calls.
class FakePageSource {
  FakePageSource({this.total = 0});

  int total;
  Failure? failWith;
  int callCount = 0;
  final List<PageRequest> requests = [];

  /// Completes the next fetch only when the test says so.
  Completer<Result<PageResult<String>>>? gate;

  Future<Result<PageResult<String>>> fetch(PageRequest request) async {
    callCount++;
    requests.add(request);

    final blocker = gate;
    if (blocker != null) return blocker.future;

    final failure = failWith;
    if (failure != null) return Err(failure);

    final start = request.cursor == null ? 0 : int.parse(request.cursor!) + 1;
    final end = (start + request.limit).clamp(0, total);
    final items = [for (var i = start; i < end; i++) 'row-$i'];

    return Ok(
      PageResult<String>(
        items: items,
        nextCursor: end < total ? '${end - 1}' : null,
      ),
    );
  }
}

void main() {
  late FakePageSource source;

  PaginatedListCubit<String> buildCubit({int pageSize = 3}) =>
      PaginatedListCubit<String>(fetch: source.fetch, pageSize: pageSize);

  setUp(() => source = FakePageSource());

  test('asks for the default page size, never for everything', () async {
    source.total = 100;
    final cubit = PaginatedListCubit<String>(fetch: source.fetch);

    await cubit.loadFirstPage();

    expect(source.requests.single.limit, PageRequest.defaultPageSize);
    expect(cubit.state.items, hasLength(20));
    await cubit.close();
  });

  test('a caller asking for more than the maximum is clamped', () {
    expect(PageRequest(limit: 5000).limit, PageRequest.maxPageSize);
    expect(PageRequest(limit: 0).limit, 1);
  });

  test('first page: loading, then rows, with more to come', () async {
    source.total = 10;
    final cubit = buildCubit();

    final seen = <PaginatedStatus>[];
    final sub = cubit.stream.listen((s) => seen.add(s.status));

    await cubit.loadFirstPage();
    await Future<void>.delayed(Duration.zero);

    expect(seen.first, PaginatedStatus.loadingFirstPage);
    expect(cubit.state.status, PaginatedStatus.ready);
    expect(cubit.state.items, ['row-0', 'row-1', 'row-2']);
    expect(cubit.state.hasNextPage, isTrue);
    expect(cubit.state.isEmpty, isFalse);

    await sub.cancel();
    await cubit.close();
  });

  test('next page appends instead of replacing', () async {
    source.total = 10;
    final cubit = buildCubit();

    await cubit.loadFirstPage();
    await cubit.loadNextPage();

    expect(cubit.state.items, [
      'row-0',
      'row-1',
      'row-2',
      'row-3',
      'row-4',
      'row-5',
    ]);
    expect(cubit.state.isLoadingMore, isFalse);
    await cubit.close();
  });

  test('the last page clears hasNextPage and nothing asks again', () async {
    source.total = 4;
    final cubit = buildCubit();

    await cubit.loadFirstPage();
    await cubit.loadNextPage();

    expect(cubit.state.items, hasLength(4));
    expect(cubit.state.hasNextPage, isFalse);

    final callsSoFar = source.callCount;
    await cubit.loadNextPage();
    expect(
      source.callCount,
      callsSoFar,
      reason: 'the cubit kept requesting pages past the end of the list',
    );
    await cubit.close();
  });

  test('an empty collection is an empty state, not an error', () async {
    final cubit = buildCubit();

    await cubit.loadFirstPage();

    expect(cubit.state.status, PaginatedStatus.ready);
    expect(cubit.state.isEmpty, isTrue);
    expect(cubit.state.hasNextPage, isFalse);
    await cubit.close();
  });

  test('a failed first page is a full-page error with friendly text', () async {
    source.failWith = const NetworkFailure(debugDetail: 'SocketException: ...');
    final cubit = buildCubit();

    await cubit.loadFirstPage();

    expect(cubit.state.status, PaginatedStatus.error);
    expect(cubit.state.failure, isA<NetworkFailure>());
    expect(
      cubit.state.errorMessage,
      'No internet connection. Please try again.',
    );
    expect(cubit.state.items, isEmpty);
    await cubit.close();
  });

  test('retrying the first page recovers', () async {
    source
      ..total = 10
      ..failWith = const TimeoutFailure();
    final cubit = buildCubit();

    await cubit.loadFirstPage();
    expect(cubit.state.status, PaginatedStatus.error);

    source.failWith = null;
    await cubit.loadFirstPage();

    expect(cubit.state.status, PaginatedStatus.ready);
    expect(cubit.state.items, hasLength(3));
    expect(cubit.state.failure, isNull);
    await cubit.close();
  });

  test('a failed next page keeps the rows already loaded', () async {
    source.total = 10;
    final cubit = buildCubit();

    await cubit.loadFirstPage();
    source.failWith = const ServerFailure();
    await cubit.loadNextPage();

    expect(cubit.state.items, hasLength(3), reason: 'loaded rows were dropped');
    expect(cubit.state.status, PaginatedStatus.ready);
    expect(cubit.state.nextPageFailure, isA<ServerFailure>());
    expect(cubit.state.nextPageErrorMessage, isNotEmpty);
    expect(cubit.state.isLoadingMore, isFalse);
    await cubit.close();
  });

  test(
    'scrolling does not retry a failed next page; the button does',
    () async {
      source.total = 10;
      final cubit = buildCubit();

      await cubit.loadFirstPage();
      source.failWith = const ServerFailure();
      await cubit.loadNextPage();

      final callsAfterFailure = source.callCount;

      // What the scroll listener does, over and over, while the user sits at
      // the bottom of the list: it must not hammer a backend that just failed.
      await cubit.loadNextPage();
      await cubit.loadNextPage();
      expect(source.callCount, callsAfterFailure);

      source.failWith = null;
      await cubit.retryNextPage();

      expect(cubit.state.items, hasLength(6));
      expect(cubit.state.nextPageFailure, isNull);
      await cubit.close();
    },
  );

  test('pull-to-refresh goes back to page one', () async {
    source.total = 10;
    final cubit = buildCubit();

    await cubit.loadFirstPage();
    await cubit.loadNextPage();
    expect(cubit.state.items, hasLength(6));

    await cubit.refresh();

    expect(cubit.state.items, ['row-0', 'row-1', 'row-2']);
    expect(
      source.requests.last.cursor,
      isNull,
      reason: 'refresh asked for a page in the middle instead of page one',
    );
    expect(cubit.state.isRefreshing, isFalse);
    await cubit.close();
  });

  test('a failed refresh keeps the current rows on screen', () async {
    source.total = 10;
    final cubit = buildCubit();

    await cubit.loadFirstPage();
    source.failWith = const NetworkFailure();
    await cubit.refresh();

    expect(cubit.state.items, hasLength(3));
    expect(cubit.state.status, PaginatedStatus.ready);
    expect(cubit.state.failure, isA<NetworkFailure>());
    await cubit.close();
  });

  test('only one request is ever in flight', () async {
    source
      ..total = 10
      ..gate = Completer<Result<PageResult<String>>>();
    final cubit = buildCubit();

    final first = cubit.loadFirstPage();
    // Everything a fast-scrolling screen might fire meanwhile:
    await cubit.loadFirstPage();
    await cubit.loadNextPage();
    await cubit.refresh();

    expect(source.callCount, 1);

    source.gate!.complete(
      const Ok(PageResult<String>(items: ['row-0'], nextCursor: '0')),
    );
    source.gate = null;
    await first;

    expect(cubit.state.items, ['row-0']);
    await cubit.close();
  });
}
