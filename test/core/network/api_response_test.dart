import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/network/api_response.dart';

void main() {
  group('ApiResponse.parse', () {
    test('reads a successful envelope and its payload', () {
      final response = ApiResponse.parse<String>({
        'success': true,
        'message': 'Transaction retrieved successfully',
        'data': {'id': 'tx-1'},
        'errors': null,
      }, (data) => (data! as Map)['id'] as String);

      expect(response.success, isTrue);
      expect(response.data, 'tx-1');
      expect(response.message, 'Transaction retrieved successfully');
      expect(response.errors, isNull);
    });

    test('does not call fromData when data is null', () {
      var called = false;
      final response = ApiResponse.parse<String>(
        {'success': true, 'data': null},
        (_) {
          called = true;
          return 'never';
        },
      );

      expect(called, isFalse);
      expect(response.data, isNull);
    });

    test('requireData refuses a success that carried no payload', () {
      final response = ApiResponse.parse<String>({
        'success': true,
        'data': null,
      }, (data) => '$data');

      expect(() => response.requireData, throwsA(isA<ServerFailure>()));
    });

    test('reads field errors as the forms need them', () {
      final response = ApiResponse.parse<void>({
        'success': false,
        'message': 'Validation failed',
        'data': null,
        'errors': {
          'email': ['Email is required.', 'Email must be valid.'],
          'password': ['Password is too short.'],
        },
      }, (_) {});

      expect(response.success, isFalse);
      expect(response.errors!['email'], hasLength(2));
      expect(response.errors!['password'], ['Password is too short.']);
    });

    test('tolerates a single message where a list was expected', () {
      // A failure path is the worst place to throw: a server that sends a
      // bare string still produces a usable message under the field.
      final response = ApiResponse.parse<void>({
        'success': false,
        'errors': {'email': 'Email is required.'},
      }, (_) {});

      expect(response.errors!['email'], ['Email is required.']);
    });

    test('treats an empty errors object as no field errors', () {
      final response = ApiResponse.parse<void>({
        'success': false,
        'errors': <String, Object?>{},
      }, (_) {});

      expect(response.errors, isNull);
    });

    test('refuses a body that is not an object', () {
      expect(
        () => ApiResponse.parse<void>('<html>502 Bad Gateway</html>', (_) {}),
        throwsA(isA<ServerFailure>()),
      );
      expect(
        () => ApiResponse.parse<void>(null, (_) {}),
        throwsA(isA<ServerFailure>()),
      );
    });

    test("refuses a body with no boolean 'success'", () {
      expect(
        () => ApiResponse.parse<void>({'data': {}}, (_) {}),
        throwsA(isA<ServerFailure>()),
      );
      expect(
        () => ApiResponse.parse<void>({'success': 'yes'}, (_) {}),
        throwsA(isA<ServerFailure>()),
      );
    });
  });
}
