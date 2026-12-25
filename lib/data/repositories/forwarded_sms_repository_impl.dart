import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/forwarded_sms.dart';
import '../../domain/repositories/forwarded_sms_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../pagination/firestore_paging.dart';
import '../services/sms_parsing_service.dart';
import '../../core/money/money.dart';

class ForwardedSmsRepositoryImpl implements ForwardedSmsRepository {
  ForwardedSmsRepositoryImpl() : _parser = SmsParsingService();

  final SmsParsingService _parser;

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _records(String uid) =>
      _firestore.collection('users').doc(uid).collection('forwarded_sms');

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  ///
  /// A signed-out read used to answer with an empty list and a signed-out
  /// write used to do nothing at all, so a session bug looked exactly like
  /// "you have no data" (audit M6).
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  /// Parses shared SMS text with the AI.
  ///
  /// An [Ok] holding null means the text was not a transaction, which is a
  /// normal answer rather than a failure.
  @override
  Future<Result<Map<String, dynamic>?>> parseWithAI(
    String rawText,
    List<String> availableCategories,
  ) async {
    // Require sign-in before spending a paid Gemini call: this is reachable
    // from the OS share sheet (see main.dart's share-intent listener), so
    // without the check anyone with the app installed could trigger AI
    // calls without ever logging in.
    if (_auth.currentUser == null) {
      return const Err(UnauthorizedFailure());
    }

    try {
      final data = await _parser.parseFinancialSms(
        rawText,
        availableCategories,
      );
      if (data == null) return const Ok(null);

      // Don't trust the model blindly: clamp the category to one the caller
      // actually offered, and reject implausible or non-positive amounts,
      // before this reaches a save call.
      if (data['category'] is! String ||
          !availableCategories.contains(data['category'])) {
        data['category'] = 'Uncategorized';
      }
      final amount = (data['amount'] as num?)?.toDouble();
      if (amount == null || amount <= 0 || amount > 10000000) {
        return Err(
          ValidationFailure(
            message: "We couldn't read an amount from that message.",
            debugDetail: 'implausible amount parsed',
          ),
        );
      }
      data['amount'] = amount;
      return Ok(data);
    } on SmsParsingException catch (error) {
      // Transient by documentation (network, empty or malformed AI reply),
      // so the user is told to retry rather than shown the provider's text.
      return Err(
        ServerFailure(
          message: "Fynx couldn't read that message right now. Please try again.",
          debugDetail: error.toString(),
        ),
      );
    } catch (error) {
      return Err(FirebaseErrorMapper.map(error));
    }
  }

  @override
  Future<Result<void>> saveForwardedSms(ForwardedSmsEntity record) =>
      FirebaseErrorMapper.guard(() async {
        await _records(_requireUid()).doc(record.id).set({
          'id': record.id,
          'rawText': record.rawText,
          'status': record.status.name,
          'merchantName': record.merchantName,
          'amountMinor': record.amountMinor,
          'category': record.category,
          'isIncome': record.isIncome,
          'dateTime': Timestamp.fromDate(record.dateTime),
          'transactionId': record.transactionId,
        });
      });

  @override
  Future<Result<PageResult<ForwardedSmsEntity>>> getForwardedSmsPage(
    PageRequest request,
  ) => FirebaseErrorMapper.guard(() async {
    final collection = _records(_requireUid());
    return FirestorePaging.fetch(
      collection: collection,
      orderedQuery: collection.orderBy('dateTime', descending: true),
      request: request,
      parse: _fromDoc,
    );
  });

  ForwardedSmsEntity _fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return ForwardedSmsEntity(
      id: data['id'] ?? doc.id,
      rawText: data['rawText'] ?? '',
      status: _parseStatus(data['status']),
      merchantName: data['merchantName'],
      amountMinor: data['amountMinor'] != null
          ? Money.fromJson(data['amountMinor'])
          : Money.fromLegacyMajorOrNull(data['amount']),
      category: data['category'],
      isIncome: data['isIncome'],
      dateTime: (data['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      transactionId: data['transactionId'],
    );
  }

  @override
  Future<Result<void>> deleteForwardedSms(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _records(_requireUid()).doc(id).delete();
      });

  ForwardedSmsStatus _parseStatus(String? status) => switch (status) {
    'parsed' => ForwardedSmsStatus.parsed,
    'notTransaction' => ForwardedSmsStatus.notTransaction,
    _ => ForwardedSmsStatus.failed,
  };
}
