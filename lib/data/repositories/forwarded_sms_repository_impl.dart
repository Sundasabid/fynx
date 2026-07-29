import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/sms_parsing_service.dart';
import '../../domain/entities/forwarded_sms.dart';
import '../../domain/repositories/forwarded_sms_repository.dart';

class ForwardedSmsRepositoryImpl implements ForwardedSmsRepository {
  final SmsParsingService _parser;

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  ForwardedSmsRepositoryImpl({required String apiKey})
    : _parser = SmsParsingService(apiKey: apiKey);

  String get _userId => _auth.currentUser?.uid ?? "anonymous";

  @override
  Future<Map<String, dynamic>?> parseWithAI(
    String rawText,
    List<String> availableCategories,
  ) async {
    // Require sign-in before spending a paid Gemini API call — this is
    // reachable from the OS share sheet (see main.dart's share-intent
    // listener), so without this check anyone with the app installed could
    // trigger AI calls without ever logging in.
    if (_userId == "anonymous") {
      throw Exception("Sign in required.");
    }

    final data = await _parser.parseFinancialSms(rawText, availableCategories);
    if (data == null) return null;

    // Don't trust the model's output blindly: clamp the category to one the
    // caller actually offered, and reject implausible/non-positive amounts,
    // before this ever reaches a save call.
    if (data['category'] is! String ||
        !availableCategories.contains(data['category'])) {
      data['category'] = 'Uncategorized';
    }
    final amount = (data['amount'] as num?)?.toDouble();
    if (amount == null || amount <= 0 || amount > 10000000) {
      throw SmsParsingException('Implausible amount parsed: ${data['amount']}');
    }
    data['amount'] = amount;

    return data;
  }

  @override
  Future<void> saveForwardedSms(ForwardedSmsEntity record) async {
    if (_userId == "anonymous") return;

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('forwarded_sms')
        .doc(record.id)
        .set({
          'id': record.id,
          'rawText': record.rawText,
          'status': record.status.name,
          'merchantName': record.merchantName,
          'amount': record.amount,
          'category': record.category,
          'isIncome': record.isIncome,
          'dateTime': Timestamp.fromDate(record.dateTime),
          'transactionId': record.transactionId,
        });
  }

  @override
  Future<List<ForwardedSmsEntity>> getForwardedSms() async {
    if (_userId == "anonymous") return [];

    final snapshot = await _firestore
        .collection('users')
        .doc(_userId)
        .collection('forwarded_sms')
        .orderBy('dateTime', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      return ForwardedSmsEntity(
        id: data['id'] ?? doc.id,
        rawText: data['rawText'] ?? '',
        status: _parseStatus(data['status']),
        merchantName: data['merchantName'],
        amount: (data['amount'] as num?)?.toDouble(),
        category: data['category'],
        isIncome: data['isIncome'],
        dateTime: (data['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
        transactionId: data['transactionId'],
      );
    }).toList();
  }

  @override
  Future<void> deleteForwardedSms(String id) async {
    if (_userId == "anonymous") return;

    await _firestore
        .collection('users')
        .doc(_userId)
        .collection('forwarded_sms')
        .doc(id)
        .delete();
  }

  ForwardedSmsStatus _parseStatus(String? status) {
    switch (status) {
      case 'parsed':
        return ForwardedSmsStatus.parsed;
      case 'notTransaction':
        return ForwardedSmsStatus.notTransaction;
      default:
        return ForwardedSmsStatus.failed;
    }
  }
}
