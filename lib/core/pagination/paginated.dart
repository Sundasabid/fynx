import 'package:equatable/equatable.dart';

/// One page worth of a request: how many rows, and where to carry on from.
///
/// A screen shows twenty-odd rows, so that is what the app asks the backend
/// for (CLAUDE.md never-ignore rule 2 and §6).
class PageRequest extends Equatable {
  PageRequest({this.cursor, int limit = defaultPageSize})
    : limit = limit.clamp(1, maxPageSize);

  /// What a list screen asks for unless it says otherwise.
  static const int defaultPageSize = 20;

  /// The most any caller may ask for in one go, however large a number it
  /// passes: a "give me everything" request is what this type exists to
  /// prevent.
  static const int maxPageSize = 50;

  /// Where to resume from. Null means the first page.
  ///
  /// Deliberately an opaque [String] the caller must not interpret. For
  /// Firestore it is the last document's id; for a REST API it will be
  /// whatever that API returns. Typing it as a `DocumentSnapshot` would drag
  /// `cloud_firestore` into the domain layer and block the backend swap.
  final String? cursor;

  /// How many rows to return, between 1 and [maxPageSize].
  final int limit;

  /// The request for the page after [result].
  PageRequest next(PageResult<Object?> result) =>
      PageRequest(cursor: result.nextCursor, limit: limit);

  @override
  List<Object?> get props => [cursor, limit];
}

/// The cap applied to the collections that are small by their nature:
/// budgets, categories, debts, vaults, subscriptions, planned purchases and
/// weekly challenges.
///
/// A person has a handful of each, and every screen that lists them also
/// totals them, so paging those would break the totals for no real gain.
/// Reading them in one go is deliberate; this constant is what stops it from
/// ever being an unbounded read (audit C1).
const int kBoundedCollectionLimit = 200;

/// One page of results, plus how to ask for the next one.
class PageResult<T> extends Equatable {
  const PageResult({required this.items, this.nextCursor});

  /// The last page: nothing more to fetch.
  const PageResult.last(this.items) : nextCursor = null;

  /// No rows at all.
  const PageResult.empty() : items = const [], nextCursor = null;

  final List<T> items;

  /// Pass this back as [PageRequest.cursor] to get the next page. Null when
  /// this was the last page, so nothing keeps asking for more.
  final String? nextCursor;

  /// Whether another page exists.
  bool get hasNextPage => nextCursor != null;

  @override
  List<Object?> get props => [items, nextCursor];
}
