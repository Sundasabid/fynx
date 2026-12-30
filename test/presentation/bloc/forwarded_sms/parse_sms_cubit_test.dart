// Audit reference: AUDIT_REPORT.md — H11, plus CLAUDE.md never-ignore rules 3
// and 4 (no repository calls from a widget).
//
// The parse ran from an onPressed inside AddSmsTransactionPage, so none of
// this could be checked without driving a widget and paying for a model call.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/error/result.dart';
import 'package:penny/domain/entities/parsed_sms.dart';
import 'package:penny/domain/repositories/forwarded_sms_repository.dart';
import 'package:penny/presentation/bloc/forwarded_sms/parse_sms_cubit.dart';
import 'package:penny/presentation/bloc/forwarded_sms/parse_sms_state.dart';

class _Sms extends Mock implements ForwardedSmsRepository {}

final _parsed = ParsedSms(
  merchant: 'Imtiaz',
  category: 'Groceries',
  amountMinor: 125050,
  dateTime: DateTime.utc(2026, 12, 24),
  isIncome: false,
);

const _text = 'HBL: Rs. 1,250.50 debited from account';

void main() {
  late _Sms repository;

  setUp(() => repository = _Sms());

  ParseSmsCubit build() => ParseSmsCubit(smsRepository: repository);

  group('a message that reads', () {
    blocTest<ParseSmsCubit, ParseSmsState>(
      'goes working, then review with the fields',
      setUp: () => when(
        () => repository.parseWithAI(any()),
      ).thenAnswer((_) async => Ok(_parsed)),
      build: build,
      act: (cubit) => cubit.parse(_text),
      expect: () => [
        const ParseSmsState(stage: ParseSmsStage.working),
        ParseSmsState(stage: ParseSmsStage.review, parsed: _parsed),
      ],
    );

    blocTest<ParseSmsCubit, ParseSmsState>(
      'sends the text trimmed',
      setUp: () => when(
        () => repository.parseWithAI(any()),
      ).thenAnswer((_) async => Ok(_parsed)),
      build: build,
      act: (cubit) => cubit.parse('   $_text   '),
      verify: (_) => verify(() => repository.parseWithAI(_text)).called(1),
    );
  });

  group('a message that does not', () {
    blocTest<ParseSmsCubit, ParseSmsState>(
      'an advert is a normal answer, kept apart from a failure',
      setUp: () => when(
        () => repository.parseWithAI(any()),
      ).thenAnswer((_) async => const Ok(null)),
      build: build,
      act: (cubit) => cubit.parse('Sale! 50% off everything'),
      expect: () => [
        const ParseSmsState(stage: ParseSmsStage.working),
        const ParseSmsState(stage: ParseSmsStage.failed, notATransaction: true),
      ],
      verify: (cubit) {
        expect(cubit.state.failure, isNull);
        expect(
          cubit.state.errorMessage,
          contains("doesn't look like a transaction"),
        );
      },
    );

    blocTest<ParseSmsCubit, ParseSmsState>(
      'a failure shows its short message, never the model reasons',
      setUp: () => when(() => repository.parseWithAI(any())).thenAnswer(
        (_) async => const Err(
          ValidationFailure(
            message: "Fynx couldn't read an amount from that message.",
            debugDetail: 'parse rejected: amount implausible',
          ),
        ),
      ),
      build: build,
      act: (cubit) => cubit.parse(_text),
      verify: (cubit) {
        expect(
          cubit.state.errorMessage,
          "Fynx couldn't read an amount from that message.",
        );
        expect(cubit.state.errorMessage, isNot(contains('implausible')));
      },
    );

    blocTest<ParseSmsCubit, ParseSmsState>(
      'blank text is not sent at all',
      build: build,
      act: (cubit) => cubit.parse('   '),
      expect: () => <ParseSmsState>[],
      verify: (_) => verifyNever(() => repository.parseWithAI(any())),
    );
  });

  group('a second tap', () {
    blocTest<ParseSmsCubit, ParseSmsState>(
      'cannot pay for a second model call while one is running',
      setUp: () =>
          when(() => repository.parseWithAI(any())).thenAnswer((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return Ok(_parsed);
          }),
      build: build,
      act: (cubit) async {
        final first = cubit.parse(_text);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await cubit.parse(_text);
        await first;
      },
      verify: (_) => verify(() => repository.parseWithAI(any())).called(1),
    );
  });

  group('starting over', () {
    blocTest<ParseSmsCubit, ParseSmsState>(
      'reset keeps nothing from the last attempt',
      setUp: () => when(
        () => repository.parseWithAI(any()),
      ).thenAnswer((_) async => Ok(_parsed)),
      build: build,
      act: (cubit) async {
        await cubit.parse(_text);
        cubit.reset();
      },
      verify: (cubit) {
        expect(cubit.state.stage, ParseSmsStage.idle);
        expect(cubit.state.parsed, isNull);
      },
    );
  });
}
