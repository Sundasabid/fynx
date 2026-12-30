// Audit reference: AUDIT_REPORT.md — H19 (a form that refused silently and
// could save a debt of zero), M9 (539-line screen) and H8 (no widget test).
//
// Most of these guard what the screen used to do: SAVE ENTRY did nothing
// and said nothing on a blank amount, an unreadable amount, a blank name or
// no contact chosen; an amount of "abc" fell through
// `Money.tryParse(...) ?? 0` and was saved as zero; a failed save was never
// shown; two taps made two entries; and a refused contacts permission left
// a search box over an empty list for ever.
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/core/utils/contact_helper.dart';
import 'package:penny/domain/entities/debt.dart';
import 'package:penny/presentation/bloc/auth/auth_bloc.dart';
import 'package:penny/presentation/bloc/debt/debt_bloc.dart';
import 'package:penny/presentation/bloc/debt/debt_event.dart';
import 'package:penny/presentation/bloc/debt/debt_state.dart';
import 'package:penny/presentation/pages/debt/add_debt_page.dart';
import 'package:penny/presentation/pages/debt/widgets/debt_type_selector.dart';

import '../../../support/account.dart';
import '../../../support/pump_screen.dart';

class _DebtBloc extends MockBloc<DebtEvent, DebtState> implements DebtBloc {}

Contact contact(String name, {String? phone}) => Contact(
  displayName: name,
  phones: [if (phone != null) Phone(number: phone)],
);

void main() {
  late _DebtBloc debts;
  late StreamController<DebtState> states;

  setUpAll(() {
    registerFallbackValue(
      AddDebtRequested(
        DebtEntity(
          id: 'x',
          personName: 'x',
          amountMinor: 1,
          dateTime: DateTime(2026),
          type: DebtType.lended,
        ),
      ),
    );
  });

  setUp(() {
    debts = _DebtBloc();
    states = StreamController<DebtState>.broadcast();
    whenListen(debts, states.stream, initialState: DebtState.initial());
  });

  tearDown(() => states.close());

  Future<void> pump(
    WidgetTester tester, {
    ContactBook? book,
    Future<ContactBook> Function()? reader,
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    await pumpScreen(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<DebtBloc>.value(value: debts),
          BlocProvider<AuthBloc>.value(value: signedInAccount()),
        ],
        child: AddDebtPage(
          readContacts:
              reader ??
              () async => book ?? (granted: true, contacts: <Contact>[]),
        ),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
    );
    await tester.pumpAndSettle();
  }

  DebtEntity savedDebt() {
    final captured = verify(() => debts.add(captureAny())).captured;
    return (captured.single as AddDebtRequested).debt;
  }

  Future<void> tapSave(WidgetTester tester) async {
    final save = find.text('SAVE ENTRY');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
  }

  group('what it refuses, and says it refuses', () {
    testWidgets('a blank amount is told, not silently ignored', (tester) async {
      await pump(tester, book: (granted: true, contacts: [contact('Ali')]));

      await tapSave(tester);

      expect(find.text('An amount is required.'), findsOneWidget);
      verifyNever(() => debts.add(any()));
    });

    testWidgets('an amount that is not a number is never saved as zero', (
      tester,
    ) async {
      await pump(tester, book: (granted: true, contacts: [contact('Ali')]));

      // The field only accepts digits and a point, so this is the shape that
      // used to slip through: a lone separator parses to nothing.
      await tester.enterText(find.byType(TextFormField).first, '..');
      await tapSave(tester);

      expect(find.text('Enter an amount like 250 or 250.50.'), findsOneWidget);
      verifyNever(() => debts.add(any()));
    });

    testWidgets('zero is refused outright', (tester) async {
      await pump(tester, book: (granted: true, contacts: [contact('Ali')]));

      await tester.enterText(find.byType(TextFormField).first, '0');
      await tapSave(tester);

      expect(find.text('An amount must be more than zero.'), findsOneWidget);
      verifyNever(() => debts.add(any()));
    });

    testWidgets('an amount with nobody chosen says who is missing', (
      tester,
    ) async {
      await pump(tester, book: (granted: true, contacts: [contact('Ali')]));

      await tester.enterText(find.byType(TextFormField).first, '500');
      await tapSave(tester);

      expect(find.text('Choose who this is with.'), findsOneWidget);
      verifyNever(() => debts.add(any()));
    });

    testWidgets('a blank typed name is told', (tester) async {
      await pump(tester, book: (granted: true, contacts: [contact('Ali')]));

      await tester.tap(find.text('ADD MANUALLY'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '500');
      await tapSave(tester);

      expect(find.text('A name is required.'), findsWidgets);
      verifyNever(() => debts.add(any()));
    });
  });

  group('what it saves', () {
    testWidgets('the amount in minor units, the person and which way', (
      tester,
    ) async {
      await pump(
        tester,
        book: (granted: true, contacts: [contact('Ali', phone: '0300123')]),
      );

      await tester.enterText(find.byType(TextFormField).first, '1500.50');
      // The field, not its floating label: once focused the label sits over
      // the editable and the tap lands on that instead.
      await tester.tap(
        find.ancestor(
          of: find.text('Search phone contacts'),
          matching: find.byType(TextField),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ali'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BORROWED'));
      await tester.pumpAndSettle();
      await tapSave(tester);

      final debt = savedDebt();
      expect(debt.amountMinor, 150050);
      expect(debt.personName, 'Ali');
      expect(debt.phoneNumber, '0300123');
      expect(debt.type, DebtType.borrowed);
      expect(debt.id, isNotEmpty);
    });

    testWidgets('a typed name, with no phone number when none is given', (
      tester,
    ) async {
      await pump(tester, book: (granted: true, contacts: <Contact>[]));

      await tester.tap(find.text('ADD MANUALLY'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '200');
      await tester.enterText(find.byType(TextFormField).at(1), '  Bilal  ');
      await tapSave(tester);

      final debt = savedDebt();
      expect(debt.personName, 'Bilal'); // trimmed
      expect(debt.phoneNumber, isNull);
      expect(debt.amountMinor, 20000);
    });

    testWidgets('once, however many times the button is tapped', (
      tester,
    ) async {
      await pump(tester, book: (granted: true, contacts: <Contact>[]));

      await tester.tap(find.text('ADD MANUALLY'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '200');
      await tester.enterText(find.byType(TextFormField).at(1), 'Bilal');
      await tapSave(tester);
      // The label is now a spinner, so what is left to tap is the disabled
      // button itself — which is the guard this is about.
      await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
      await tester.pump();
      await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
      await tester.pump();

      verify(() => debts.add(any())).called(1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('SAVE ENTRY'), findsNothing);
    });
  });

  group('when the save fails', () {
    testWidgets('it says so and lets the person try again', (tester) async {
      await pump(tester, book: (granted: true, contacts: <Contact>[]));

      await tester.tap(find.text('ADD MANUALLY'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '200');
      await tester.enterText(find.byType(TextFormField).at(1), 'Bilal');
      await tapSave(tester);

      states.add(
        DebtState(
          debts: const [],
          isLoading: false,
          addSuccess: false,
          failure: const NetworkFailure(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('internet'), findsOneWidget);
      // The button is ready again, not stuck on a spinner.
      expect(find.text('SAVE ENTRY'), findsOneWidget);
    });
  });

  group('when contacts cannot be read', () {
    testWidgets('a refusal is said, with a way on', (tester) async {
      await pump(tester, book: (granted: false, contacts: <Contact>[]));

      expect(find.text('Fynx cannot read your contacts.'), findsOneWidget);
      expect(find.text('Open Settings'), findsOneWidget);
      // Opened on the typed fields rather than a search box over nothing.
      expect(find.text('Person name'), findsOneWidget);
      expect(find.text('Search phone contacts'), findsNothing);
      // And no offer to switch back to a picker that cannot work.
      expect(find.text('CHOOSE CONTACT'), findsNothing);
    });

    testWidgets('a platform that throws is handled, not left unhandled', (
      tester,
    ) async {
      await pump(tester, reader: () async => throw Exception('no plugin'));

      expect(find.text('Fynx cannot read your contacts.'), findsOneWidget);
      expect(find.text('Person name'), findsOneWidget);
    });
  });

  group('the which-way selector', () {
    testWidgets('announces itself as a chosen button', (tester) async {
      await pump(tester, book: (granted: true, contacts: <Contact>[]));
      final semantics = tester.ensureSemantics();

      final lent = find.descendant(
        of: find.byType(DebtTypeSelector),
        matching: find.bySemanticsLabel('Lent — they owe me'),
      );
      final node = tester.getSemantics(lent);

      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      semantics.dispose();
    });
  });

  group('the layout', () {
    testWidgets('fits a small phone at twice the font size', (tester) async {
      await pump(
        tester,
        book: (granted: true, contacts: <Contact>[]),
        textScale: 2.0,
        size: smallPhone,
      );

      expectNoOverflow(tester);
    });

    testWidgets('fits in light mode', (tester) async {
      await pump(
        tester,
        book: (granted: true, contacts: [contact('Ali')]),
        brightness: Brightness.light,
      );

      expectNoOverflow(tester);
    });
  });
}
