// The categories screen in each of its four states, and what its two
// dialogs do (audit H8).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:penny/core/error/failures.dart';
import 'package:penny/domain/entities/category.dart';
import 'package:penny/presentation/bloc/category/category_bloc.dart';
import 'package:penny/presentation/bloc/category/category_event.dart';
import 'package:penny/presentation/bloc/category/category_state.dart';
import 'package:penny/presentation/pages/settings/category_management_page.dart';

import '../../../support/pump_screen.dart';

class _CategoryBloc extends MockBloc<CategoryEvent, CategoryState>
    implements CategoryBloc {}

CategoryEntity _category(
  String name, {
  bool isDefault = false,
  CategoryType type = CategoryType.expense,
}) => CategoryEntity(
  id: name,
  name: name,
  iconCodePoint: '0xe5cd',
  colorHex: '0xFF2196F3',
  type: type,
  isDefault: isDefault,
);

void main() {
  setUpAll(() => registerFallbackValue(LoadCategoriesRequested()));

  Future<_CategoryBloc> pump(
    WidgetTester tester,
    CategoryState state, {
    double textScale = 1.0,
    Size size = phone,
    Brightness brightness = Brightness.dark,
  }) async {
    final bloc = _CategoryBloc();
    whenListen(bloc, const Stream<CategoryState>.empty(), initialState: state);
    addTearDown(bloc.close);

    await pumpScreen(
      tester,
      BlocProvider<CategoryBloc>.value(
        value: bloc,
        child: const CategoryManagementPage(),
      ),
      textScale: textScale,
      size: size,
      brightness: brightness,
      disableAnimations: true,
    );
    return bloc;
  }

  testWidgets('a first load shows a labelled spinner', (tester) async {
    await pump(
      tester,
      const CategoryState(status: CategoryStatus.loading, categories: []),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(CircularProgressIndicator)).label,
      contains('Loading categories'),
    );
  });

  testWidgets('a failed load offers Retry, and Retry reloads', (tester) async {
    final bloc = await pump(
      tester,
      const CategoryState(
        status: CategoryStatus.error,
        categories: [],
        failure: NetworkFailure(),
      ),
    );

    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    verify(() => bloc.add(any(that: isA<LoadCategoriesRequested>()))).called(1);
  });

  testWidgets('an account with no categories is told what to do', (
    tester,
  ) async {
    await pump(
      tester,
      const CategoryState(status: CategoryStatus.loaded, categories: []),
    );

    expect(find.text('No categories found.'), findsOneWidget);
    expect(find.textContaining('every new entry'), findsOneWidget);
  });

  testWidgets('only this type of category is listed', (tester) async {
    await pump(
      tester,
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [
          _category('Food'),
          _category('Salary', type: CategoryType.income),
        ],
      ),
    );

    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Salary'), findsNothing);
  });

  testWidgets('a built-in category cannot be deleted', (tester) async {
    await pump(
      tester,
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [_category('Food', isDefault: true), _category('Gym')],
      ),
    );

    // One delete button, for the one category the person added.
    expect(find.byTooltip('Delete this category'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
  });

  testWidgets('deleting asks first, and names the category', (tester) async {
    final bloc = await pump(
      tester,
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [_category('Gym')],
      ),
    );

    await tester.tap(find.byTooltip('Delete this category'));
    await tester.pumpAndSettle();

    expect(find.textContaining("delete 'Gym'"), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => bloc.add(any(that: isA<DeleteCategoryRequested>())));

    await tester.tap(find.byTooltip('Delete this category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    verify(() => bloc.add(any(that: isA<DeleteCategoryRequested>()))).called(1);
  });

  testWidgets('Add stays dead until the new category has a name', (
    tester,
  ) async {
    final bloc = await pump(
      tester,
      const CategoryState(status: CategoryStatus.loaded, categories: []),
    );

    await tester.tap(find.text('New Category').last);
    await tester.pumpAndSettle();

    final add = find.widgetWithText(ElevatedButton, 'Add');
    expect(tester.widget<ElevatedButton>(add).onPressed, isNull);

    // Spaces are not a name.
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(add).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Pets');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(add).onPressed, isNotNull);

    await tester.tap(add);
    await tester.pumpAndSettle();

    verify(() => bloc.add(any(that: isA<AddCategoryRequested>()))).called(1);
  });

  testWidgets('resetting everything asks first', (tester) async {
    final bloc = await pump(
      tester,
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [_category('Gym')],
      ),
    );

    await tester.tap(find.byTooltip('Reset to Defaults'));
    await tester.pumpAndSettle();

    expect(find.textContaining('cannot be undone'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => bloc.add(any(that: isA<ResetCategoriesRequested>())));
  });

  testWidgets('a small phone at a 2x font does not overflow', (tester) async {
    await pump(
      tester,
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [_category('Entertainment')],
      ),
      textScale: 2.0,
      size: smallPhone,
    );

    expectNoOverflow(tester);
  });

  testWidgets('it reads in light mode too', (tester) async {
    await pump(
      tester,
      CategoryState(
        status: CategoryStatus.loaded,
        categories: [_category('Gym')],
      ),
      brightness: Brightness.light,
    );

    expect(find.text('Gym'), findsOneWidget);
    expectNoOverflow(tester);
  });
}
