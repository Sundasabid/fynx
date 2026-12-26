import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/utils/voice_category_matcher.dart';
import 'package:penny/domain/entities/category.dart';

void main() {
  final categories = [
    const CategoryEntity(
      id: 'c1',
      name: 'Dining',
      iconCodePoint: '0x1',
      colorHex: '0xFF000000',
      type: CategoryType.expense,
    ),
    const CategoryEntity(
      id: 'c2',
      name: 'Transport',
      iconCodePoint: '0x2',
      colorHex: '0xFF000000',
      type: CategoryType.expense,
    ),
    const CategoryEntity(
      id: 'c3',
      name: 'Utilities',
      iconCodePoint: '0x3',
      colorHex: '0xFF000000',
      type: CategoryType.expense,
    ),
  ];

  group('matchVoiceCategory', () {
    test('exact case-insensitive match', () {
      expect(matchVoiceCategory('transport', categories), 'Transport');
    });

    test('synonym match: "food" -> Dining', () {
      expect(matchVoiceCategory('food', categories), 'Dining');
    });

    test('synonym match: "bills" -> Utilities', () {
      expect(matchVoiceCategory('bills', categories), 'Utilities');
    });

    test('no match returns null instead of guessing wrong', () {
      expect(matchVoiceCategory('entertainment', categories), isNull);
    });

    test('null guess returns null', () {
      expect(matchVoiceCategory(null, categories), isNull);
    });
  });

  group('matchVoicePaymentMethod', () {
    test(
      '"cash" -> Cash',
      () => expect(matchVoicePaymentMethod('cash'), 'Cash'),
    );
    test(
      '"card" -> Card',
      () => expect(matchVoicePaymentMethod('credit card'), 'Card'),
    );
    test(
      '"easypaisa" -> Online',
      () => expect(matchVoicePaymentMethod('easypaisa'), 'Online'),
    );
    test(
      '"jazzcash" -> Online',
      () => expect(matchVoicePaymentMethod('jazzcash'), 'Online'),
    );
    test(
      '"bank transfer" -> Online',
      () => expect(matchVoicePaymentMethod('bank transfer'), 'Online'),
    );
    test(
      'unrecognized guess returns null',
      () => expect(matchVoicePaymentMethod('cheque'), isNull),
    );
    test(
      'null guess returns null',
      () => expect(matchVoicePaymentMethod(null), isNull),
    );
  });
}
